## CdnStorage — local I/O helpers for CDN content downloader.
## Owns user://-side state: downloaded assets (raw bytes), persisted
## version/project manifests (JSON, written after a successful patch), the
## in-flight temp.manifest CSV (resume cookie), and apk_version_code
## (Variant binary). The custom ZPS FileAccess overlays root/ on top of
## res://, so reads of res://version.manifest transparently return the
## persisted root/ copy when present (falling back to ship-with-APK seed).
## NO network, NO Node — pure static helpers.
class_name CdnStorage
extends RefCounted


# -- Config --

## Backing field for the lazy-resolved `root`. Tests + caller code may
## assign directly to override; the getter only auto-resolves on first read.
static var _root_cache: String = ""

## Root directory for all CDN-downloaded files. Lazy: first read probes for
## `FileAccess.get_cdn_cached_path()` (custom ZPS Godot build), falls back
## to "user://cdn_cached_/". Override by assigning BEFORE the first
## CdnUpdater start() call (tests do this).
static var root: String:
	get:
		if _root_cache.is_empty():
			_root_cache = _resolve_root()
		return _root_cache
	set(value):
		_root_cache = value


## Probe for the custom FileAccess.get_cdn_cached_path() method (ZPS build)
## via ClassDB so we don't reference it directly — direct reference would
## fail to compile on vanilla Godot.
static func _resolve_root() -> String:
	if ClassDB.class_has_method("FileAccess", "get_cdn_cached_path"):
		var v: Variant = FileAccess
		return v.get_cdn_cached_path()
	print("CdnStorage: no FileAccess.get_cdn_cached_path(), using fallback")
	return "user://cdn_cached_/"


# -- Derived paths (recompute each access — reflect current `root`) --

static var MANIFEST_TEMP: String:
	get: return root.path_join("temp.manifest")

static var APK_VERSION_CODE_FILE: String:
	get: return root.path_join("cdn_version_code.txt")

## Persisted version.manifest (mirrors latest remote shape, written by
## CdnUpdater on FINALIZING success). Engine's res:// overlay returns it
## automatically when CdnUpdater reads `res://version.manifest`.
static var VERSION_MANIFEST: String:
	get: return root.path_join("version.manifest")

## Persisted project.manifest (full file list with md5/size). Written on
## FINALIZING success so next run diffs against it instead of res:// seed.
static var PROJECT_MANIFEST: String:
	get: return root.path_join("project.manifest")


## Files `remove_outdated` must NEVER delete. Includes persisted manifests
## (not part of remote_files list — would otherwise be flagged stale) plus
## resume/version meta.
static func _outdated_protected() -> Array[String]:
	return [MANIFEST_TEMP, APK_VERSION_CODE_FILE,
		VERSION_MANIFEST, PROJECT_MANIFEST]


## Files `wipe_user_content` must NEVER delete. Empty by design — APK upgrade
## resets the baseline to the NEW res:// seed, so stale persisted manifests
## and resume cookie must be discarded. `apk_version_code` is re-written by
## the caller immediately after wipe, so no need to protect it here either.
static func _wipe_protected() -> Array[String]:
	return []


# -- Asset save --

## Save downloaded asset bytes to <root>/<file_name>. Auto-creates parent dirs.
## Returns OK on success, Error code otherwise.
static func save_asset(file_name: String, data: PackedByteArray) -> int:
	var full_path: String = root.path_join(file_name)
	var parent_dir: String = full_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_dir):
		var dir_err: int = DirAccess.make_dir_recursive_absolute(parent_dir)
		if dir_err != OK:
			return dir_err
	var f := FileAccess.open(full_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(data)
	f.close()
	return OK


# -- JSON I/O (persisted version/project manifests) --

## Read & parse JSON file. Returns empty dict if missing, unreadable, or not
## a JSON object. Uses JSON.new().parse() to keep the engine error log clean
## when the file is simply absent on first launch.
static func read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(text) != OK:
		return {}
	var parsed: Variant = j.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


## Serialize dict to JSON & write to path. Auto-creates parent dir. Pretty-
## printed for human inspection. Returns OK or Error code.
static func write_json(path: String, value: Dictionary) -> int:
	var parent_dir: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_dir):
		var dir_err: int = DirAccess.make_dir_recursive_absolute(parent_dir)
		if dir_err != OK:
			return dir_err
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(value, "\t"))
	f.close()
	return OK


