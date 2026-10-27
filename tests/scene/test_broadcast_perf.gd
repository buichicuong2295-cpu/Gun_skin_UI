## The cost of a scrolling broadcast bar (BroadcastLayer): frames with no broadcast, then with a fish broadcast
## (HighLight name, Than Long widget) running. Wall / process / render ms a frame, draw calls, canvas objects.
## godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_broadcast_perf.gd
extends Node

const FRAMES := 240

var _fail := 0
var _first: _Stamp
var _last: _Stamp


## records the time it processes: the first / last node of the frame (process_priority)
class _Stamp extends Node:
	var t := 0

	func _process(_dt: float) -> void:
		t = Time.get_ticks_usec()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_first = _Stamp.new()
	_first.process_priority = -1000000
	_last = _Stamp.new()
	_last.process_priority = 1000000
	add_child(_first)
	add_child(_last)
	var layer := BroadcastLayer.new()
	add_child(layer)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for i in 30:  # BroadcastLayer._prewarm runs here
		await get_tree().process_frame
	var idle := await _measure("no broadcast")
	# the frames right after broadcast(): the bar appears (widget built the first time, the text laid out, new glyphs)
	var names := ["PlayerName123", "Nguyễn Văn Ánh", "Kẻ Săn Rồng ĐỎ", "Zxqwv Ůňíčódé", "PlayerName123"]
	var memberships := [0, 0, MemberShipConstants.MEMBER_ID.THAN_LONG, MemberShipConstants.MEMBER_ID.CON_BANG, 0]
	for k in names.size():
		var d := BroadcastData.new()
		d.initTypeFish(names[k], RoomConstants.FishType.DRAGON, 123456789 + k * 7777, 3, memberships[k])
		var t0 := Time.get_ticks_usec()
		layer.broadcast(d)
		var tCall := (Time.get_ticks_usec() - t0) / 1000.0
		var spikes := PackedFloat64Array()
		var last := Time.get_ticks_usec()
		for i in 6:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			spikes.append((now - last) / 1000.0)
			last = now
		print("appear %d (%s, member %d): broadcast() %.2f ms, next frames %s ms" % [k, names[k], memberships[k], tCall,
			", ".join(Array(spikes).map(func(x): return "%.2f" % x))])
		_check("broadcast %d showing" % k, layer.getActiveWidget() != null and layer.getActiveWidget().isShowing())
	var on := await _measure("broadcast running")
	print("  delta: wall %+.2f ms, process %+.2f ms, render cpu %+.2f ms, draws %+d" % [
		on[0] - idle[0], on[1] - idle[1], on[2] - idle[2], on[3] - idle[3]])
	layer.queue_free()
	return _fail


## [wall, process, render cpu, draws] averaged over FRAMES frames
func _measure(label: String) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var wall := 0.0
	var proc := 0.0
	var rcpu := 0.0
	var draws := 0
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		wall += (now - last) / 1000.0
		last = now
		proc += (_last.t - _first.t) / 1000.0
		rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var r := [wall / FRAMES, proc / FRAMES, rcpu / FRAMES, draws / FRAMES]
	print("%-28s wall %.2f ms  process %.2f ms  render cpu %.2f ms  draws %d  objects %d" % [label, r[0], r[1], r[2], r[3],
		Performance.get_monitor(Performance.OBJECT_COUNT)])
	return r
