## EndlessBossMessage — ported from src/game/endless-boss/view/tutorial/EndlessBossMessage.js
## "Tap to continue": fades in and out until the tutorial layer is tapped (ENDLESS_BOSS_TAP).
class_name EndlessBossMessage
extends EndlessBossDialogBehavior


static func create(stageID: int, stepID: int) -> EndlessBossMessage:
	var d := EndlessBossMessage.new()
	d.syncAllChild(Ccs.EndlessBossMessage)
	d._setIds(stageID, stepID)
	return d


func startShow() -> void:
	visible = true
	var txt: Label = ui("_txtMessage")
	txt.text = _message
	ActionUtils.fadeIdle(txt)
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_TAP, func(_d): _onTap())
	callbackShow()


func _onTap() -> void:
	if not visible:
		return
	visible = false
	finished()