# -- Variant binary I/O (apk_version_code only) --

## Read Variant from file. Returns default_value if file missing or unreadable.
static func read_var(path: String, default_value: Variant = null) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return default_value
	var v: Variant = f.get_var()
	f.close()
	return v


## Write Variant to file. Auto-creates parent dir. Returns OK or Error.
static func write_var(path: String, value: Variant) -> int:
	var parent_dir: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_dir):
		var dir_err: int = DirAccess.make_dir_recursive_absolute(parent_dir)
		if dir_err != OK:
			return dir_err
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_var(value)
	f.close()
	return OK


## Delete file at path. Safe — no-op if missing.
static func delete_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


# -- Temp manifest CSV (append-friendly) --

## Read temp manifest CSV. Each line is `file_name,md5`. Returns dict keyed by
## file_name with `{"md5": <hash>}` value (matches in-memory shape used by
## CdnUpdater). Empty dict if file missing or unreadable.
static func read_temp_csv(path: String) -> Dictionary:
	var result: Dictionary = {}
	if not FileAccess.file_exists(path):
		return result
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return result
	while not f.eof_reached():
		var parts: PackedStringArray = f.get_csv_line()
		if parts.size() < 2:
			continue
		var name: String = parts[0]
		if name.is_empty():
			continue
		result[name] = {"md5": parts[1]}
	f.close()
	return result


## Open temp manifest CSV for append. If file exists, seeks to end so new
## lines extend prior content (resume across restarts). If not, creates empty
## file. Returns FileAccess handle (caller closes via close()) or null on
## failure. Parent dir auto-created.
static func open_temp_csv_append(path: String) -> FileAccess:
	var parent_dir: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_dir):
		var dir_err: int = DirAccess.make_dir_recursive_absolute(parent_dir)
		if dir_err != OK:
			return null
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
		return f
	return FileAccess.open(path, FileAccess.WRITE)


# -- Outdated file cleanup --

## Walk `walk_root` recursively. Remove any file NOT listed in local_assets.
## Manifest files are always preserved.
## local_assets keys are relative paths (no root prefix).
static func remove_outdated(local_assets: Dictionary, walk_root: String = "") -> void:
	var actual_root: String = walk_root if not walk_root.is_empty() else root
	var protected: Array[String] = _outdated_protected()
	var all_files: Array[String] = []
	_walk(actual_root, all_files)
	for full_path: String in all_files:
		if full_path in protected:
			continue
		var rel: String = full_path.trim_prefix(root)
		# trim_prefix doesn't strip a leading slash if root lacked trailing one.
		rel = rel.lstrip("/")
		if not local_assets.has(rel):
			DirAccess.remove_absolute(full_path)


static func _walk(walk_root: String, out: Array[String]) -> void:
	var dir := DirAccess.open(walk_root)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full: String = walk_root.path_join(entry)
		if dir.current_is_dir():
			_walk(full, out)
		else:
			out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()


# -- APK version code tracking --

## Read stored APK version code. Default 0 (treats first launch as upgrade).
static func read_apk_version_code() -> int:
	return int(read_var(APK_VERSION_CODE_FILE, 0))


## Write current APK version code.
static func write_apk_version_code(code: int) -> int:
	return write_var(APK_VERSION_CODE_FILE, code)


## Wipe entire <root>. Called on APK upgrade detection — new APK = new
## res:// seed baseline, so persisted manifests + resume cookie + apk_code
## must all be discarded. Caller re-writes apk_version_code right after.
static func wipe_user_content() -> void:
	var protected: Array[String] = _wipe_protected()
	var all_files: Array[String] = []
	_walk(root, all_files)
	for full_path: String in all_files:
		if full_path in protected:
			continue
		DirAccess.remove_absolute(full_path)
