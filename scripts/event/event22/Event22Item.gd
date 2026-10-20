## Event22Item — ported from src/game/lobby/ui/EventItem.js (Event22Item): event 22 lobby icon
## (ranking phase: "room_result_title" instead of the countdown)
class_name Event22Item
extends EventItem


func _init() -> void:
	super()
	_id = EID.EVENT_22


func getBtnFileName() -> String:
	return "e22_token.png"


func onBtnClicked(_sender = null) -> void:
	Event22NetworkHandler.getInstance().sendEvent22EnterRequest()


func adjust() -> void:
	_setBtnScale(0.8)
	_place(_btn, size.x * 0.6, size.y * 0.5)
	var x := size.x * 0.55 + _btn.size.x * _btn.scale.x * 0.35
	var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.34
	_place(_reddot, x, y)


func getDefaultSize() -> Vector2:
	return Vector2(99, 99)


func _onEarnToken() -> void:
	setRedDotVisible(Event22Data.getInstance().hasReddot())


func setTime(remainTime: float) -> void:
	_remainTime = remainTime
	if Event22Data.getInstance().isRanking():  # case show ranking
		_timeText.visible = true
		_timeText.text = Localization.text("room_result_title")
		return
	if haveTime():
		_timeText.visible = true
		updateRemainTime(0)
		_ticking = true
