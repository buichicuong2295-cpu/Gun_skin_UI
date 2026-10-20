## Every wing item builds from wing_layout.json (sprites / spine + flapping actions); a seat wears bat wings.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_wings.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	Wings._load()
	var ids: Array = Wings._layouts.keys()
	_check("wing layouts (%d)" % ids.size(), ids.size() >= 50)
	var root := Node2D.new()
	add_child(root)
	var built := 0
	var cols := 6
	for i in ids.size():
		var w := Wings.create(int(ids[i]))
		if w == null:
			print("  no wing ", ids[i])
			continue
		built += 1
		w.position = Vector2(55 + (i % cols) * 106, 70 + (i / cols) * 120)
		w.rotation_degrees = -90  # pointing up like a bottom seat aiming up
		w.scale = Vector2.ONE * 0.35
		root.add_child(w)
	_check("wings built %d/%d" % [built, ids.size()], built == ids.size())
	await get_tree().create_timer(1.0).timeout
	var bat := root.get_child(ids.find("20004")) if ids.has("20004") else null
	if bat:
		var w1 := bat.find_child("wing1", true, false) as Node2D
		var r0 := w1.rotation_degrees if w1 else 0.0
		await get_tree().create_timer(0.5).timeout
		_check("bat wing flaps", w1 != null and not is_equal_approx(w1.rotation_degrees, r0))
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("wings_all.png"))
	root.queue_free()
	return _fail
