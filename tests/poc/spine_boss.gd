## Render boss_arlong via SpineUtils (multiply fix) — run: godot --path . -s res://tests/poc/spine_boss.gd
extends SceneTree

func _initialize() -> void:
	var sp := SpineUtils.create("res://assets/poc/spine/boss_arlong.atlas", "res://assets/poc/spine/boss_arlong.spine-json")
	root.add_child(sp)
	sp.position = Vector2(320, 700)
	sp.scale = Vector2(0.4, 0.4)
	sp.get_animation_state().set_animation("idle", true, 0)
	await create_timer(0.5).timeout
	root.get_viewport().get_texture().get_image().save_png("res://tests/poc/boss_full.png")
	quit()
