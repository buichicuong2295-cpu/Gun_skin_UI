## EffectGlowRect.highlight (inner glows pulse every 2 s, streaks run every 3 s, sparkles hidden) / highlight2 (streaks
## only, still sparkles) / highlight3 / stopHighlight; AchievementPanel.unlock (the lock shakes, opens, the panel fades).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_glow_rect_lock.gd [shot_dir]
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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.14, 0.25)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var g1 := EffectGlowRect.create(200, 120)
	g1.position = Vector2(320, 200)
	root.add_child(g1)
	var g2 := EffectGlowRect.create(200, 120)
	g2.position = Vector2(320, 450)
	root.add_child(g2)
	var g3 := EffectGlowRect.create(200, 120)
	g3.position = Vector2(320, 700)
	root.add_child(g3)
	_check("created stopped", not g1.visible and g1._glowIn1 != null and g1._highlight1 != null)
	g1.highlight()
	g2.highlight2()
	g3.highlight3()
	_check("highlight: glows + streaks shown, sparkles hidden", g1.visible and g1._glowIn1.visible and g1._highlight2.visible \
		and not g1._sparkles.visible and g1._tweens.size() == 10)
	_check("highlight2: streaks only, still sparkles", g2._sparkles.visible and g2._tweens.size() == 6 \
		and float((g2._sparkles.material as ShaderMaterial).get_shader_parameter("running")) == 0.0)
	await _wait(0.2)
	_check("highlight: glow in 1 fading in", g1._glowIn1.modulate.a > 0.5 and g1._glowIn1.scale.x > 1.0)
	await _shot("glow_rect_0_2")
	await _wait(0.6)
	_check("streak running left", g1._highlight1.position.x < g1._posHighlight.x)
	await _shot("glow_rect_0_8")
	await _wait(0.8)
	await _shot("glow_rect_1_6")
	g1.stopHighlight()
	_check("stopHighlight", not g1.visible and g1._tweens.is_empty())
	# AchievementPanel.unlock
	var panel := AchievementPanel.new()
	root.add_child(panel)
	panel.position = root.size * 0.5
	var lock: Control = panel.ui("_panelLock")
	lock.visible = true
	lock.modulate.a = 1
	lock.mouse_filter = Control.MOUSE_FILTER_STOP
	g2.stopHighlight()
	g3.stopHighlight()
	panel.unlock()
	await _wait(0.3)
	_check("unlock: the lock shakes", absf(panel.ui("_imgLockBody").rotation_degrees) > 1)
	await _shot("achievement_unlock_0_3")
	await _wait(0.6)
	await _shot("achievement_unlock_0_9")
	await _wait(1.0)
	_check("unlock: the panel faded, touches through", lock.modulate.a < 0.05 and lock.mouse_filter == Control.MOUSE_FILTER_IGNORE \
		and panel.ui("_imgBackgroundProgressBar").visible)
	root.queue_free()
	return _fail
