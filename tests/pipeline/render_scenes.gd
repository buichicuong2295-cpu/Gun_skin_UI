## Screenshot generated scenes for visual review (needs a window: run without --headless).
## Run: godot --path . -s res://tests/pipeline/render_scenes.gd -- <out_dir> <scene.tscn|dir> [...]
## Components placed by code in Cocos (content off-screen) are centred so they are visible.
extends SceneTree

const VIEW := Vector2(640, 1136)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scenes: Array[String] = []
	for a in args.slice(1):
		if a.ends_with(".tscn"):
			scenes.append(a)
		else:
			for f in DirAccess.get_files_at(a):
				if f.ends_with(".tscn"):
					scenes.append(a.path_join(f))
	for path in scenes:
		var ps := load(path) as PackedScene
		if ps == null:
			print("LOAD FAIL ", path)
			continue
		var bg := ColorRect.new()
		bg.color = Color(0.2, 0.2, 0.25)
		bg.size = VIEW
		root.add_child(bg)
		var n := ps.instantiate()
		root.add_child(n)
		await process_frame
		_fitToView(n)
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var name := path.trim_prefix("res://scenes/").get_basename().replace("/", "__")
		root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
		print("SHOT ", path)
		n.queue_free()
		bg.queue_free()
		await process_frame
	quit()


func _fitToView(n: Node) -> void:
	var r := Rect2()
	var first := true
	for c in n.find_children("*", "Control", true, false):
		var cc := c as Control
		if not cc.is_visible_in_tree() or cc.size == Vector2.ZERO:
			continue
		var gr := cc.get_global_rect().abs()
		r = gr if first else r.merge(gr)
		first = false
	if first or Rect2(Vector2.ZERO, VIEW).encloses(r):
		return
	if n is Control:
		(n as Control).position += VIEW * 0.5 - r.get_center()
