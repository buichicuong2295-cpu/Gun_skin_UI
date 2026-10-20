## Event30Icon — ported from src/game/event/event30/view/Event30Icon.js
class_name Event30Icon
extends EventItem


func _init() -> void:
	super()
	_id = EID.EVENT_30


func getBtnFileName() -> String:
	return "event30_icon.png"


func onBtnClicked(_sender = null) -> void:
	Event30Manager.getInstance().getNetwork().sendEnterRequest()


func adjust() -> void:
	var x := size.x * 0.55 + _btn.size.x * _btn.scale.x * 0.35
	var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.34
	_place(_btn, size.x * 0.5, size.y * 0.6)
	_place(_reddot, x, y)
	_setTimeTextPos(size.x * 0.5, _timeTextY() - 10)


func getDefaultSize() -> Vector2:
	return Vector2(99, 80)


func _onEarnToken() -> void:
	setRedDotVisible(Event30Manager.getInstance().getData().hasReddot())


func _enter_tree() -> void:
	Event30Manager.getInstance().setIcon(self)


func _exit_tree() -> void:
	if Event30Manager.getInstance().getIcon() == self:
		Event30Manager.getInstance().setIcon(null)
