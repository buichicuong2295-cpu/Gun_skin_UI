## Event36TierMilestones — ported from src/game/event/event36/view/Event36TierMilestones.js
## (layout Ccs.Event36TierMilestones): the tier track. Normal tiers are chests in a vertical list (tier 0 at the top,
## lines between them), the final tier is its own chest under the list; the ship call out marks the current tier and
## slides to the next one when the dive goes deeper.
## The ccui.ScrollView becomes a ScrollList holding the original inner container (_scrollView_Content).
class_name Event36TierMilestones
extends BaseNode

const LINE_IMAGE := "event36_milestone_line.png"
const SCROLL_VIEW_HEIGHT_RATIO := 0.6
const NORMAL_CHEST_HEIGHT := 73.0
const LINE_WIDTH := 10.0
const LINE_HEIGHT := 93.0
const PADDING_TOP := 18.0
const PADDING_BOTTOM := 18.0
const SCROLL_BOTTOM_SPACING := 40.0
const FINAL_CHEST_MARGIN := 39.0
const FINAL_CHEST_HEIGHT := 125.0
const CALLOUT_OFFSET_Y := 0.0
const SCROLL_TO_NEXT_TIER_DURATION := 0.35
const CALLOUT_UPDATE_DURATION := 0.25
const SCROLL_AFTER_STATE_DELAY := 0.4

var _tierList: Array = []  # Event36TierData[]
var _normalChests: Array = []  # Event36Chest[]
var _lines: Array = []  # TextureRect[]
var _eventData: Event36Data = null
var _lastCurrentTier = null  # int or null
var _calloutStartY = null  # float or null
var _scrollCurrentTierDuration := 0.0
var _displayCurrentTier = null
var _pendingCurrentTier = null
var _calloutTween: Tween = null

var _scrollView: Control
var _content: Control
var _scrollList: ScrollList = null
var _imgCallout: Control
var _finalChest: Event36Chest


static func adoptFrom(placeholder: Control) -> Event36TierMilestones:
	var c := Event36TierMilestones.new()
	EventUiUtils.adopt(c, placeholder)
	c._bind()
	return c


static func create() -> Event36TierMilestones:
	var c := Event36TierMilestones.new()
	c.syncAllChild(Ccs.Event36TierMilestones)
	c.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(c._rootNode)
	c._bind()
	return c


func _bind() -> void:
	_scrollView = _nodes.get("_scrollView")
	_content = _nodes.get("_scrollView_Content")
	_imgCallout = _nodes.get("_imgCallout")
	var finalHolder: Control = _nodes.get("_finalChest")
	if finalHolder:
		_finalChest = Event36Chest.adoptFinal(finalHolder)
	_init_()


