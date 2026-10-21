## EndlessBossDialogRewards — ported from src/game/endless-boss/view/tutorial/EndlessBossDialogRewards.js
## The rewards of a tutorial stage popping in one after the other (0.15 s apart).
class_name EndlessBossDialogRewards
extends EndlessBossDialogBehavior

var _rewards: Array = []


static func create(stageID: int, stepID: int) -> EndlessBossDialogRewards:
	var d := EndlessBossDialogRewards.new()
	d.syncAllChild(Ccs.EndlessBossDialogRewards)
	d._setIds(stageID, stepID)
	return d


func setRewards(rewards: Array) -> void:
	_rewards = []
	var node: Control = ui("_nodeRewards")
	for r in rewards:
		var item := ItemCell.createWithData(r, Color("#FFFA64"), {"color": Color("#69380F"), "size": 3})
		item.setItemSize(Vector2(120, 140))
		LabelStyle.setFontSize(item._txtAmount, 40)
		item._refitAmount()
		if ItemsManager.getInstance().checkItemCategory(item.getID(), ItemConstants.CATEGORY.GUILD_MEDAL):
			item._txtAmount.visible = false
		_rewards.append(item)
		node.add_child(item)
	EventUiUtils.layoutHorizontal(_rewards, Vector2.ZERO, 90)
	node.visible = false


func startShow() -> void:
	visible = true
	(ui("_nodeRewards") as Control).visible = true
	var dtime := 0.0
	for i in _rewards.size():
		var cb := Callable()
		if i == _rewards.size() - 1:
			cb = finished
		EndlessBossUi.popIn(_rewards[i], 0.35, cb, dtime)
		dtime += 0.15
	if _rewards.is_empty():
		finished()
