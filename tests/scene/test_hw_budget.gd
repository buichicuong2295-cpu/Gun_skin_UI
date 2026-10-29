## Hardware budget measurement (Android min spec study): runs test_perf.gd's scenarios (and other tests wrapped by it)
## and samples, for each recorded scenario, the absolute render / memory monitors every frame: draw calls, primitives,
## objects, texture memory, video memory, buffer memory, static memory, node / orphan counts, TIME_PROCESS /
## TIME_PHYSICS_PROCESS, plus the GPU time of the root viewport. Env HW_OVERDRAW=1 also estimates the overdraw every
## 30 frames (sum of the on-screen area of the visible textured canvas items / screen area; spines and particles counted
## by their bounding rect where known) — that walk costs a few ms, so keep it off for the frame times.
## Env HW_SCENARIOS: the PERF_SCENARIO list passed to test_perf (default: boot,lobby,room + wrapped heavy tests).
## Run (windowed, vsync off by test_perf): godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_hw_budget.gd
extends Node

const DEFAULT := "boot,lobby,room,wrap:res://tests/scene/test_room_pool.gd,wrap:res://tests/scene/test_dragon_gacha.gd,wrap:res://tests/scene/test_baucua_perf.gd,wrap:res://tests/scene/test_endless_boss.gd,wrap:res://tests/scene/test_event16.gd,wrap:res://tests/scene/test_event30.gd,wrap:res://tests/scene/test_blind_box.gd,wrap:res://tests/scene/test_effect_confetti.gd"


