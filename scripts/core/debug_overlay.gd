## DebugOverlay (autoload) — cc.director.setDisplayStats (src/base/FPS.js): the Cocos stats in the bottom-left corner,
## 3 lines as the native (JSB) director: "GL verts", "GL calls", "<fps> / <seconds per frame>", refreshed every 0.5 s
## (CC_DIRECTOR_STATS_INTERVAL). Shown as the JS build: project.json "showFPS" is true on every build but live
## (build-tool build.js), FPS.loadDisplayStatsSetting keeps the saved DISPLAY_STATS_SETTING over it, the cheat menu
## FPS button toggles and saves it. Dev builds also toggle with F3 / a 3-finger tap. Once a finger touched, a 4th line
## lists the touch indexes down and the most at once (multi-touch check on the phones).
## Godot counts primitives (triangles / lines / points), not vertices: the "GL verts" line is the
## RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME of every viewport (a Cocos quad = 4 verts = 2 primitives here).
## Seconds per frame as Director::calculateMPF: start of drawScene to after swapBuffers, so the whole frame (vsync
## included), low-pass filtered (MPF_FILTER 0.1). Under the test runner it starts hidden (screenshots), whatever is saved.
## The layer is in the root viewport, so the SafeArea letterbox (content_scale KEEP) keeps it inside the safe area.
extends CanvasLayer

const DISPLAY_STATS_KEY := "DISPLAY_STATS_SETTING"
const STATS_INTERVAL := 0.5
const MPF_FILTER := 0.1
const LOG_INTERVAL := 2.0
const CENSUS_OVER_MS := 18.0  # a [FrameLog] census line when the frames average more (at most every CENSUS_EVERY_MS)
const CENSUS_EVERY_MS := 10000

var _panel: PanelContainer
var _label: Label
var _frames := 0
var _accumDt := 0.0
var _secondsPerFrame := 0.0
var _logAccum := 0.0
var _logSum := 0.0
var _logN := 0
var _logMax := 0.0
var _logOver33 := 0
var _logOver50 := 0
var _logProcMax := 0.0
var _logRenderCpu := 0.0
var _logRenderGpu := 0.0
var _nodesStart := 0
var _logNodes := 0  # usec: every node's _process (scripts + spines), from the first to the last process_priority
var _censusAt := -CENSUS_EVERY_MS
var _nodesEnd := 0
var _preDrawAt := 0
var _postDrawAt := 0
var _logAfterNodes := 0  # usec: the last node processed -> frame_pre_draw (tweens, timers, physics, deferred calls)
var _logDraw := 0  # frame_pre_draw -> frame_post_draw (the render on the main thread)
var _logAfterDraw := 0  # frame_post_draw -> the next frame's first node (swap / vsync / GPU wait, input)
# thread CPU usec of the same parts (SpineSprite.thread_cpu_usec, patched spine only): CPU far below wall = waiting on
# the GL driver / GPU, not running
var _hasCpu := false
var _cpuAt := 0
var _cpuParts := PackedInt64Array([0, 0, 0, 0])  # nodes, after, draw, wait
var _packets: Dictionary[int, PackedInt64Array] = {}  # addPacket: packet id -> [usec, count]
var _parts: Dictionary[StringName, int] = {}  # addPart: usec per part since the last [FrameLog] line
var _touches: Dictionary[int, bool] = {}  # InputEventScreenTouch index -> down (multi-touch check on the phones)
var _touchMax := 0  # the most fingers down at once since the stats were shown


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_addTouchRouter()
	_hasCpu = ClassDB.class_has_method(&"SpineSprite", &"thread_cpu_usec")
	_addMark(-0x7fffffff, func():
		_cpuPart(3)
		_nodesStart = Time.get_ticks_usec()
		if _postDrawAt > 0:
			_logAfterDraw += _nodesStart - _postDrawAt)
	_addMark(0x7fffffff, func():
		_cpuPart(0)
		_nodesEnd = Time.get_ticks_usec()
		_logNodes += _nodesEnd - _nodesStart)
	RenderingServer.frame_pre_draw.connect(func():
		if not visible:
			return
		_cpuPart(1)
		_preDrawAt = Time.get_ticks_usec()
		_logAfterNodes += _preDrawAt - _nodesEnd)
	RenderingServer.frame_post_draw.connect(func():
		if not visible:
			return
		_cpuPart(2)
		_postDrawAt = Time.get_ticks_usec()
		_logDraw += _postDrawAt - _preDrawAt)
	_panel = PanelContainer.new()
	_panel.name = "Stats"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 34 / 255.0, 0.35)  # cc.profiler's rgb(0, 0, 34), see-through (0.7 hid the game)
	bg.set_content_margin_all(4)
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0, 1, 1))  # cc.profiler's rgb(0, 255, 255)
	_label.add_theme_constant_override("line_spacing", -2)
	_label.text = "GL verts: 0\nGL calls: 0\n0.0 / 0.000"
	_panel.add_child(_label)
	# bottom-left of the visible rect, growing up / right with the text
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var underRunner := OS.get_cmdline_args().has("res://tests/runner.tscn")
	setDisplayStats(false if underRunner else UserData.getBoolFromKey(DISPLAY_STATS_KEY, not GC.isLiveBuild()), false)


