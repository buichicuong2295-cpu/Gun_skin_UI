## Every gun skin of gun_skin_config.json builds its spine, idles and plays its shoot animation.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_gun_skins.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	GunSkin._load()
	var ids: Array = GunSkin._configs.keys()
	_check("gun skin configs (%d)" % ids.size(), ids.size() >= 100)
	var root := Node2D.new()
	add_child(root)
	var built := 0
	var missing := []
	var cols := 9
	var skins: Array[GunSkin] = []
	for i in ids.size():
		var g := GunSkin.create(int(ids[i]), 0, 0)
		if g == null or g._spine == null:
			missing.append(ids[i])
			continue
		built += 1
		# the cannon points right in the skin: show it pointing up in a grid
		g.position = Vector2(30 + (i % cols) * 68, 1120 - (i / cols) * 90)
		g.rotation_degrees = -90
		g.scale = Vector2.ONE * 0.4
		root.add_child(g)
		skins.append(g)
	if not missing.is_empty():
		print("  no spine: ", missing)
	_check("gun skins built %d/%d" % [built, ids.size()], built == ids.size())
	await get_tree().create_timer(0.5).timeout
	for g in skins:
		g.playAnimShoot()
	await get_tree().process_frame  # a short shot anim may already be over after 0.1 s on a busy machine
	var shooting := skins.filter(func(g): return g._spine.get_animation_state().get_current(0) != null \
		and g.isShootAnimationName(g._spine.get_animation_state().get_current(0).get_animation().get_name()))
	_check("shoot animations %d/%d" % [shooting.size(), skins.size()], shooting.size() == skins.size())
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("gun_skins.png"))
	root.queue_free()
	# stickers sent when I catch a boss (chat emo frames from the skin config)
	var messi := GunSkin.create(20923, 0, 0)
	_check("messi boss sticker", messi.getSticker(messi._cfg.get("onCaughtBoss")) == "sticker_messi.png")
	messi.free()
	return _fail
