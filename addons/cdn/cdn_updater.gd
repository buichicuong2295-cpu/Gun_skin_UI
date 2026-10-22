## CdnUpdater — orchestrator for CDN content download flow.
## State machine: IDLE → CHECKING → DIFFING → DOWNLOADING → FINALIZING → DONE/FAILED.
## Owns 1 CdnDownloader child. Emits aggregate progress / finished / failed signals.
class_name CdnUpdater
extends Node

# -- Signals --

signal progress_changed(percent: float, current_file: int, total_file: int)
## A patch was applied — at least one file was downloaded this run. Caller
## typically needs to reset the engine (or otherwise reload) so the new
## content is picked up.
signal update_finished()
## CDN run completed but no patch was applied: local seed is already
## up-to-date, diff was empty, or CDN was skipped (no cdn_base_url).
## Caller should proceed straight to game without reloading anything.
signal update_skipped(reason: String)
signal update_failed(reason: String)

# -- State --

enum State { IDLE, CHECKING, DIFFING, DOWNLOADING, FINALIZING, DONE, FAILED }

## Manifest paths — always read via res://. The custom ZPS FileAccess overlays
## root/ on top of res://, so after we persist the remote manifests to root/
## (in FINALIZING), subsequent res:// reads transparently return the persisted
## copy. No explicit lookup needed at read time.
const SEED_VERSION_PATH: String = "res://version.manifest"
const SEED_PROJECT_PATH: String = "res://project.manifest"

## Manifest fetch timeout. Generous (5 min) — slow mobile networks still complete.
const VERSION_TIMEOUT: float = 300.0

## Progress budgets per state (0..100). Self-contained — no AnimStyle dep.
const PCT_CHECKING_END: float = 5.0
const PCT_DIFFING_END: float = 10.0
const PCT_DOWNLOADING_END: float = 95.0
const PCT_FINALIZING_END: float = 100.0

## Log tag prefix.
const _TAG: String = "[CdnUpdater] "

var _state: int = State.IDLE
## Typed as Node (not CdnDownloader) to allow _FakeDownloader DI in tests.
## Production path spawns a real CdnDownloader in _ready(). Both share the
## same signal contract: file_downloaded / file_failed + download_files().
var _downloader: Node = null
## URL to fetch the remote version.manifest. Built by joining the res:// seed
## manifest's `cdn_base_url` with "version.manifest". Empty cdn_base_url =
## no-op (local dev / offline mode).
var _remote_version_url: String = ""
var _host: String = ""
var _remote_version: Dictionary = { }
var _remote_project: Dictionary = { }
var _diff_files: Array[String] = []
var _temp_manifest: Dictionary = { }
## Open file handle for temp.manifest CSV. Held during DOWNLOADING so each
## file's md5 appends in O(1) instead of rewriting whole dict per file.
## Closed in FINALIZING / _fail / _exit_tree.
var _temp_file: FileAccess = null
var _current_file_count: int = 0
var _total_file_count: int = 0
var _abort: bool = false
var _download_start_ms: int = 0

## Stubs for unit tests (avoid real HTTP / real res:// seed read). Production
## sets these to null → real path runs. Tests set non-null → stub bypasses.
var _stub_remote_version: Variant = null
var _stub_remote_project: Variant = null
var _stub_local_version: Variant = null
var _stub_local_project: Variant = null

# -- Lifecycle --


func _ready() -> void:
	# Spawn child downloader only if test didn't inject one via DI.
	if _downloader == null:
		_downloader = CdnDownloader.new()
		add_child(_downloader)

# -- Public API --


## Start the update flow. Reads `cdn_base_url` from the res:// seed version
## manifest and joins it with "version.manifest" to derive the remote URL.
## Empty cdn_base_url = no-op success (offline / local-dev mode).
func start() -> void:
	_abort = false
	_state = State.IDLE
	print(_TAG + "start() — load seed res://version.manifest")
	var local_version: Dictionary = _load_local_version_manifest()
	var base_url: String = String(local_version.get("cdn_base_url", ""))
	var local_v: String = String(local_version.get("version", "0"))
	print(_TAG + "seed version=%s cdn_base_url=%s" % [local_v, base_url])
	if base_url.is_empty():
		print(_TAG + "no cdn_base_url in seed — skip CDN (local dev mode)")
		update_skipped.emit("no_cdn_base_url")
		_state = State.DONE
		return
	_remote_version_url = base_url.path_join("version.manifest")
	print(_TAG + "remote version URL → %s" % _remote_version_url)
	_check_apk_upgrade()
	await _state_checking()


