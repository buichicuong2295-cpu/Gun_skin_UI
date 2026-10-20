## EventItemAccumulate — ported from src/game/lobby/ui/EventItem.js (EventItemAccumulate): event 01 lobby icon
class_name EventItemAccumulate
extends EventItem


func _init() -> void:
	super()
	_id = EID.EVENT_01


func _enter_tree() -> void:
	AccumulatePayModule.getInstance().setEvt01Icon(self)


func _exit_tree() -> void:
	if AccumulatePayModule.getInstance().getEvt01Icon() == self:
		AccumulatePayModule.getInstance().setEvt01Icon(null)


func getBtnFileName() -> String:
	return AccumulatePayModule.getInstance().getIconFile()


func refreshIcon() -> void:
	_btn.texture_normal = ResMgr.getTexture(getBtnFileName())


func onBtnClicked(_sender = null) -> void:
	AccumulatePayModule.getInstance().checkAndShowEvt01Popup()


func adjust() -> void:
	_setBtnScale(0.675)
	var x := size.x * 0.5 + _btn.size.x * _btn.scale.x * 0.3
	var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.2
	_place(_reddot, x, y)


func getDefaultSize() -> Vector2:
	return Vector2(99, 100)
