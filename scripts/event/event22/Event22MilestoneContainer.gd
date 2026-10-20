## Event22MilestoneContainer — ported from src/game/event/event22/view/Event22Milestone.js
## (Event22MilestoneContainer, layout Res.ccs_event_event22_MilestoneContainer): normal exchange gifts in one
## 2-column list, special ones (sorted by token amount) in a second list right under the first one's content.
## Each ccui.ScrollView becomes a ScrollList holding one inner container (cc2gd rule 9).
class_name Event22MilestoneContainer
extends BaseNode

var _info: EventExchangeData.ModeData = null
var _milestones: Array = []  # Event22Milestone[]
var _imgContainer: Control
var _scrollViewNormal: Control
var _scrollViewSpecial: Control
var _lists := {}  # scroll view -> ScrollList
var _normalTop := 0.0  # Cocos y (anchor = top) of the normal list as laid out


static func create() -> Event22MilestoneContainer:
	var c := Event22MilestoneContainer.new()
	c.syncAllChild(Res.ccs_event_event22_MilestoneContainer)
	c.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(c._rootNode)
	c._imgContainer = c.ui("_imgContainer")
	c._scrollViewNormal = c.ui("_scrollViewNormal")
	c._scrollViewSpecial = c.ui("_scrollViewSpecial")
	c._normalTop = EventUiUtils.getPos(c._scrollViewNormal).y
	for sv in [c._scrollViewNormal, c._scrollViewSpecial]:
		(sv as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		(sv as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sv.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


func _listOf(sv: Control) -> ScrollList:
	if not _lists.has(sv):
		var l := ScrollList.new()
		l.max_overscroll = 60
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(l)
		_lists[sv] = l
	return _lists[sv]


func setInfo(info: EventExchangeData.ModeData) -> void:
	if not info:
		return
	_info = info
	var data := Event22Data.getInstance()
	var normalMilestones := data.getNormalExchangeGifts(info)
	var specialMilestones := data.getSpecialExchangeGifts(info)
	_clearMilestones()
	var h := setMilestones(normalMilestones, Event22Milestone.HEIGHT, _scrollViewNormal)
	specialMilestones.sort_custom(func(a, b): return a.getTokenAmount() < b.getTokenAmount())
	setMilestones(specialMilestones, Event22Milestone.HEIGHT_SPECIAL, _scrollViewSpecial)
	# _scrollViewSpecial.y = _scrollViewNormal.y - innerHeight(normal) (anchor = top)
	EventUiUtils.setY(_scrollViewSpecial, _normalTop - h)


## lays the milestones out in a new inner container of the scroll view; returns the inner height
func setMilestones(milestones: Array, milestoneHeight: float, scrollView: Control) -> float:
	var n := milestones.size()
	var width := scrollView.size.x
	var numCol := 2
	var numRow := ceili(float(n) / numCol)
	var height: float = max(milestoneHeight * numRow, scrollView.size.y)
	var list := _listOf(scrollView)
	list.clear_items()
	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.custom_minimum_size = Vector2(width, height)
	inner.size = inner.custom_minimum_size
	var w := width * 0.5
	var bx := w * 0.5
	var by := height - milestoneHeight * 0.5
	for i in n:
		var milestone := Event22Milestone.create()
		milestone.setInfo(milestones[i])
		inner.add_child(milestone)
		var row := i / numCol
		var col := i % numCol
		milestone.position = Vector2(bx + col * w, height - (by - milestoneHeight * row))
		_milestones.append(milestone)
	if list.is_inside_tree():
		list.add_item(inner)
	else:
		list.add_item.call_deferred(inner)
	return height


func _clearMilestones() -> void:
	for m in _milestones:
		if is_instance_valid(m):
			m.queue_free()
	_milestones = []


func getMilestone(milestoneId: int) -> Event22Milestone:
	for m in _milestones:
		if is_instance_valid(m) and m.getID() == milestoneId:
			return m
	return null


## results: Event22NetworkHandler.ExchangeResult[]
func highLight(results: Array, delayTime: float) -> void:
	var t := create_tween()
	t.tween_interval(0.5 + delayTime)
	t.tween_callback(func():
		for result in results:
			if result:
				var milestone := getMilestone(result.exchangeGiftId)
				if milestone:
					milestone.highLight(result.xValue))
