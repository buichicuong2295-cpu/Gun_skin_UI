## Event36FailPopup — ported from src/game/event/event36/view/Event36FailPopup.js (layout Ccs.Event36FailPopup)
## "The ship hit a bomb" result of a dive without reward; OK closes, the callback runs once it is hidden.
class_name Event36FailPopup
extends PopupBehavior

var _callback: Callable


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event36FailPopup)
	_initPopup()
	var btnOk: BaseButton = _nodes.get("_btnOk")
	if btnOk:
		btnOk.pressed.connect(hide_popup)


func _onHideDone() -> void:
	super()
	if _callback.is_valid():
		_callback.call()


func setCallback(callback: Callable) -> void:
	_callback = callback


## Event36FailPopup.show(callback): one popup on the running scene (z 10), null if already shown
static func showPopup(callback: Callable = Callable()) -> Event36FailPopup:
	var parent := PopupManager.getParentForPopup()
	var popupName := "Event36FailPopup"
	if not is_instance_valid(parent) or parent.has_node(popupName):
		return null
	var popup := Event36FailPopup.new()
	popup.name = popupName
	popup.setCallback(callback)
	popup.z_index = 10
	parent.add_child(popup)
	popup.show_popup()
	return popup