## cc.director.isDisplayStats
func isDisplayStats() -> bool:
	return visible


## FPS.setDisplayStats: show / hide, saved unless save is false (FPS.loadDisplayStatsSetting does not save)
func setDisplayStats(on: bool, save: bool = true) -> void:
	visible = on
	set_process(on)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	if ClassDB.class_has_method(&"SpineSprite", &"set_profile_enabled"):  # the patched spine times its steps only now
		ClassDB.class_call_static(&"SpineSprite", &"set_profile_enabled", on)
	_frames = 0
	_accumDt = 0.0
	if save:
		UserData.setBoolFromKey(DISPLAY_STATS_KEY, on)


func _process(delta: float) -> void:
	_secondsPerFrame = delta * MPF_FILTER + (1.0 - MPF_FILTER) * _secondsPerFrame  # Director::calculateMPF
	_frames += 1
	_accumDt += delta
	if _accumDt > STATS_INTERVAL:
		_label.text = "GL verts: %d\nGL calls: %d\n%.1f / %.3f" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			_frames / _accumDt, _secondsPerFrame]
		if _touchMax > 0:
			_label.text += "
touch: %s (max %d)" % [str(_touches.keys()), _touchMax]
		_frames = 0
		_accumDt = 0.0
	_logFrame(delta)


## While the stats show (dev builds, phones): every LOG_INTERVAL s one "[FrameLog]" line in the log (logcat) with the
## the thread CPU time since the previous mark goes to part i (0 nodes, 1 after, 2 draw, 3 wait)
func _cpuPart(i: int) -> void:
	if not _hasCpu or not visible:
		return
	var now: int = ClassDB.class_call_static(&"SpineSprite", &"thread_cpu_usec")
	if _cpuAt > 0:
		_cpuParts[i] += now - _cpuAt
	_cpuAt = now