## Reset state for retry-from-popup. Keeps temp.manifest (resumes partial batch).
func reset() -> void:
	_abort = false
	_state = State.IDLE
	if _downloader != null and _downloader.has_method("reset"):
		_downloader.reset()

# -- APK upgrade detection --


func _check_apk_upgrade() -> void:
	var local_code: int = CdnStorage.read_apk_version_code()
	var current_code: int = _read_current_apk_version_code()
	if local_code != current_code:
		print(
			_TAG + "APK upgrade detected (cached_code=%d → current_code=%d) — wiping user:// CDN cache" % [
				local_code,
				current_code,
			],
		)
		CdnStorage.wipe_user_content()
		CdnStorage.write_apk_version_code(current_code)
	else:
		print(_TAG + "APK unchanged (code=%d) — preserving user:// CDN cache" % current_code)


func _read_current_apk_version_code() -> int:
	# Godot 4.6: OS.get_version_code() is not a built-in. Read from
	# export_presets.cfg as the source of truth. This works in both editor
	# and exported builds (cfg is bundled).
	var cfg := ConfigFile.new()
	var err: int = cfg.load("res://export_presets.cfg")
	if err != OK:
		return 0
	# Use preset.0 (iOS) version/code field. For Android, preset.1.options
	# may differ — caller can override if needed.
	return int(cfg.get_value("preset.0.options", "version/code", 0))

# -- State: CHECKING --


func _state_checking() -> void:
	_state = State.CHECKING
	print(_TAG + "→ CHECKING: fetching remote version.manifest")
	progress_changed.emit(PCT_CHECKING_END * 0.5, 0, 0)
	_remote_version = await _fetch_version_manifest()
	if _abort:
		return
	if _remote_version.is_empty():
		print(_TAG + "remote version.manifest fetch returned empty body")
		_fail("version:fetch_failed")
		return
	_host = String(_remote_version.get("cdn_base_url", ""))
	if _host.is_empty():
		print(_TAG + "remote version.manifest missing cdn_base_url field")
		_fail("version:invalid_cdn_base_url")
		return
	var remote_v: String = String(_remote_version.get("version", "0"))
	print(_TAG + "remote version=%s host=%s" % [remote_v, _host])
	_check_godot_version(String(_remote_version.get("godot_version", "")))
	var local_version: Dictionary = _load_local_version_manifest()
	var local_v: String = String(local_version.get("version", "0"))
	if not CdnManifest.is_newer(local_v, remote_v):
		print(
			_TAG + "DECISION: local=%s >= remote=%s — already up-to-date, no download" % [
				local_v,
				remote_v,
			],
		)
		update_skipped.emit("up_to_date")
		_state = State.DONE
		return
	print(
		_TAG + "DECISION: local=%s < remote=%s — need patch, → DIFFING" % [
			local_v,
			remote_v,
		],
	)
	await _state_diffing()

# -- State: DIFFING --


func _state_diffing() -> void:
	_state = State.DIFFING
	print(_TAG + "→ DIFFING: fetching remote project.manifest")
	progress_changed.emit(
		PCT_DIFFING_END * 0.5 + PCT_CHECKING_END * 0.5,
		0,
		0,
	)
	_remote_project = await _fetch_project_manifest()
	if _abort:
		return
	if _remote_project.is_empty():
		print(_TAG + "remote project.manifest fetch returned empty body")
		_fail("project:fetch_failed")
		return
	var local_project: Dictionary = _load_local_project_manifest()
	var local_files: Dictionary = local_project.get("files", { }).duplicate()
	_temp_manifest = CdnStorage.read_temp_csv(CdnStorage.MANIFEST_TEMP)
	print(
		_TAG + "diff inputs: seed_files=%d temp_files=%d (resume) remote_files=%d" % [
			local_files.size(),
			_temp_manifest.size(),
			(_remote_project.get("files", { }) as Dictionary).size(),
		],
	)
	# Merge temp into local — files already downloaded in prior batch skip re-fetch.
	for name: String in _temp_manifest:
		local_files[name] = _temp_manifest[name]
	var remote_files: Dictionary = _remote_project.get("files", { })
	_diff_files = CdnManifest.diff_files(local_files, remote_files)
	if _diff_files.is_empty():
		print(_TAG + "DECISION: diff is empty — nothing to download, → FINALIZING")
		await _state_finalizing()
		return
	var total_bytes: int = 0
	for fname: String in _diff_files:
		total_bytes += int((remote_files.get(fname, { }) as Dictionary).get("size", 0))
	print(
		_TAG + "DECISION: %d files need download (%.2f MB total), → DOWNLOADING" % [
			_diff_files.size(),
			float(total_bytes) / 1048576.0,
		],
	)
	await _state_downloading()