func _init_() -> void:
	if not _scrollView:
		return
	# ScrollView -> ScrollList with the inner container as its only item (bounce on, no scroll bar)
	if _scrollView is ScrollContainer:
		(_scrollView as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		(_scrollView as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scrollView.remove_child(_content)
	_content.owner = null
	_content.custom_minimum_size = Vector2.ZERO
	_content.size = Vector2(_scrollView.size.x, _scrollView.size.y)
	_scrollList = ScrollList.new()
	_scrollList.max_overscroll = 60
	_scrollList.separation = 0
	_scrollList.size = _scrollView.size
	_scrollList.custom_minimum_size = _scrollView.size  # a ScrollContainer child keeps its minimum size
	_scrollList.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scrollList.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# the list builds its content node in _ready: the inner container goes in once it is in the tree
	_scrollList.ready.connect(func():
		_scrollList.add_item(_content)
		_scrollList._relayout(), CONNECT_ONE_SHOT)
	_scrollView.add_child(_scrollList)
	_adjustFinalChestPosition()


func syncData(tierList: Array, eventData: Event36Data = null) -> void:
	var lastCurrentTier = _lastCurrentTier
	_tierList = Event36Chest.sortTierList(tierList)
	_eventData = eventData if eventData else _getEventData()
	var currentTier := _getCurrentTier()
	var shouldAnimateNextTier: bool = lastCurrentTier != null and currentTier > lastCurrentTier
	_scrollCurrentTierDuration = SCROLL_TO_NEXT_TIER_DURATION if shouldAnimateNextTier else 0.0
	_displayCurrentTier = lastCurrentTier if shouldAnimateNextTier else currentTier
	_pendingCurrentTier = currentTier if shouldAnimateNextTier else null
	_calloutStartY = _getCalloutStartY(lastCurrentTier, _scrollCurrentTierDuration)
	_syncFinalChest()
	_syncNormalChests()
	_lastCurrentTier = currentTier
	_calloutStartY = null
	_scrollCurrentTierDuration = 0
	if not shouldAnimateNextTier:
		_displayCurrentTier = null


func setData(tierList: Array) -> void:
	syncData(tierList)


func setScrollViewHeight(height: float) -> void:
	if not _scrollView:
		return
	height = maxf(0, Event36Constants.toNumber(height))
	height = minf(height, _getNormalChestsContentHeight())
	_stopScrollAnimation()
	_scrollView.size = Vector2(_scrollView.size.x, height)  # anchor (0.5, 1): the top stays
	_scrollList.custom_minimum_size = _scrollView.size
	_scrollList.size = _scrollView.size
	_layoutNormalChests()
	_adjustFinalChestPosition()


func adjustHeight(height: float) -> void:
	setScrollViewHeight(height)


func setHeight(height: float) -> void:
	setScrollViewHeight(height)


func _syncFinalChest() -> void:
	if not _finalChest:
		return
	var finalTier := _getFinalTierData()
	_finalChest.visible = finalTier != null
	if not finalTier:
		return
	_finalChest.setData(finalTier, _eventData)
	_finalChest.setStateByCurrentTier(_getDisplayCurrentTier())


func _syncNormalChests() -> void:
	if not _scrollView:
		return
	_clearNormalChestNodes()
	_normalChests = []
	_lines = []
	var normalTiers := _getNormalTierList()
	var currentTier := _getDisplayCurrentTier()
	for i in normalTiers.size():
		var chest := Event36Chest.createNormal()
		_content.add_child(chest)
		chest.setData(normalTiers[i], _eventData, normalTiers)
		chest.setStateByCurrentTier(currentTier)
		_normalChests.append(chest)
		if i < normalTiers.size() - 1:
			var line := _createLine()
			_content.add_child(line)
			EventUiUtils.setLocalZOrder(line, -1)
			_lines.append(line)
	if is_instance_valid(_imgCallout):
		EventUiUtils.setLocalZOrder(_imgCallout, 1)
	_syncScrollViewHeight()


func _syncScrollViewHeight() -> void:
	setScrollViewHeight(_getDefaultScrollViewHeight())


func _layoutNormalChests() -> void:
	if not _scrollView:
		return
	var innerWidth := _scrollView.size.x
	var contentHeight := _getNormalChestsContentHeight()
	var innerHeight := maxf(_scrollView.size.y, contentHeight)
	var centerX := _scrollView.size.x * 0.5
	var cursorY := PADDING_TOP + SCROLL_BOTTOM_SPACING
	_content.size = Vector2(innerWidth, innerHeight)
	if _scrollList.is_node_ready():
		_scrollList._relayout()
	for i in range(_normalChests.size() - 1, -1, -1):
		var chest: Event36Chest = _normalChests[i]
		EventUiUtils.setPos(chest, Vector2(centerX, cursorY + NORMAL_CHEST_HEIGHT * 0.5))
		cursorY += NORMAL_CHEST_HEIGHT
		var line = _lines[i - 1] if i - 1 >= 0 and i - 1 < _lines.size() else null
		if line:
			EventUiUtils.setPos(line, Vector2(centerX, cursorY + LINE_HEIGHT * 0.5))
			cursorY += LINE_HEIGHT
	if _pendingCurrentTier != null:
		_playCurrentTierAdvanceAnimation()
		return
	var scrollDuration := _scrollToCurrentNormalChest(_scrollCurrentTierDuration)
	_syncCalloutPosition(scrollDuration)


func _playCurrentTierAdvanceAnimation() -> void:
	if not is_instance_valid(_imgCallout):
		_applyPendingCurrentTier()
		return
	var startChest = _getClosestNormalChestByTier(_displayCurrentTier)
	var targetChest = _getCurrentNormalChest()
	_imgCallout.visible = targetChest != null
	if not startChest or not targetChest:
		_applyPendingCurrentTier()
		return
	var startY: float = _calloutStartY if _calloutStartY != null else _getCalloutYForChest(startChest)
	var targetY := _getCalloutYForChest(targetChest)
	_scrollToInnerY(EventUiUtils.getPos(startChest).y, 0)
	_stopCallout()
	EventUiUtils.setY(_imgCallout, startY)
	_calloutTween = _imgCallout.create_tween()
	_calloutTween.tween_property(_imgCallout, "position:y", _calloutGodotY(targetY), CALLOUT_UPDATE_DURATION)
	_calloutTween.tween_callback(_applyPendingCurrentTier)
	_calloutTween.tween_interval(SCROLL_AFTER_STATE_DELAY)
	_calloutTween.tween_callback(func():
		if is_instance_valid(targetChest):
			_scrollToInnerY(EventUiUtils.getPos(targetChest).y, SCROLL_TO_NEXT_TIER_DURATION))


func _syncCalloutPosition(duration: float = 0) -> void:
	if not is_instance_valid(_imgCallout):
		_applyPendingCurrentTier()
		return
	var chest = _getCurrentNormalChest()
	_imgCallout.visible = chest != null
	if not chest:
		_applyPendingCurrentTier()
		return
	var targetY := _getCalloutYForChest(chest)
	_stopCallout()
	if duration > 0 and _calloutStartY != null:
		EventUiUtils.setY(_imgCallout, _calloutStartY)
		_calloutTween = _imgCallout.create_tween()
		_calloutTween.tween_interval(duration)
		_calloutTween.tween_property(_imgCallout, "position:y", _calloutGodotY(targetY), CALLOUT_UPDATE_DURATION)
		_calloutTween.tween_callback(_applyPendingCurrentTier)
		return
	EventUiUtils.setY(_imgCallout, targetY)
	_applyPendingCurrentTier()


## Godot position.y of the call out whose Cocos anchor y is `y` (the target of cc.moveTo)
func _calloutGodotY(y: float) -> float:
	return _content.size.y - y - _imgCallout.pivot_offset.y


func _stopCallout() -> void:
	if _calloutTween:
		_calloutTween.kill()
		_calloutTween = null


func _getCalloutStartY(tier, duration: float):
	if not is_instance_valid(_imgCallout) or duration <= 0:
		return null
	if _imgCallout.visible:
		return EventUiUtils.getPos(_imgCallout).y
	var chest = _getNormalChestByTier(tier)
	return _getCalloutYForChest(chest) if chest else null


func _getCalloutYForChest(chest: Event36Chest) -> float:
	return EventUiUtils.getPos(chest).y + CALLOUT_OFFSET_Y


func _clearNormalChestNodes() -> void:
	for n in _normalChests + _lines:
		if is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()


func _applyPendingCurrentTier() -> void:
	if _pendingCurrentTier == null:
		return
	var currentTier: int = _pendingCurrentTier
	_pendingCurrentTier = null
	_displayCurrentTier = null
	_syncChestStates(currentTier)


func _syncChestStates(currentTier: int) -> void:
	if is_instance_valid(_finalChest):
		_finalChest.setStateByCurrentTier(currentTier)
	for chest in _normalChests:
		if is_instance_valid(chest):
			chest.setStateByCurrentTier(currentTier)


func _scrollToCurrentNormalChest(duration: float = 0) -> float:
	var chest = _getCurrentNormalChest()
	if not chest:
		_stopScrollAnimation()
		_scrollList.scroll_to_bottom()
		return 0
	return _scrollToInnerY(EventUiUtils.getPos(chest).y, duration)


## jumpToPercentVertical / scrollToPercentVertical: targetY (Cocos, inner container) in the middle of the view
func _scrollToInnerY(targetY: float, duration: float = 0) -> float:
	var contentHeight := _content.size.y
	var viewHeight := _scrollView.size.y
	var scrollRange := contentHeight - viewHeight
	if scrollRange <= 0:
		return 0
	var rawPercent := 1 - (targetY - viewHeight * 0.5) / scrollRange
	var percent := clampf(rawPercent, 0, 1)
	_stopScrollAnimation()
	if duration > 0:
		_scrollList.scroll_to(percent * scrollRange, duration)
		return duration
	_scrollList.scroll_to(percent * scrollRange, 0)
	return 0


func _stopScrollAnimation() -> void:
	if _scrollList and _scrollList.is_node_ready():
		_scrollList._stopAnim()
		_scrollList._stopInertia()


func _adjustFinalChestPosition() -> void:
	if not _scrollView or not _finalChest:
		return
	EventUiUtils.setY(_finalChest, EventUiUtils.getPos(_scrollView).y - _scrollView.size.y - FINAL_CHEST_MARGIN)


func _getDefaultScrollViewHeight() -> float:
	var win := GameUtils.getWinSize(self)
	return win.y * SCROLL_VIEW_HEIGHT_RATIO if win.y > 0 else _scrollView.size.y


func _getNormalChestsContentHeight() -> float:
	return PADDING_TOP + _normalChests.size() * NORMAL_CHEST_HEIGHT + _lines.size() * LINE_HEIGHT \
		+ PADDING_BOTTOM + SCROLL_BOTTOM_SPACING


func _getFinalTierData() -> Event36TierData:
	return _tierList[_tierList.size() - 1] if _tierList.size() > 0 else null


func _getNormalTierList() -> Array:
	if _tierList.size() <= 1:
		return []
	return _tierList.slice(0, _tierList.size() - 1)


func _getCurrentNormalChest():
	if _normalChests.size() < 1:
		return null
	return _getClosestNormalChestByTier(_getCurrentTier())


func _getNormalChestByTier(tier):
	if tier == null or _normalChests.size() < 1:
		return null
	for chest in _normalChests:
		if _getChestTierIndex(chest) == tier:
			return chest
	return null


func _getClosestNormalChestByTier(tier):
	if _normalChests.is_empty():
		return null
	var t := int(tier) if tier != null else 0
	var closestChest = _normalChests[0]
	var closestDistance := absi(_getChestTierIndex(closestChest) - t)
	for chest in _normalChests:
		var distance := absi(_getChestTierIndex(chest) - t)
		if distance < closestDistance:
			closestChest = chest
			closestDistance = distance
		if distance == 0:
			return chest
	return closestChest


static func _getChestTierIndex(chest) -> int:
	return chest.getTierData().getTierIndex() if chest and chest.getTierData() else 0


func _getCurrentTier() -> int:
	var data := _eventData if _eventData else _getEventData()
	var currentDive := data.getCurrentDive() if data else null
	return currentDive.getCurrentTier() if currentDive else 0


func _getDisplayCurrentTier() -> int:
	return int(_displayCurrentTier) if _displayCurrentTier != null else _getCurrentTier()


static func _getEventData() -> Event36Data:
	return Event36Manager.getInstance().getData()


func _createLine() -> TextureRect:
	var line := TextureRect.new()
	line.texture = ResMgr.getTexture(LINE_IMAGE)
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size = Vector2(LINE_WIDTH, LINE_HEIGHT)
	line.pivot_offset = line.size * 0.5
	return line