## frame times (avg / max ms, frames over 33 / 50 ms), the worst script process time and the draw calls, to find the
## hitches on a device without a profiler
func _logFrame(delta: float) -> void:
	var ms := delta * 1000.0
	_logSum += ms
	_logN += 1
	_logMax = maxf(_logMax, ms)
	if ms > 33.4:
		_logOver33 += 1
	if ms > 50.0:
		_logOver50 += 1
	_logProcMax = maxf(_logProcMax, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	var vp := get_viewport().get_viewport_rid()
	_logRenderCpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	_logRenderGpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_logAccum += delta
	if _logAccum < LOG_INTERVAL:
		return
	var scene := get_tree().current_scene
	print("[FrameLog] %s avg %.1f max %.1f ms >33 %d >50 %d / %d | proc max %.1f ms | draws %d objs %d nodes %d" % [
		scene.name if scene else "-", _logSum / _logN, _logMax, _logOver33, _logOver50, _logN, _logProcMax,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	# where a frame goes: process (scripts, tweens, spines) / render on the CPU / GPU, and the addPart parts (avg ms)
	var line := "[FrameLog] nodes %.1f after %.1f draw %.1f wait %.1f render cpu %.1f gpu %.1f tweens %d |" % [
		_logNodes / 1000.0 / _logN, _logAfterNodes / 1000.0 / _logN, _logDraw / 1000.0 / _logN,
		_logAfterDraw / 1000.0 / _logN, _logRenderCpu / _logN, _logRenderGpu / _logN,
		get_tree().get_processed_tweens().size()]
	if _hasCpu:
		line += " cpu nodes %.1f after %.1f draw %.1f wait %.1f |" % [_cpuParts[0] / 1000.0 / _logN,
			_cpuParts[1] / 1000.0 / _logN, _cpuParts[2] / 1000.0 / _logN, _cpuParts[3] / 1000.0 / _logN]
		_cpuParts.fill(0)
	for k in _parts:
		line += " %s %.2f" % [k, _parts[k] / 1000.0 / _logN]
	if not _packets.is_empty():
		var ids := _packets.keys()
		ids.sort_custom(func(x, y): return _packets[x][0] > _packets[y][0])
		var total := 0
		for id in ids:
			total += _packets[id][0]
		line += " | net %.2f:" % (total / 1000.0 / _logN)
		for id in ids.slice(0, 6):
			line += " %s %.2f/%d" % [PacketId.getMessageName(id), _packets[id][0] / 1000.0 / _logN, _packets[id][1]]
		_packets.clear()
	print(line)
	_parts.clear()
	_logSpine()
	var now := Time.get_ticks_msec()
	if _logSum / _logN > CENSUS_OVER_MS and now - _censusAt > CENSUS_EVERY_MS:
		_censusAt = now
		_logCensus()
		_logBatches()
	_logNodes = 0
	_logAfterNodes = 0
	_logDraw = 0
	_logAfterDraw = 0
	_logRenderCpu = 0.0
	_logRenderGpu = 0.0
	_logSum = 0.0
	_logN = 0
	_logMax = 0.0
	_logOver33 = 0
	_logOver50 = 0
	_logProcMax = 0.0
	_logAccum = 0.0


## "[FrameLog] spine": the patched spine-godot (tools/spine, the Android 32-bit build) times its updates
## (SpineSprite.get_profile: usec per step since the last call); avg ms a frame per step
func _logSpine() -> void:
	if not ClassDB.class_has_method(&"SpineSprite", &"get_profile"):
		return
	var p: Dictionary = ClassDB.class_call_static(&"SpineSprite", &"get_profile")
	var line := "[FrameLog] spine hideEmpty %s mergeAdd %s updates %d slots %d draws %d |" % [
		p["hide_empty_meshes"], p.get("merge_additive", "-"), p["updates"] / _logN, p["slots"] / _logN, p["draws"] / _logN]
	for k in ["anim_update", "apply", "world", "sort", "meshes", "draw"]:
		line += " %s %.2f" % [k, p[k] / 1000.0 / _logN]
	print(line)


## "[FrameLog] census": the nodes that process each frame, by script (or class), the most first, and how many of them
## are visible: what runs on a slow frame on the phone
func _logCensus() -> void:
	var counts := {}
	var shown := {}
	var drawn := {}  # visible canvas items by class / script
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			var sk: Script = n.get_script()
			var dk: String = sk.resource_path.get_file().get_basename() if sk else n.get_class()
			drawn[dk] = drawn.get(dk, 0) + 1
		if not (n.is_processing() or n.is_processing_internal()) or not n.can_process():
			continue
		var sc: Script = n.get_script()
		var key: String = sc.resource_path.get_file().get_basename() if sc else n.get_class()
		counts[key] = counts.get(key, 0) + 1
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			shown[key] = shown.get(key, 0) + 1
	var keys := counts.keys()
	keys.sort_custom(func(x, y): return counts[x] > counts[y])
	var line := "[FrameLog] census"
	for k in keys.slice(0, 14):
		line += " %s %d/%d" % [k, shown.get(k, 0), counts[k]]
	print(line)
	var dkeys := drawn.keys()
	dkeys.sort_custom(func(x, y): return drawn[x] > drawn[y])
	var total := 0
	for k in dkeys:
		total += drawn[k]
	line = "[FrameLog] census visible %d:" % total
	for k in dkeys.slice(0, 14):
		line += " %s %d" % [k, drawn[k]]
	print(line)


## "[FrameLog] batches": the visible canvas items in draw order (canvas layer, z, tree order) and what each draws with
## (texture / font / mesh / material / clip). In the Compatibility renderer a change of it ends the batch: the keys
## that start the most runs are the textures splitting the draw calls. An estimate (custom _draw, shaders approximate)
func _logBatches() -> void:
	var items: Array = []  # [layer, z, seq, key]
	_collectDraw(get_tree().root, 0, 0, "", items)
	items.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else (a[1] < b[1] if a[1] != b[1] else a[2] < b[2]))
	var runs := {}
	var total := 0
	var prev := ""
	for it in items:
		var k: String = it[3]
		if k == "":
			continue
		if k != prev or k.begins_with("mesh:"):
			runs[k] = runs.get(k, 0) + 1
			total += 1
		prev = k
	var keys := runs.keys()
	keys.sort_custom(func(x, y): return runs[x] > runs[y])
	var line := "[FrameLog] batches est %d items %d:" % [total, items.size()]
	for k in keys.slice(0, 24):
		line += " %s %d," % [k, runs[k]]
	print(line)


func _collectDraw(n: Node, layer: int, z: int, clip: String, items: Array) -> void:
	if n is Viewport and n != get_tree().root:
		return
	if n is CanvasLayer:
		if not (n as CanvasLayer).visible:
			return
		layer = (n as CanvasLayer).layer
		z = 0
		clip = ""
	elif n is CanvasItem:
		var ci := n as CanvasItem
		if not ci.visible:
			return
		z = (z if ci.z_as_relative else 0) + ci.z_index
		var k := _drawKey(ci)
		if k != "":
			if ci.material:
				k += "|mat%d" % ci.material.get_instance_id()
			if clip != "":
				k += "|" + clip
		items.append([layer, z, items.size(), k])
		if ci is Control and ((ci as Control).clip_contents or ci.clip_children != CanvasItem.CLIP_CHILDREN_DISABLED):
			clip = "clip:" + String(ci.name)
	else:
		z = 0
	for ch in n.get_children():
		_collectDraw(ch, layer, z, clip, items)


static func _texKey(t: Texture2D) -> String:
	if t == null:
		return ""
	if t is AtlasTexture:
		t = (t as AtlasTexture).atlas
		if t == null:
			return ""
	if t.resource_path != "":
		return t.resource_path.get_file().get_basename()
	return "%s#%d" % [t.get_class(), t.get_rid().get_id() % 10000]


static func _drawKey(ci: CanvasItem) -> String:
	if ci.get_class() == "SpineMesh2D":
		var sp := ci.get_parent()
		var res = sp.get(&"skeleton_data_res") if sp else null
		return "mesh:" + (res.resource_path.get_file().get_basename() if res and res.skeleton_file_res else "?")
	if ci is Sprite2D:
		return _texKey((ci as Sprite2D).texture)
	if ci is TextureRect:
		return _texKey((ci as TextureRect).texture)
	if ci is NinePatchRect:
		return _texKey((ci as NinePatchRect).texture)
	if ci is TextureButton:
		return _texKey((ci as TextureButton).texture_normal)
	if ci is Label or ci is RichTextLabel:
		var t: String = ci.text if ci is Label else (ci as RichTextLabel).get_parsed_text()
		if t.strip_edges() == "":
			return ""
		var f := (ci as Control).get_theme_font(&"font" if ci is Label else &"normal_font")
		return "font:" + (f.resource_path.get_file().get_basename() if f and f.resource_path != "" else "default")
	if ci is Panel or ci is PanelContainer:
		var sb := (ci as Control).get_theme_stylebox(&"panel")
		if sb is StyleBoxTexture:
			return _texKey((sb as StyleBoxTexture).texture)
		return "flat" if sb is StyleBoxFlat else ""
	if ci is CPUParticles2D or ci is MultiMeshInstance2D:
		return "mesh:" + ci.get_class()
	if ci is Line2D or ci is Polygon2D:
		return "poly:" + ci.get_class()
	return ""


## a node that calls `f` every frame at `priority` (the process order of every node in the tree)
func _addMark(priority: int, f: Callable) -> void:
	var n := _Mark.new()
	n.f = f
	n.process_priority = priority
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(n)


class _Mark extends Node:
	var f: Callable

	func _process(_dt: float) -> void:
		if get_parent().visible:
			f.call()


## adds the usec since `from` (Time.get_ticks_usec) to one part of the second [FrameLog] line; returns now, the start
## of the next part. Does nothing while the stats are hidden
func addPart(key: StringName, from: int) -> int:
	var now := Time.get_ticks_usec()
	if visible:
		_parts[key] = _parts.get(key, 0) + now - from
	return now


## adds `n` to a per-frame count shown with the parts (avg a frame): e.g. the live particles
func addCount(key: StringName, n: int) -> void:
	if visible:
		_parts[key] = _parts.get(key, 0) + n * 1000

## the time of one network packet's handlers (Net._process), by packet id, for the [FrameLog] (ms a frame / count)
func addPacket(id: int, from: int) -> void:
	if not visible:
		return
	var e: PackedInt64Array = _packets.get(id, PackedInt64Array([0, 0]))
	e[0] += Time.get_ticks_usec() - from
	e[1] += 1
	_packets[id] = e


## TouchRouter (the 2nd finger presses the UI) as the root's first child: _input runs from the last node to the first,
## so the scene and this overlay see a touch before the router takes it. Added from here rather than listed in
## [autoload]: a CDN update (script files only) brings it to builds already installed.
func _addTouchRouter() -> void:
	var root := get_tree().root
	if root.has_node(^"TouchRouter"):
		return
	var router: Node = preload("res://scripts/core/touch_router.gd").new()
	router.name = "TouchRouter"
	root.add_child.call_deferred(router)
	root.move_child.call_deferred(router, 0)


## the stats lines (tests)
func getStatsText() -> String:
	return _label.text


func _input(event: InputEvent) -> void:
	if GC.isLiveBuild():  # live: the cheat menu only (as the JS)
		return
	if event is InputEventScreenTouch and visible:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = true
		else:
			_touches.erase(st.index)
		_touchMax = maxi(_touchMax, _touches.size())
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3) \
		or (GameUtils.isRealTouch(event) and event.pressed and event.index == 2):
		setDisplayStats(not visible)
