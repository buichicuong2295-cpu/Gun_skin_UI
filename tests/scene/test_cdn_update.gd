## CDN content update (CdnUpdate + addons/cdn): offline, the remote manifests stubbed and a fake downloader.
## Desktop skips the update (no ZPS res:// overlay); a newer remote version downloads the changed files only, saves
## them under CdnStorage.root, persists the manifests; the same version again is up to date; a failed file fails the
## run; the loading screen in CDN mode shows the bar and "n/m".
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_cdn_update.gd
extends Node

const ROOT := "user://cdn_test_/"

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


class _FakeDownloader:
	extends Node
	signal file_downloaded(file_name: String, bytes: PackedByteArray)
	signal file_failed(file_name: String, reason: String)
	var requested: Array = []
	var failName := ""

	func download_files(_host: String, names: Array[String], _files: Dictionary) -> void:
		for n in names:
			requested.append(n)
			await get_tree().process_frame
			if n == failName:
				file_failed.emit(n, "http 404")
				return
			file_downloaded.emit(n, ("content of " + n).to_utf8_buffer())

	func reset() -> void:
		pass


func _updater(localV: Dictionary, localP: Dictionary, remoteV: Dictionary, remoteP: Dictionary,
		dl: _FakeDownloader) -> CdnUpdater:
	var u := CdnUpdater.new()
	u._downloader = dl
	u.add_child(dl)
	u._stub_local_version = localV
	u._stub_local_project = localP
	u._stub_remote_version = remoteV
	u._stub_remote_project = remoteP
	add_child(u)
	return u


## start() and the signal it ends with: [name, arg]
func _run(u: CdnUpdater) -> Array:
	var out := []
	u.update_finished.connect(func(): out.append(["finished", null]))
	u.update_skipped.connect(func(r): out.append(["skipped", r]))
	u.update_failed.connect(func(r): out.append(["failed", r]))
	u.start()
	for i in 120:
		if not out.is_empty():
			break
		await get_tree().process_frame
	return out[0] if not out.is_empty() else ["none", null]


func _wipe() -> void:
	var all: Array[String] = []
	CdnStorage._walk(ROOT, all)
	for f in all:
		DirAccess.remove_absolute(f)


func run() -> int:
	CdnStorage.root = ROOT
	_wipe()
	_check("desktop: no update (isSupported false)", not CdnUpdate.isSupported())
	var called := [false]
	await CdnUpdate.run(func(): called[0] = true)
	await get_tree().process_frame  # done is deferred (no scene change inside main._ready)
	_check("desktop: run() goes straight on", called[0])

	var base := "https://cdn.example/ica_godot"
	var seedV := {"version": "3", "cdn_base_url": base}
	var seedP := {"files": {"a.txt": {"md5": "aa", "size": 1}, "b.txt": {"md5": "bb", "size": 1}}}
	var remoteV := {"version": "4", "cdn_base_url": base}
	var remoteP := {"files": {"a.txt": {"md5": "aa", "size": 1}, "b.txt": {"md5": "b2", "size": 1},
		"scenes/c.txt": {"md5": "cc", "size": 1}}}

	# no cdn_base_url in the seed: skipped
	var dl := _FakeDownloader.new()
	var r := await _run(_updater({"version": "3"}, seedP, remoteV, remoteP, dl))
	_check("no cdn_base_url: skipped (%s)" % [r], r[0] == "skipped")

	# newer remote: the changed files only
	dl = _FakeDownloader.new()
	var u := _updater(seedV, seedP, remoteV, remoteP, dl)
	var pct: Array = []
	u.progress_changed.connect(func(p, _c, _t): pct.append(p))
	r = await _run(u)
	dl.requested.sort()
	_check("newer remote: finished (%s)" % [r], r[0] == "finished")
	_check("downloads the changed files only (%s)" % [dl.requested], dl.requested == ["b.txt", "scenes/c.txt"])
	_check("files saved under the CDN root",
		FileAccess.get_file_as_string(ROOT.path_join("scenes/c.txt")) == "content of scenes/c.txt")
	_check("manifests persisted", CdnStorage.read_json(ROOT.path_join("version.manifest")).get("version") == "4"
		and CdnStorage.read_json(ROOT.path_join("project.manifest")).has("files"))
	_check("progress reaches 100 (%s)" % [pct.back() if pct.size() else -1], pct.size() > 2 and pct.back() == 100.0)

	# same version: up to date
	dl = _FakeDownloader.new()
	r = await _run(_updater(remoteV, remoteP, remoteV, remoteP, dl))
	_check("same version: skipped up_to_date (%s)" % [r], r[0] == "skipped" and r[1] == "up_to_date")
	_check("... nothing downloaded", dl.requested.is_empty())

	# a failed file fails the run
	_wipe()
	dl = _FakeDownloader.new()
	dl.failName = "b.txt"
	r = await _run(_updater(seedV, seedP, remoteV, remoteP, dl))
	_check("a file failing: update_failed (%s)" % [r], r[0] == "failed" and str(r[1]).begins_with("download:"))

	# no remote version.manifest (CDN not published: 404): the game goes on, no blocking popup
	var went := [false]
	CdnUpdate._onFailed(null, null, "version:fetch_failed", func(): went[0] = true)
	_check("remote version.manifest missing: the game goes on", went[0])

	# the loading screen in CDN mode
	var scene := LoaderScene.new()
	scene.cdnMode = true
	add_child(scene)
	await get_tree().process_frame
	scene.setCdnProgress(55.0, 3, 7)
	await get_tree().process_frame
	_check("CDN loading screen: bar + n/m (%.0f, '%s')" % [scene._loadingBar.value, scene._hint.text],
		is_equal_approx(scene._loadingBar.value, 55.0) and scene._hint.text == "3/7")
	_check("... no resource loading started", not scene._started)
	scene.queue_free()
	_check("version string without a manifest: no content version", CdnUpdate.getContentVersion() == "")
	_wipe()
	return _fail
