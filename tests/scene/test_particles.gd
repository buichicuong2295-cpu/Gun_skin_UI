## Every Cocos particle plist in assets/ loads (texture file or embedded data) and emits.
## Visual check (needs a window): godot --path . res://tests/runner.tscn -- res://tests/scene/test_particles.gd <out.png>
extends Node


func run() -> int:
	var files: Array[String] = []
	_collect("res://assets", files)
	var fail := 0
	var systems: Array[CCParticleSystem] = []
	var cols := 6
	var cell := Vector2(640.0 / cols, 1136.0 / ceilf(files.size() / float(cols)))
	for i in files.size():
		var p := CCParticleSystem.create(files[i])
		if p.texture == null:
			print("FAIL no texture: ", files[i])
			fail += 1
		p.position = Vector2((i % cols + 0.5) * cell.x, (i / cols + 0.5) * cell.y)
		p.scale = Vector2.ONE * 0.35
		add_child(p)
		systems.append(p)
	await get_tree().create_timer(2.5).timeout
	for i in systems.size():
		# slow emitters (1 particle / s) may not have fired yet on a busy machine: step them 3 s more by hand
		for k in 60:
			if not is_instance_valid(systems[i]) or systems[i].particleCount > 0:
				break
			systems[i]._process(0.05)
		if is_instance_valid(systems[i]) and systems[i].particleCount == 0 and systems[i].duration < 0:
			print("FAIL nothing emitted: ", files[i])
			fail += 1
	print("particles: %d plists" % files.size())
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" and args.size() >= 2:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[1])
		print("SHOT ", args[1])
	return fail


func _collect(dir: String, out: Array[String]) -> void:
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d), out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".plist"):
			var path := dir.path_join(f)
			var fa := FileAccess.open(path, FileAccess.READ)
			if fa and fa.get_as_text().contains("emitterType"):
				out.append(path)
