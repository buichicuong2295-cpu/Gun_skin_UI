## iPhone notch / home indicator check on the PC: the screens are built with SafeArea insets (env SAFE_AREA="top,bottom",
## default 97,56 = iPhone 15 Pro: Dynamic Island 59 pt + home indicator 34 pt at 390 pt wide), the unsafe bands and a
## Dynamic Island are drawn over the screenshot, and every visible button / text / icon still inside a band is a FAIL.
## The same screens without the insets ("before") show what the phone showed.
## Run (needs a window): RUNNER_WINDOW=450x975 godot --path . res://tests/runner.tscn -- res://tests/scene/visual_safe_area.gd <out_dir>
## Writes <out_dir>/safe_<w>x<h>/<screen>_<before|after>.png. Headless: RESULT OK at once.
extends Node

var _fail := 0
var _dir := ""
var _overlay: CanvasLayer = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _insetsFromEnv() -> Vector2:
	var env := OS.get_environment("SAFE_AREA")
	if env == "":
		return Vector2(97, 56)
	var p := env.split(",")
	return Vector2(float(p[0]), float(p[1]) if p.size() > 1 else 0.0)


## the unsafe bands (red, translucent) + a Dynamic Island pill, over everything
func _drawOverlay(ins: Vector2) -> void:
	if _overlay:
		_overlay.queue_free()
	_overlay = CanvasLayer.new()
	_overlay.layer = 128
	add_child(_overlay)
	var vr := get_viewport().get_visible_rect()
	var top := ColorRect.new()
	top.color = Color(1, 0, 0, 0.25)
	top.position = Vector2.ZERO
	top.size = Vector2(vr.size.x, ins.x)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(top)
	var bot := ColorRect.new()
	bot.color = Color(1, 0, 0, 0.25)
	bot.position = Vector2(0, vr.size.y - ins.y)
	bot.size = Vector2(vr.size.x, ins.y)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(bot)
	var island := Panel.new()  # Dynamic Island: ~126 x 37 pt, 11 pt from the top
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.BLACK
	sb.set_corner_radius_all(30)
	island.add_theme_stylebox_override("panel", sb)
	var k := vr.size.x / 390.0
	island.size = Vector2(126 * k, 37 * k)
	island.position = Vector2((vr.size.x - island.size.x) * 0.5, 11 * k)
	island.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(island)
	var home := Panel.new()  # home indicator: 134 x 5 pt, 8 pt from the bottom
	var hb := StyleBoxFlat.new()
	hb.bg_color = Color(0, 0, 0, 0.9)
	hb.set_corner_radius_all(4)
	home.add_theme_stylebox_override("panel", hb)
	home.size = Vector2(134 * k, 5 * k)
	home.position = Vector2((vr.size.x - home.size.x) * 0.5, vr.size.y - 13 * k)
	home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(home)


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(n + ".png"))


## visible buttons / texts / icons (not backgrounds) of `root` inside the unsafe bands
func _inBands(root: Node, ins: Vector2) -> Array:
	var vr := get_viewport().get_visible_rect()
	var bands := [Rect2(0, 0, vr.size.x, ins.x), Rect2(0, vr.size.y - ins.y, vr.size.x, ins.y)]
	var out := []
	for c in root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree() or ctl.modulate.a < 0.05:
			continue
		var kind := ""
		if ctl is BaseButton:
			kind = "button"
		elif ctl is Label or ctl is RichTextLabel:
			if str(ctl.get("text")).strip_edges() == "":
				continue
			kind = "text"
		elif ctl is TextureRect and (ctl as TextureRect).texture != null:
			kind = "image"
		else:
			continue
		var r := ctl.get_global_rect().abs()
		if r.size.x * r.size.y >= vr.size.x * vr.size.y * 0.3:  # backgrounds fill the screen on purpose
			continue
		for b in bands:
			var hit: Rect2 = r.intersection(b)
			if hit.size.x * hit.size.y > r.size.x * r.size.y * 0.25:  # a quarter of it under the notch / home bar
				out.append("%s %s %s" % [kind, root.get_path_to(ctl), r])
				break
	return out


func _lobby(ins: Vector2, tag: String) -> void:
	SafeArea.force(ins)
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.5).timeout
	for p in get_tree().root.find_children("*", "PopupBehavior", true, false):
		p.queue_free()
	await get_tree().create_timer(0.5).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	_drawOverlay(_insetsFromEnv())
	await _shot("lobby_" + tag)
	var bad := _inBands(lobby, _insetsFromEnv())
	if tag == "after":
		for b in bad:
			print("  under the notch / home bar: ", b)
		_check("lobby: nothing under the notch / home bar (%d)" % bad.size(), bad.is_empty())
	else:
		print("  before: %d buttons / texts / icons under the notch / home bar" % bad.size())


func run() -> int:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		return 0
	var ws := get_window().size
	_dir = args[1].path_join("safe_%dx%d" % [ws.x, ws.y])
	DirAccess.make_dir_recursive_absolute(_dir)
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 785123
	lm.getMyUserInfo()["level"] = 120
	lm.getMyUserInfo()["gold"] = 123456789
	lm.getData()["timesEnterMenu"] = 1
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	var ins := _insetsFromEnv()
	print("insets top %.0f bottom %.0f (canvas px), visible %s" % [ins.x, ins.y, get_viewport().get_visible_rect().size])
	await _lobby(Vector2.ZERO, "before")
	await _lobby(ins, "after")
	SafeArea.force(Vector2(-1, -1))
	return _fail
