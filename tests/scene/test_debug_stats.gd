## DebugOverlay (cc.director.setDisplayStats): turned on over the lobby, the 3 Cocos lines ("GL verts: n",
## "GL calls: n", "<fps> / <spf>") show numbers after a few frames, bottom-left in the visible rect, input passes.
## Headless (dummy renderer) the render counts are 0: only the format is checked there.
## Run (window, shot): godot --path . res://tests/runner.tscn -- res://tests/scene/test_debug_stats.gd <out_dir>
## In the notch letterbox: RUNNER_WINDOW=450x975 SAFE_AREA=68,39 (same command)
## Writes <out_dir>/debug_stats.png.
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var overlay := get_node_or_null("/root/DebugOverlay")
	_check("DebugOverlay autoload", overlay != null)
	if overlay == null:
		return _fail
	_check("hidden under the test runner", not overlay.isDisplayStats())
	var windowed := DisplayServer.get_name() != "headless"
	SafeArea.applyLetterbox()  # main._ready (no-op without env SAFE_AREA / a notch)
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
	overlay.setDisplayStats(true, false)  # not saved: the game's setting stays
	await get_tree().create_timer(1.2).timeout  # 2 refreshes (0.5 s)
	var lines: PackedStringArray = overlay.getStatsText().split("\n")
	print("stats: ", " | ".join(lines))
	_check("3 lines", lines.size() == 3)
	if lines.size() == 3:
		var verts := lines[0].trim_prefix("GL verts: ")
		var calls := lines[1].trim_prefix("GL calls: ")
		var fs := lines[2].split(" / ")
		_check("GL verts number '%s'" % verts, lines[0].begins_with("GL verts: ") and verts.is_valid_int())
		_check("GL calls number '%s'" % calls, lines[1].begins_with("GL calls: ") and calls.is_valid_int())
		_check("fps / spf numbers '%s'" % lines[2], fs.size() == 2 and fs[0].is_valid_float() and fs[1].is_valid_float())
		_check("fps > 0", fs.size() == 2 and fs[0].to_float() > 0)
		if windowed:  # the dummy renderer counts nothing
			_check("GL verts > 0", verts.to_int() > 0)
			_check("GL calls > 0", calls.to_int() > 0)
			_check("spf > 0", fs.size() == 2 and fs[1].to_float() > 0)
	var panel := overlay.get_node("Stats") as Control
	var vr := get_viewport().get_visible_rect()
	var r := panel.get_global_rect()
	_check("bottom-left %s in %s" % [r, vr], is_equal_approx(r.position.x, 0) and absf(r.end.y - vr.size.y) < 1.0)
	_check("ignores the mouse", panel.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and (panel.get_child(0) as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var args := OS.get_cmdline_user_args()
	if windowed and args.size() >= 2:
		DirAccess.make_dir_recursive_absolute(args[1])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[1].path_join("debug_stats.png"))
		print("shot: ", args[1].path_join("debug_stats.png"))
	overlay.setDisplayStats(false, false)
	_check("hidden again", not overlay.isDisplayStats() and not overlay.is_processing())
	return _fail
