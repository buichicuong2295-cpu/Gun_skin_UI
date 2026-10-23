## iPhone notch / home indicator check on the PC (SafeArea letterbox, as the JS client): with env SAFE_AREA="top,bottom"
## (window px, default 68,39 = iPhone 15 Pro in a 450 px wide window) the game is drawn in the safe area with black
## bands; the shot shows the lobby, the visible rect must have the safe area's aspect.
## Run (needs a window): RUNNER_WINDOW=450x975 SAFE_AREA=68,39 godot --path . res://tests/runner.tscn -- res://tests/scene/visual_safe_area.gd <out_dir>
## Writes <out_dir>/safe_<w>x<h>/lobby.png. Headless: RESULT OK at once.
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		return 0
	if OS.get_environment("SAFE_AREA") == "":
		OS.set_environment("SAFE_AREA", "68,39")
	var ws := get_window().size
	var dir: String = args[1].path_join("safe_%dx%d" % [ws.x, ws.y])
	DirAccess.make_dir_recursive_absolute(dir)
	var ins := SafeArea.windowInsets()
	SafeArea.applyLetterbox()
	await get_tree().process_frame
	var vr := get_viewport().get_visible_rect()
	var want := float(ws.x) / (ws.y - ins.x - ins.y)
	_check("visible rect %s has the safe area's aspect %.3f" % [vr.size, want], absf(vr.size.x / vr.size.y - want) < 0.01)
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 785123
	lm.getMyUserInfo()["level"] = 120
	lm.getMyUserInfo()["gold"] = 123456789
	lm.getData()["timesEnterMenu"] = 1
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.5).timeout
	for p in get_tree().root.find_children("*", "PopupBehavior", true, false):
		p.queue_free()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("lobby.png"))
	return _fail
