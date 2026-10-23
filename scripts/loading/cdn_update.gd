## CdnUpdate — the content update at boot (port of the native ScreenUpdateAssets / AssetUpdate flow, built on the m3
## CDN library: addons/cdn). Before the login screen: the loading screen shows the download (bar + "n/m"), the files
## that changed on the CDN (zunner pack-godot: version.manifest + project.manifest) are saved under the ZPS engine's
## CDN cache, then the engine restarts (ZpsPlatform.reset_engine) so res:// reads the new files.
## Skipped (straight to the game) on desktop / editor, on an engine without the ZPS res:// overlay (a downloaded file
## would never be read) and without a seed res://version.manifest (zunner build-godot writes it, with cdn_base_url).
## No remote version.manifest (not published / no network): the game goes on with its own content. An error while
## downloading: ScreenUpdateAssets.onUpdateError "check_network_and_try_again"; Retry runs it again (m3), Exit quits.
class_name CdnUpdate
extends RefCounted

const LOGTAG := "[CdnUpdate]"
const SEED_VERSION_PATH := "res://version.manifest"


## true when an update can be applied on this build
static func isSupported() -> bool:
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		return false
	if not ClassDB.class_has_method("FileAccess", "get_cdn_cached_path"):
		print(LOGTAG, " no ZPS res:// overlay in this engine: skip")
		return false
	return FileAccess.file_exists(SEED_VERSION_PATH)


## the content version (version.manifest "version": the CDN pipeline's publish number), "" without a manifest;
## GameUtils.getClientVersionString's GAME_CONFIG.SCRIPT_VERSION
static func getContentVersion() -> String:
	if not FileAccess.file_exists(SEED_VERSION_PATH):
		return ""
	var m := CdnStorage.read_json(SEED_VERSION_PATH)
	return str(m.get("version", "")) if not m.is_empty() else ""


## the update, then done() (nothing to apply / skipped); after a patch the engine restarts instead
static func run(done: Callable) -> void:
	if not isSupported():
		# deferred: run() is called from main._ready, while the tree is still adding the main scene; changing the scene
		# there fails ("Parent node is busy adding/removing children") and the game closed on desktop
		done.call_deferred()
		return
	var scene := LoaderScene.new()
	scene.cdnMode = true
	(Engine.get_main_loop() as SceneTree).change_scene_to_node(scene)
	await scene.ready
	var updater := CdnUpdater.new()
	scene.add_child(updater)
	updater.progress_changed.connect(scene.setCdnProgress)
	updater.update_skipped.connect(func(reason: String):
		print(LOGTAG, " skipped: ", reason)
		done.call())
	updater.update_finished.connect(func():
		print(LOGTAG, " patched: restart")
		scene.setCdnProgress(100.0, 0, 0)
		var zps := ZpsPlatform.get_instance()
		if zps.is_available():
			zps.reset_engine()
		else:
			done.call())
	updater.update_failed.connect(func(reason: String): _onFailed(updater, scene, reason, done))
	updater.start()


static func _onFailed(updater: CdnUpdater, scene: LoaderScene, reason: String, done: Callable) -> void:
	push_warning("%s failed: %s" % [LOGTAG, reason])
	if reason.begins_with("version:"):
		# no remote version.manifest (this build's CDN not published yet: 404, or no network): nothing was downloaded,
		# the app's own content is consistent -> the game goes on (a blocking popup here locked everyone out)
		print(LOGTAG, " no remote version (%s): play with the built-in content" % reason)
		done.call()
		return
	var msg := Localization.text("lang_update_failed") + "\n" + Localization.text("check_network_and_try_again")
	if not GC.isLive():
		msg += "\n(" + reason + ")"
	PopupManager.showPopupConfirm("CdnUpdateError", msg, "",
		func():
			updater.reset()
			scene.setCdnProgress(0.0, 0, 0)
			updater.start(),
		func(): (Engine.get_main_loop() as SceneTree).quit())
