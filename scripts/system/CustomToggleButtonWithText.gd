## CustomToggleButtonWithText — ported from src/game/ui/CustomToggleButtonWithText.js (layout Ccs.CustomToggleButtonWithText)
## On / off switch with texts: a tap on the bar plays the layout's "on" (frames 0-30) or "off" (60-90) timeline,
## the callback runs when it ends. The layout root is zero-size: the bar is centred on this node's origin.
## STATE is CustomToggleButton.STATE (CustomToggleButton.js, not ported: only this variant is used).
class_name CustomToggleButtonWithText
extends BaseNode

const STATE := {"ON": 1, "OFF": 2}
const TOGGLE_X_ON := 108.5
const TOGGLE_X_OFF := 23.5

var _state: int = -1
var _isShowAnim := false
var _onActiveCallback: Callable
var _offActiveCallback: Callable


func _init() -> void:
	super()
	_initCCS()
	_initState()


# ──────────────────────── Init ────────────────────────

func _initCCS() -> void:
	syncAllChild(Ccs.CustomToggleButtonWithText)


func _initState() -> void:
	setState(STATE.OFF)
	var bg: Control = ui("_imgBackground")
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(_onBackgroundInput)


## TOUCH_BEGAN: click sound; TOUCH_ENDED: switch
func _onBackgroundInput(event: InputEvent) -> void:
	var is_press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch
	if not is_press:
		return
	if event.pressed:
		Sound.playSoundEffect(SoundEffects.button_click)
		return
	onTouchBackground()


## the bar was tapped (TOUCH_ENDED)
func onTouchBackground() -> void:
	if _isShowAnim:
		return
	if _state == STATE.ON:
		onBtnSwitchOff()
		_state = STATE.OFF
	elif _state == STATE.OFF:
		onBtnSwitchOn()
		_state = STATE.ON


# ──────────────────────── State ────────────────────────

func getState() -> int:
	return _state


func setState(state: int) -> void:
	if _state == state:
		return
	_state = state
	var txtOn: Control = ui("_txtOn")
	var txtOff: Control = ui("_txtOff")
	var iconOn: Control = ui("_imgIconOn")
	var iconOff: Control = ui("_imgIconOff")
	var glow: Control = ui("_imgGlowTxtOn")
	match state:
		STATE.ON:
			txtOn.modulate.a = 1.0
			txtOff.modulate.a = 0.0
			UIUtils.setCocosX(ui("_imgNodeToggle"), TOGGLE_X_ON)
			iconOn.scale.x = -1
			iconOn.visible = true
			iconOff.visible = false
			glow.modulate.a = 1.0
		STATE.OFF:
			txtOn.modulate.a = 0.0
			txtOff.modulate.a = 1.0
			UIUtils.setCocosX(ui("_imgNodeToggle"), TOGGLE_X_OFF)
			iconOn.visible = false
			iconOff.visible = true
			iconOff.scale.x = 1
			glow.modulate.a = 0.0


func onBtnSwitchOff() -> void:
	if _state == STATE.OFF or _isShowAnim:
		return
	_isShowAnim = true
	_playCCSAnim("off", _offActiveCallback)


func onBtnSwitchOn() -> void:
	if _state == STATE.ON or _isShowAnim:
		return
	_isShowAnim = true
	_playCCSAnim("on", _onActiveCallback)


## _playCCSAnim(startFrame, endFrame, callback): the timeline's "on" / "off" animation, then the callback
func _playCCSAnim(anim: String, callback: Callable) -> void:
	var done := func():
		_isShowAnim = false
		if callback.is_valid():
			callback.call()
	if _action == null or not _action.has_animation(anim):
		done.call()
		return
	_action.stop()
	_action.play(anim)
	_action.animation_finished.connect(func(_n): done.call(), CONNECT_ONE_SHOT)


func setOnCallback(callback: Callable) -> void:
	_onActiveCallback = callback


func setOffCallback(callback: Callable) -> void:
	_offActiveCallback = callback


## the glow behind "on" follows the text size (width + 15)
func setTextOn(value: String) -> void:
	var txt: Label = ui("_txtOn")
	txt.text = value
	var sz := txt.get_combined_minimum_size()
	var glow: Control = ui("_imgGlowTxtOn")
	UIUtils.setCocosWidth(glow, sz.x + 15)
	UIUtils.setCocosHeight(glow, sz.y)


func setTextOff(value: String) -> void:
	(ui("_txtOff") as Label).text = value
