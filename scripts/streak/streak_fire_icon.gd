## StreakFireIcon — ported from src/game/streak/ui/StreakFireIcon.js (layout StreakFireIcon.tscn): the streak fire
## with the streak day count; tap -> setPressedCallback. The node's origin is the icon centre.
## TODO: CUSTOM_EVENT.STREAK_UPDATE_DAY (the number follows my streak day) once StreakManager exists
class_name StreakFireIcon
extends BaseNode

const LAYOUT := "res://scenes/ccs/game/streak/StreakFireIcon.tscn"

var _pressedCallback := Callable()
var _txt: Label


static func create() -> StreakFireIcon:
	return StreakFireIcon.new()


func _init() -> void:
	super()
	name = "StreakFireIcon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(LAYOUT)
	_txt = ui("_txtStreakNumber")
	(ui("_imgFire") as TextureRect).texture = ResMgr.getFrame("streak/icon_streak_lobby.png")  # set in code by the ccs class
	var root: Control = ui("_root")
	root.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	root.gui_input.connect(func(e):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			onPressed())


func setPressedCallback(cb: Callable) -> void:
	_pressedCallback = cb


func onPressed() -> void:
	if _pressedCallback.is_valid():
		_pressedCallback.call(self)


func setNumber(n: int) -> void:
	_txt.text = MeowUtils.formatNumber(n, 13, true)


func getNumber() -> String:
	return _txt.text
