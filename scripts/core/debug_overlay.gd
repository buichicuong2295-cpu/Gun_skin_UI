## DebugOverlay (autoload, debug builds only) — FPS / frame time / draw calls overlay for performance checks (plan GĐ0/1),
## toggled with F3 (or 3-finger tap on device). Frame time shows avg and worst of the last second.
extends CanvasLayer

var _label: Label
var _times: PackedFloat32Array = []
var _acc := 0.0
var _worst := 0.0
var _avg := 0.0


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		queue_free()
		return
	_label = Label.new()
	_label.position = Vector2(4, 4)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.4, 1, 0.4))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false


func _process(delta: float) -> void:
	_times.append(delta)
	_acc += delta
	if _acc >= 1.0:
		var sum := 0.0
		_worst = 0.0
		for t in _times:
			sum += t
			_worst = maxf(_worst, t)
		_avg = sum / _times.size()
		_times.clear()
		_acc = 0.0
	if visible:
		_label.text = "FPS %d  frame %.1f ms (max %.1f)\ndraw calls %d  objects %d\nnodes %d  mem %.0f MB" % [
			Engine.get_frames_per_second(), _avg * 1000.0, _worst * 1000.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0]


func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3) \
		or (event is InputEventScreenTouch and event.pressed and event.index == 2):
		visible = not visible
