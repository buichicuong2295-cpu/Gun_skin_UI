## SoundSlider — ported from src/game/system/ui/SoundSlider.js + src/ui/SliderBehavior.js (layout Ccs.SoundSlider)
## A 0-100 volume slider: press on the bar or the thumb (fish) sets the percent from the touch x, dragging keeps
## setting it; the change callback gets the new percent. The layout root is zero-size: the bar is centred on this
## node's origin.
class_name SoundSlider
extends BaseNode

var _currentPercent: float = -1  # 0 - 100
var _onChangePercentCallback: Callable
var _dragging := false


func _init() -> void:
	super()
	_initCCS()
	_initTouchEvent()


func _initCCS() -> void:
	syncAllChild(Ccs.SoundSlider)
	var progress: Control = ui("_imgProgress")
	# the progress width is set in pixels (setPercent), not as a fraction of the bar
	progress.anchor_right = progress.anchor_left
	progress.offset_right = progress.offset_left


## SliderBehavior._initTouchEvent: the bar and the thumb take the touches (began + moved)
func _initTouchEvent() -> void:
	for n in ["_layoutBackground", "_layoutThumb"]:
		var c: Control = ui(n)
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.gui_input.connect(_onInput.bind(c))
	for n in ["_imgBackground", "_imgThumb", "_imgFish"]:
		(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func _onInput(event: InputEvent, from: Control) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
		_dragging = event.pressed
		if event.pressed:
			checkTouchBackground(_toBackgroundX(from, event.position))
	elif _dragging and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		checkTouchBackgroundMoved(_toBackgroundX(from, event.position))


## the touch point (local to `from`) in _layoutBackground space
func _toBackgroundX(from: Control, p: Vector2) -> float:
	var bg: Control = ui("_layoutBackground")
	var world := from.get_global_transform_with_canvas() * p
	return (bg.get_global_transform_with_canvas().affine_inverse() * world).x


func checkTouchBackground(x: float) -> void:
	var bg: Control = ui("_layoutBackground")
	setPercent(x / bg.size.x * 100)


func checkTouchBackgroundMoved(x: float) -> void:
	var bg: Control = ui("_layoutBackground")
	setPercent(x / bg.size.x * 100)


## setPercent(0-100): moves the thumb and stretches the progress bar, then the change callback
func setPercent(percent: float) -> void:
	percent = clampf(percent, 0, 100)
	if percent == _currentPercent:
		return
	_currentPercent = percent
	var length := (ui("_layoutSlider") as Control).size.x * percent / 100.0
	UIUtils.setCocosX(ui("_layoutThumb"), length)
	var progress: Control = ui("_imgProgress")
	progress.offset_right = progress.offset_left + length
	if _onChangePercentCallback.is_valid():
		_onChangePercentCallback.call(percent)


func getPercent() -> float:
	return _currentPercent


func setOnChangeCallback(callback: Callable) -> void:
	_onChangePercentCallback = callback
