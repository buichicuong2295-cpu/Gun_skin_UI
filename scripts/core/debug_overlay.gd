## DebugOverlay (autoload) — cc.director.setDisplayStats (src/base/FPS.js): the Cocos stats in the bottom-left corner,
## 3 lines as the native (JSB) director: "GL verts", "GL calls", "<fps> / <seconds per frame>", refreshed every 0.5 s
## (CC_DIRECTOR_STATS_INTERVAL). Shown as the JS build: project.json "showFPS" is true on every build but live
## (build-tool build.js), FPS.loadDisplayStatsSetting keeps the saved DISPLAY_STATS_SETTING over it, the cheat menu
## FPS button toggles and saves it. Dev builds also toggle with F3 / a 3-finger tap.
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


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.name = "Stats"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 34 / 255.0, 0.7)  # cc.profiler's rgb(0, 0, 34), see-through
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
		_frames = 0
		_accumDt = 0.0
	_logFrame(delta)


## While the stats show (dev builds, phones): every LOG_INTERVAL s one "[FrameLog]" line in the log (logcat) with the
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
	_logAccum += delta
	if _logAccum < LOG_INTERVAL:
		return
	var scene := get_tree().current_scene
	print("[FrameLog] %s avg %.1f max %.1f ms >33 %d >50 %d / %d | proc max %.1f ms | draws %d objs %d nodes %d" % [
		scene.name if scene else "-", _logSum / _logN, _logMax, _logOver33, _logOver50, _logN, _logProcMax,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	_logSum = 0.0
	_logN = 0
	_logMax = 0.0
	_logOver33 = 0
	_logOver50 = 0
	_logProcMax = 0.0
	_logAccum = 0.0


## the stats lines (tests)
func getStatsText() -> String:
	return _label.text


func _input(event: InputEvent) -> void:
	if GC.isLiveBuild():  # live: the cheat menu only (as the JS)
		return
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3) \
		or (GameUtils.isRealTouch(event) and event.pressed and event.index == 2):
		setDisplayStats(not visible)