# -- State: DOWNLOADING --


func _state_downloading() -> void:
	_state = State.DOWNLOADING
	_total_file_count = _diff_files.size()
	_current_file_count = 0
	_download_start_ms = Time.get_ticks_msec()
	print(
		_TAG + "→ DOWNLOADING: %d files (parallel workers from CdnDownloader pool)" % [
			_total_file_count,
		],
	)
	_temp_file = CdnStorage.open_temp_csv_append(CdnStorage.MANIFEST_TEMP)
	if _temp_file == null:
		push_error(_TAG + "failed to open temp manifest for append")
	else:
		print(_TAG + "opened temp.manifest CSV for append (resume-safe)")
	# Connect signals via Object API — _downloader typed as Node for DI flexibility.
	# Disconnect first to guard against retry reconnect.
	if _downloader.is_connected("file_downloaded", _on_file_downloaded):
		_downloader.disconnect("file_downloaded", _on_file_downloaded)
	if _downloader.is_connected("file_failed", _on_file_failed):
		_downloader.disconnect("file_failed", _on_file_failed)
	_downloader.connect("file_downloaded", _on_file_downloaded)
	_downloader.connect("file_failed", _on_file_failed)
	await _downloader.download_files(
		_host,
		_diff_files,
		_remote_project.get("files", { }),
	)
	if _abort:
		return
	await _state_finalizing()


func _on_file_downloaded(file_name: String, bytes: PackedByteArray) -> void:
	var save_err: int = CdnStorage.save_asset(file_name, bytes)
	if save_err != OK:
		_fail("storage:%d" % save_err)
		return
	var file_entry: Variant = _remote_project["files"].get(file_name, { })
	var md5: String = String((file_entry as Dictionary).get("md5", ""))
	_temp_manifest[file_name] = { "md5": md5 }
	if _temp_file != null:
		_temp_file.store_csv_line(PackedStringArray([file_name, md5]))
	_current_file_count += 1
	var span: float = PCT_DOWNLOADING_END - PCT_DIFFING_END
	var percent: float = PCT_DIFFING_END \
			+ span * (float(_current_file_count) / float(_total_file_count))
	progress_changed.emit(percent, _current_file_count, _total_file_count)


func _on_file_failed(file_name: String, reason: String) -> void:
	if _abort:
		return
	print(
		_TAG + "DECISION: file %s exhausted retries (%s) — aborting batch" % [
			file_name,
			reason,
		],
	)
	_fail("download:%s" % file_name)

# -- State: FINALIZING --


func _state_finalizing() -> void:
	_state = State.FINALIZING
	print(
		_TAG + "→ FINALIZING: %d/%d files downloaded, pruning outdated" % [
			_current_file_count,
			_total_file_count,
		],
	)
	progress_changed.emit(
		(PCT_DOWNLOADING_END + PCT_FINALIZING_END) * 0.5,
		_current_file_count,
		_total_file_count,
	)
	_close_temp_file()
	CdnStorage.remove_outdated(_remote_project.get("files", { }))
	# Persist the just-fetched remote manifests to root/ as the new baseline.
	# Next launch reads via res:// path; the ZPS FileAccess overlay returns
	# the persisted copy automatically, so we only re-fetch when remote
	# advertises a newer version.
	# Order: write manifests BEFORE deleting temp.manifest — if we crash
	# between steps, temp.manifest re-read on retry plus the new persisted
	# manifests still produce a consistent diff (no double-download).
	var v_err: int = CdnStorage.write_json(
		CdnStorage.VERSION_MANIFEST,
		_remote_version,
	)
	if v_err != OK:
		push_warning(_TAG + "failed to persist version.manifest (err=%d)" % v_err)
	var p_err: int = CdnStorage.write_json(
		CdnStorage.PROJECT_MANIFEST,
		_remote_project,
	)
	if p_err != OK:
		push_warning(_TAG + "failed to persist project.manifest (err=%d)" % p_err)
	CdnStorage.delete_file(CdnStorage.MANIFEST_TEMP)
	progress_changed.emit(
		PCT_FINALIZING_END,
		_current_file_count,
		_total_file_count,
	)
	var elapsed_sec: float = float(Time.get_ticks_msec() - _download_start_ms) / 1000.0
	print(_TAG + "→ DONE: %d files in %.1fs" % [_current_file_count, elapsed_sec])
	# Empty-diff path lands here too with _current_file_count == 0 — fire
	# update_skipped so callers don't trigger a reset for a no-op run.
	if _current_file_count > 0:
		update_finished.emit()
	else:
		update_skipped.emit("empty_diff")
	_state = State.DONE

