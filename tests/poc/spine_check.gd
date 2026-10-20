## Spine 4.2 load check for GĐ0 — run: godot --path . -s res://tests/poc/spine_check.gd
extends SceneTree

const DIR := "res://assets/poc/spine/"
const NAMES := ["Nemo", "dragon_golden", "boss_arlong", "SailorMoon", "VipDiamondAvatar"]

func _initialize() -> void:
	print("engine=", Engine.get_version_info().string, " spine_class=", ClassDB.class_exists("SpineSprite"))
	var x := 0
	for n in NAMES:
		var atlas = load(DIR + n + ".atlas")
		var skel = load(DIR + n + ".spine-json")
		if atlas == null or skel == null:
			print("FAIL load ", n, " atlas=", atlas, " skel=", skel)
			continue
		var data := SpineSkeletonDataResource.new()
		data.atlas_res = atlas
		data.skeleton_file_res = skel
		if not data.is_skeleton_data_loaded():
			print("FAIL parse ", n)
			continue
		var anims: Array = []
		for a in data.get_animations():
			anims.append(a.get_name())
		print("OK ", n, " bones=", data.get_bones().size(), " anims=", anims)
		var sp := SpineSprite.new()
		sp.skeleton_data_res = data
		if data.get_skins().size() > 1:
			sp.get_skeleton().set_skin_by_name(data.get_skins()[1].get_name())
			sp.get_skeleton().set_slots_to_setup_pose()
		var anim: String = "idle" if anims.has("idle") else anims[0]
		sp.get_animation_state().set_animation(anim, true, 0)
		sp.get_animation_state().update(0.5)
		sp.get_animation_state().apply(sp.get_skeleton())
		sp.get_skeleton().update_world_transform(SpineConstant.Physics_Update)
		var b: Rect2 = sp.get_skeleton().get_bounds()
		# fit into a 300x360 cell
		var k: float = min(300.0 / max(b.size.x, 1.0), 360.0 / max(b.size.y, 1.0))
		var cell := Vector2(20 + (x % 2) * 310, 20 + (x / 2) * 370)
		sp.scale = Vector2(k, k)
		sp.position = cell + (Vector2(150, 180) - (b.position + b.size * 0.5) * k)
		root.add_child(sp)
		print("   anim=", anim, " bounds=", b)
		x += 1
	await create_timer(1.0).timeout
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/poc/spine_check.png")
	print("screenshot saved")
	quit()
