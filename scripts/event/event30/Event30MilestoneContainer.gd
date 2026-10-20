## Event30MilestoneContainer — ported from src/game/event/event30/view/Event30Milestone.js
## (Event30MilestoneContainer): the exchange gifts of the current mode in 3 lists (token 6, token 5, normal tokens).
class_name Event30MilestoneContainer
extends BaseNode

const IID := ItemConstants.ITEM_ID

var _info: EventExchangeData.ModeData = null
var _milestones: Array = []  # Event30Milestone[]


static func adoptFrom(placeholder: Control) -> Event30MilestoneContainer:
	var c := Event30MilestoneContainer.new()
	EventUiUtils.adopt(c, placeholder)
	return c


func setInfo(info: EventExchangeData.ModeData) -> void:
	if not info:
		return
	_info = info
	var milestones := info.getExchangeGifts()
	_clearMilestones()
	_layoutMilestones(milestones.filter(func(m): return m.getTokenIds().has(IID.EVENT_30_PRIVATE_TOKEN_6)),
		ui("_nodeMilestone_1"), 1)
	_layoutMilestones(milestones.filter(func(m): return m.getTokenIds().has(IID.EVENT_30_PRIVATE_TOKEN_5)),
		ui("_nodeMilestone_2"), 1)
	_layoutMilestones(milestones.filter(func(m):
		var t: Array = m.getTokenIds()
		return not t.has(IID.EVENT_30_PRIVATE_TOKEN_5) and not t.has(IID.EVENT_30_PRIVATE_TOKEN_6)),
		ui("_nodeMilestone_3"), 2)


func _layoutMilestones(milestones: Array, node: Control, nCol: int) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
	for i in milestones.size():
		var row := i / nCol
		var col := i % nCol
		var milestone := Event30Milestone.create()
		milestone.setInfo(milestones[i])
		node.add_child(milestone)
		EventUiUtils.setPos(milestone, Vector2(col * Event30Milestone.WIDTH, -row * Event30Milestone.HEIGHT))
		_milestones.append(milestone)


## Event30MilestonePool.put: the milestones leave their list
func _clearMilestones() -> void:
	for m in _milestones:
		if is_instance_valid(m):
			m.queue_free()
	_milestones = []


func getMilestone(milestoneId: int) -> Event30Milestone:
	for m in _milestones:
		if is_instance_valid(m) and m.getID() == milestoneId:
			return m
	return null


## results: ica.proto.event30.ExchangeGiftResult[] {exchangedGiftId, multiplier}
func highLight(results: Array, delayTime: float) -> void:
	var t := create_tween()
	t.tween_interval(delayTime)
	t.tween_callback(func():
		for result in results:
			if result:
				var milestone := getMilestone(int(result.get("exchangedGiftId", 0)))
				if milestone:
					milestone.highLight(float(result.get("multiplier", 0))))