# -- Failure handling --


func _fail(reason: String) -> void:
	if _abort:
		return
	_abort = true
	_state = State.FAILED
	_close_temp_file()
	# Diagnostic only — the `update_failed` signal is the proper failure channel.
	# Using print() (not push_error) so GUT tests don't catch this as an
	# "Unexpected Error" when validating the signal flow.
	print(_TAG + "[ERROR] update failed: %s" % reason)
	update_failed.emit(reason)

# -- Temp file lifecycle --


## Close + flush temp manifest CSV handle if open. Idempotent. Called from
## _state_finalizing (success), _fail (failure), and _exit_tree (crash/unload
## safety net — ensures buffered appends hit disk for resume).
func _close_temp_file() -> void:
	if _temp_file != null:
		_temp_file.close()
		_temp_file = null


func _exit_tree() -> void:
	_close_temp_file()

# -- Local manifest loading --
# Always read via res:// path. The custom ZPS FileAccess transparently
# overlays root/ on top of res://, so a manifest persisted to
# CdnStorage.VERSION_MANIFEST / PROJECT_MANIFEST will be returned here
# automatically — no explicit root-first lookup needed.


func _load_local_version_manifest() -> Dictionary:
	if _stub_local_version != null:
		return _stub_local_version
	return CdnStorage.read_json(SEED_VERSION_PATH)


func _load_local_project_manifest() -> Dictionary:
	if _stub_local_project != null:
		return _stub_local_project
	return CdnStorage.read_json(SEED_PROJECT_PATH)

# -- Remote manifest fetch (with stub injection for tests) --


func _fetch_version_manifest() -> Dictionary:
	if _stub_remote_version != null:
		return _stub_remote_version
	var bytes: PackedByteArray = await _http_get_with_timeout(
		_remote_version_url,
		VERSION_TIMEOUT,
	)
	if bytes.is_empty():
		return { }
	return CdnManifest.parse_version(bytes.get_string_from_utf8())


func _fetch_project_manifest() -> Dictionary:
	if _stub_remote_project != null:
		return _stub_remote_project
	var url: String = String(_remote_version.get("project_manifest_url", ""))
	if url.is_empty():
		url = _host.path_join("project.manifest")
	var bytes: PackedByteArray = await _http_get_with_timeout(
		url,
		VERSION_TIMEOUT,
	)
	if bytes.is_empty():
		return { }
	return CdnManifest.parse_project(bytes.get_string_from_utf8())

# -- Godot engine version compatibility --


## Log warning if remote `godot_version` doesn't match the running engine.
## Non-fatal: download proceeds (per ops decision — flexibility during dev).
func _check_godot_version(remote_godot: String) -> void:
	if remote_godot.is_empty():
		return
	var info: Dictionary = Engine.get_version_info()
	var local: String = "%d.%d.%d.%s" % [
		int(info.get("major", 0)),
		int(info.get("minor", 0)),
		int(info.get("patch", 0)),
		String(info.get("status", "")),
	]
	# Compare prefix (major.minor.patch.status) — build suffix differs and is OK.
	if not remote_godot.begins_with(local):
		push_warning(
			_TAG + "godot_version mismatch — remote=%s local=%s" % [
				remote_godot,
				local,
			],
		)


func _http_get_with_timeout(url: String, timeout: float) -> PackedByteArray:
	var req := HTTPRequest.new()
	req.use_threads = true
	req.timeout = timeout
	add_child(req)
	var err: int = req.request(url)
	if err != OK:
		req.queue_free()
		prints("%sHTTP request error %d for URL: %s" % [_TAG, err, url])
		return PackedByteArray()
	var result: Array = await req.request_completed
	req.queue_free()
	var http_result: int = int(result[0])
	var code: int = int(result[1])
	if http_result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return PackedByteArray()
	return result[3]