class _Sampler extends Node:
	var perf: Node
	var stats := {}  # scenario -> {key: [sum, max, n]}
	var order: Array = []
	var overdraw := OS.get_environment("HW_OVERDRAW") == "1"
	var _frame := 0
	var _vp: RID

	func _ready() -> void:
		_vp = get_viewport().get_viewport_rid()

	func _add(s: Dictionary, k: String, v: float) -> void:
		var a: Array = s.get(k, [0.0, -1e30, 0])
		a[0] += v
		a[1] = maxf(a[1], v)
		a[2] += 1
		s[k] = a

	func _process(_d: float) -> void:
		if perf == null or not perf._rec:
			return
		var name: String = perf._name
		if not stats.has(name) and OS.get_environment("HW_TEXDUMP") == "1":
			_texDump(name)
		if not stats.has(name):
			stats[name] = {}
			order.append(name)
		var s: Dictionary = stats[name]
		var P := Performance
		_add(s, "draws", P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_add(s, "prims", P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		_add(s, "objs", P.get_monitor(P.RENDER_TOTAL_OBJECTS_IN_FRAME))
		_add(s, "texMB", P.get_monitor(P.RENDER_TEXTURE_MEM_USED) / 1048576.0)
		_add(s, "vidMB", P.get_monitor(P.RENDER_VIDEO_MEM_USED) / 1048576.0)
		_add(s, "bufMB", P.get_monitor(P.RENDER_BUFFER_MEM_USED) / 1048576.0)
		_add(s, "staticMB", P.get_monitor(P.MEMORY_STATIC) / 1048576.0)
		_add(s, "nodes", P.get_monitor(P.OBJECT_NODE_COUNT))
		_add(s, "orphans", P.get_monitor(P.OBJECT_ORPHAN_NODE_COUNT))
		_add(s, "objects", P.get_monitor(P.OBJECT_COUNT))
		_add(s, "procMs", P.get_monitor(P.TIME_PROCESS) * 1000.0)
		_add(s, "physMs", P.get_monitor(P.TIME_PHYSICS_PROCESS) * 1000.0)
		_add(s, "gpuMs", RenderingServer.viewport_get_measured_render_time_gpu(_vp))
		_add(s, "rcpuMs", RenderingServer.viewport_get_measured_render_time_cpu(_vp) + RenderingServer.get_frame_setup_time_cpu())
		_frame += 1
		if overdraw and _frame % 30 == 0:
			var o := _overdraw()
			_add(s, "overdraw", o[0])
			_add(s, "fullLayers", o[1])
			_add(s, "addItems", o[2])

	## the textures in VRAM when a scenario starts (HW_TEXDUMP=1): total, count, by folder, the biggest
	func _texDump(label: String) -> void:
		var m := ""
		for d in ClassDB.class_get_method_list("RenderingServer"):
			if String(d.name).contains("debug_usage"):
				m = d.name
		if m == "":
			_cacheDump(label)
			return
		var list: Array = RenderingServer.call(m)
		var total := 0
		var byDir := {}
		list.sort_custom(func(a, b): return a.bytes > b.bytes)
		for t in list:
			total += int(t.bytes)
			var p := String(t.path)
			var parts := p.trim_prefix("res://").split("/")
			var k := "/".join(parts.slice(0, mini(5, parts.size() - 1))) if p != "" else "(runtime)"
			byDir[k] = byDir.get(k, 0) + int(t.bytes)
		print("HW texdump before [%s]: %d textures, %.1f MB" % [label, list.size(), total / 1048576.0])
		var keys := byDir.keys()
		keys.sort_custom(func(a, b): return byDir[a] > byDir[b])
		for k in keys.slice(0, 12):
			print("    %7.1f MB %s" % [byDir[k] / 1048576.0, k])
		for t in list.slice(0, 8):
			print("    %6.1f MB %dx%d %s %s" % [t.bytes / 1048576.0, t.width, t.height, t.format, t.path])

	## no texture debug usage in this build: the ResourceManager cache (textures + spine atlas pages), RGBA8 bytes
	func _cacheDump(label: String) -> void:
		var cache: Dictionary = ResourceManager.getInstance()._cache
		var byDir := {}
		var total := 0
		var seen := {}
		var big: Array = []
		for p in cache:
			var r = cache[p]
			var texs: Array = []
			if r is Texture2D:
				texs.append([p, r])
			elif r != null and r.get_class() == "SpineAtlasResource":
				for t in r.get("textures"):
					if t:
						texs.append([t.resource_path, t])
			for e in texs:
				if seen.has(e[0]):
					continue
				seen[e[0]] = true
				var t: Texture2D = e[1]
				var b := t.get_width() * t.get_height() * 4
				total += b
				var parts := String(e[0]).trim_prefix("res://").split("/")
				var k := "/".join(parts.slice(0, mini(4, parts.size() - 1)))
				byDir[k] = byDir.get(k, 0) + b
				big.append([b, e[0]])
		big.sort_custom(func(a, b): return a[0] > b[0])
		print("HW cache textures before [%s]: %d, %.1f MB RGBA8 (cache entries %d)" % [label, seen.size(), total / 1048576.0, cache.size()])
		var keys := byDir.keys()
		keys.sort_custom(func(a, b): return byDir[a] > byDir[b])
		for k in keys.slice(0, 10):
			print("    %7.1f MB %s" % [byDir[k] / 1048576.0, k])
		for e in big.slice(0, 6):
			print("    %6.1f MB %s" % [e[0] / 1048576.0, e[1]])

	## [sum of visible textured area / screen area, items covering >= 80% of the screen, additive-blend items]
	func _overdraw() -> Array:
		var vr := get_viewport().get_visible_rect()
		var screen := vr.get_area()
		var area := 0.0
		var full := 0
		var additive := 0
		var stack: Array[Node] = [get_tree().root]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
				continue
			if n is CanvasLayer and not (n as CanvasLayer).visible:
				continue
			stack.append_array(n.get_children())
			var r := Rect2()
			var xf := Transform2D.IDENTITY
			if n is Sprite2D and (n as Sprite2D).texture:
				r = (n as Sprite2D).get_rect()
				xf = (n as Sprite2D).get_global_transform_with_canvas()
			elif n is TextureRect and (n as TextureRect).texture:
				r = Rect2(Vector2.ZERO, (n as Control).size)
				xf = (n as Control).get_global_transform_with_canvas()
			elif n is NinePatchRect or n is ColorRect or n is Panel or n is PanelContainer:
				r = Rect2(Vector2.ZERO, (n as Control).size)
				xf = (n as Control).get_global_transform_with_canvas()
			elif n.get_class() == "SpineSprite":
				var b = n.call("get_global_bounds") if n.has_method("get_global_bounds") else null
				if b is Rect2:
					r = b
				xf = (n as Node2D).get_canvas_transform()
			if r.size == Vector2.ZERO:
				continue
			var gr := xf * r
			var a := gr.intersection(vr).get_area() * (n as CanvasItem).modulate.a
			area += a
			if a >= screen * 0.8:
				full += 1
			var m := (n as CanvasItem).material
			if m is CanvasItemMaterial and (m as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD:
				additive += 1
		return [area / screen, full, additive]


func run() -> int:
	if DisplayServer.get_name() == "headless":
		print("test_hw_budget: needs a window")
		return 0
	print("HW adapter: %s / %s / %s, window %s" % [RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), get_window().size])
	print("HW CPU: %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()])
	var list := OS.get_environment("HW_SCENARIOS")
	OS.set_environment("PERF_SCENARIO", list if list != "" else DEFAULT)
	var perf: Node = (load("res://tests/scene/test_perf.gd") as GDScript).new()
	var sampler := _Sampler.new()
	sampler.process_priority = 1 << 29
	sampler.process_mode = Node.PROCESS_MODE_ALWAYS
	sampler.perf = perf
	add_child(sampler)
	add_child(perf)
	await perf.run()
	print("\nHW TABLE (avg / max per recorded frame)")
	var keys := ["draws", "prims", "objs", "texMB", "vidMB", "bufMB", "staticMB", "nodes", "orphans", "objects", "procMs",
		"physMs", "rcpuMs", "gpuMs", "overdraw", "fullLayers", "addItems"]
	for name in sampler.order:
		var s: Dictionary = sampler.stats[name]
		var parts := []
		for k in keys:
			if s.has(k):
				var a: Array = s[k]
				parts.append("%s %.1f/%.1f" % [k, a[0] / maxi(1, a[2]), a[1]])
		print("HW %-34s %s" % [name, " ".join(parts)])
	return 0
