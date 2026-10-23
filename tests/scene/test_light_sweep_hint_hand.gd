## ShaderUtils.lightSweep / lightSweep2 / animLightSweep (AnimationUtils.lightSweep: pivot -1 -> 2, repeat) and
## UIUtils.addHintHand (bubble + tapping hand, 4 rotation quadrants, scale-in, no input).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_light_sweep_hint_hand.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _img(root: Control, frame: String, p: Vector2) -> TextureRect:
	var img := TextureRect.new()
	img.texture = ResMgr.getTexture(frame)
	img.size = img.texture.get_size() if img.texture else Vector2(100, 100)
	img.position = p
	root.add_child(img)
	return img


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.2, 0.3)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var a := _img(root, "guild_top1.png", Vector2(40, 40))
	var b := _img(root, "guild_top1.png", Vector2(240, 40))
	var c := _img(root, "guild_top1.png", Vector2(440, 40))
	# static band through the centre / the left edge
	ShaderUtils.lightSweep2(a, 0.5, 60, 1, 0.7)
	ShaderUtils.lightSweep2(b, 0.0, 60, 0.6, 1.0)
	ShaderUtils.lightSweep(c)
	var mat := a.material as ShaderMaterial
	_check("lightSweep2: material + size", mat != null and mat.get_shader_parameter("u_size") == a.size \
		and is_equal_approx(float(mat.get_shader_parameter("u_pivot")), 0.5))
	var same := ShaderUtils.lightSweep2(a, 0.2)
	_check("lightSweep2 again keeps the material", same == mat and is_equal_approx(float(mat.get_shader_parameter("u_pivot")), 0.2))
	ShaderUtils.lightSweep2(a, 0.5)
	await _wait(0.2)
	await _shot("sweep_static")
	# AnimationUtils.lightSweep(_imgBg, 1.5, 1, 60, repeat 1, width 1, bright 0.4) (EndlessBossShopPack)
	var d := _img(root, "guild_top1.png", Vector2(40, 300))
	ShaderUtils.animLightSweep(d, 1.5, 1, 60, 1, 1, 0.4)
	var dm := d.material as ShaderMaterial
	_check("animLightSweep starts at -1", is_equal_approx(float(dm.get_shader_parameter("u_pivot")), -1.0))
	await _wait(0.75)
	var pv := float(dm.get_shader_parameter("u_pivot"))
	_check("animLightSweep: half way at 0.5 (%.2f)" % pv, absf(pv - 0.5) < 0.15)
	await _shot("sweep_anim_mid")
	await _wait(2.0)
	pv = float(dm.get_shader_parameter("u_pivot"))
	_check("animLightSweep repeat 1: stopped off the node (%.2f)" % pv, pv > 2.0)
	await _wait(0.5)
	_check("animLightSweep repeat 1: no more sweep", absf(float(dm.get_shader_parameter("u_pivot")) - pv) < 0.001)
	ShaderUtils.clearGLProgramState(d)
	_check("clearGLProgramState", d.material == null and not d.has_meta(ShaderUtils.META_TWEEN))
	# hint hands: the 4 quadrants
	var hands := []
	var rots := [45.0, 135.0, 225.0, 315.0]
	for i in rots.size():
		var target := ColorRect.new()
		target.color = Color(1, 0.3, 0.3)
		target.size = Vector2(10, 10)
		target.position = Vector2(110 + 140 * i, 700) - target.size * 0.5
		target.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(target)
		hands.append(UIUtils.addHintHand(root, Vector2(110 + 140 * i, 700), rots[i]))
	var h0: Control = hands[0]
	_check("hint hand: named, no input, scales in", h0.name == "nodeHintHand" and h0.mouse_filter == Control.MOUSE_FILTER_IGNORE \
		and h0.scale.x < 0.5)
	await _wait(0.3)
	_check("hint hand: scaled to 1", h0.scale.is_equal_approx(Vector2.ONE) and h0.get_child_count() == 2)
	var hand0: Control = h0.get_child(1)
	_check("hint hand: turned, half size", is_equal_approx(hand0.rotation_degrees, 45) and hand0.scale.is_equal_approx(Vector2(0.5, 0.5)))
	await _shot("hint_hand_a")
	await _wait(0.45)
	await _shot("hint_hand_b")
	var defHand := UIUtils.addHintHand(root, Vector2(320, 900))
	_check("hint hand default 135", is_equal_approx((defHand.get_child(1) as Control).rotation_degrees, 135))
	await _wait(0.3)
	await _shot("hint_hand_c")
	root.queue_free()
	return _fail
