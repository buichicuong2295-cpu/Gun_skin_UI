## Event16Item — src/game/lobby/ui/EventItem.js (Event16Item): the festival fruits event icon of the lobby; the red
## dot follows my fruits (an exchange I can afford), the tap opens the event layer.
class_name Event16Item
extends EventItem


func _init() -> void:
	super()
	_id = EID.EVENT_16


func _ready() -> void:
	super()
	for e in [Event16NetworkHandler.EVENT16_CHANGE_FRUIT, Event16NetworkHandler.EVENT16_FRUIT_DROP, Event16Manager.EVENT16_OPEN_LAYER]:
		EventBus.addListenerToNode(self, e, func(_d = null): _updateReddot())


func getBtnFileName() -> String:
	return "event16_icon.png"


func onBtnClicked(_sender = null) -> void:
	Event16Manager.getInstance().showEventLayer()


func adjust() -> void:
	_setBtnScale(0.8)
	var x := size.x * 0.5 + _btn.size.x * _btn.scale.x * 0.35
	var y := size.y * 0.55 + _btn.size.y * _btn.scale.y * 0.32
	_place(_reddot, x, y)


func getDefaultSize() -> Vector2:
	return Vector2(99, 99)


func _updateReddot() -> void:
	setRedDotVisible(Event16Data.getInstance().hasReddot())
	EventManager.getInstance().refreshEvent(EID.EVENT_ALL)
