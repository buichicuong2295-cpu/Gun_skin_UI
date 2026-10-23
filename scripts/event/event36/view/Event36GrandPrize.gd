## Event36GrandPrize — ported from src/game/event/event36/view/Event36GrandPrizeWidget.js (Event36GrandPrize,
## layout Ccs.Event36GrandPrize): the token-spent milestone bar. The next two milestones sit on the bar (gold frame
## for the monetization ones); spent tokens fly from their source to the token box, then fill the bar; passing the
## last milestone plays the round reset (pulse, drain, the gifts pop out again). Gifts drop on the popup's
## claim gift layer (dimmed, top of the popup).
class_name Event36GrandPrize
extends EventGrandPrizeWidget

const DISPLAY_MILESTONE_COUNT := 2
const COLLECT_TOKEN_DURATION := 0.45
const COLLECT_TOKEN_INTERVAL := 0.035
const COLLECT_TOKEN_ARC_HEIGHT := 120.0
const MIN_COLLECT_TOKEN_COUNT := 10
const MAX_COLLECT_TOKEN_COUNT := 30
const ROUND_RESET_PULSE_DURATION := 0.6
const ROUND_RESET_PULSE_COUNT := 2
const ROUND_RESET_DRAIN_DURATION := 0.5
const ROUND_RESET_DRAIN_STEPS := 20
const ROUND_RESET_GIFT_HIDE_DURATION := 0.2
const ROUND_RESET_GIFT_SHOW_DURATION := 0.35
const ROUND_RESET_GIFT_SHOW_STAGGER := 0.1
const TXT_ROUND_RESET := "txt_event36_milestone_round_reset"
const GIFT_FRAME_NORMAL := "event36_frame_gift.png"
const GIFT_FRAME_MONETIZATION := "icon_grandprize_container.png"

var _imgContainer: Control
var _imgTokenBox: Control
var _panelInfo1: Control
var _tokenPulse: Tween = null


static func adoptFrom(placeholder: Control) -> Event36GrandPrize:
	var c := Event36GrandPrize.new()
	EventUiUtils.adopt(c, placeholder)
	c._bind()
	return c


static func create() -> Event36GrandPrize:
	var c := Event36GrandPrize.new()
	c.syncAllChild(Ccs.Event36GrandPrize)
	c.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(c._rootNode)
	c._bind()
	return c


func _bind() -> void:
	_bindChildren()
	_tokenID = ItemConstants.ITEM_ID.EVENT_21_SUB_TOKEN  # EventGrandPrizeBehavior._initData
	_imgContainer = _nodes.get("_imgContainer")
	_imgTokenBox = _nodes.get("_imgTokenBox")
	_panelInfo1 = _nodes.get("_panelInfo1")
	_adjust()


func _adjust() -> void:
	for n in [_panelInfo1, _imgContainer]:
		if n:
			GameUtils.initPressableWidget(n, _onShowInfo)


func refresh() -> void:
	var data := Event36Manager.getInstance().getData()
	if not data.getGrandPrize():
		return
	_refreshMilestoneResourceRewards(data)
	setInfo(data.getGrandPrize())


func updateProgress() -> void:
	if not _grandPrizeData:
		return
	_refreshMilestoneResourceRewards()
	var nextMilestone := _grandPrizeData.getNextMilestone()
	var milestones := _getNextDisplayMilestones(nextMilestone)
	var currentAccumulate := _grandPrizeData.getCurrentAccumulate()
	var nextAccumulate := nextMilestone.getAccumulate() if nextMilestone else currentAccumulate
	var percent := currentAccumulate / nextAccumulate if nextAccumulate > 0 else 0.0
	setGifts(_nodeGift1, _at(milestones, 0), _imgGift1, 1)
	setGifts(_nodeGift2, _at(milestones, 1), _imgGift2, 2)
	setGifts(_nodeGift3, null, _imgGift3, 3)
	var node := findNearestNode()
	var width := getCurrentSize(node)
	setTextProgress(currentAccumulate, nextAccumulate)
	updateProgressSize(percent, width)


## the progress reached a milestone; past the last one (round reset) the reset animation runs first
func onMilestoneReached(isRoundReset: bool, next: Callable) -> void:
	if not isRoundReset:
		super(isRoundReset, next)
		return
	_playRoundResetAnim(next)


## 1. complete: bar flash + swell, text and last gift bounce twice; 2. drain: bar back to 0, text counts down;
## 3. change: old gifts shrink -> updateProgress() -> the new round's gifts pop out one pair after another
func _playRoundResetAnim(next: Callable) -> void:
	NotificationLayer.getInstance().notifyBot(Localization.text(TXT_ROUND_RESET))
	var giftNodes := _getRoundResetGiftNodes()
	var giftScales := giftNodes.map(func(n): return n.scale)
	var t := create_tween()
	t.tween_callback(_playRoundCompletePulse)
	t.tween_interval(ROUND_RESET_PULSE_DURATION)
	t.tween_callback(_playRoundResetDrain)
	t.tween_interval(ROUND_RESET_DRAIN_DURATION)
	t.tween_callback(func():
		for n in giftNodes:
			if is_instance_valid(n):
				n.create_tween().tween_property(n, "scale", Vector2.ZERO, ROUND_RESET_GIFT_HIDE_DURATION) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN))
	t.tween_interval(ROUND_RESET_GIFT_HIDE_DURATION)
	t.tween_callback(func():
		updateProgress()
		for i in giftNodes.size():
			var n: Control = giftNodes[i]
			if not is_instance_valid(n):
				continue
			n.scale = Vector2.ZERO
			var st := n.create_tween()
			st.tween_interval(floori(i / 2.0) * ROUND_RESET_GIFT_SHOW_STAGGER)
			st.tween_property(n, "scale", giftScales[i], ROUND_RESET_GIFT_SHOW_DURATION) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	t.tween_interval(ROUND_RESET_GIFT_SHOW_DURATION + ROUND_RESET_GIFT_SHOW_STAGGER)
	t.tween_callback(func():
		if next.is_valid():
			next.call())


func _playRoundCompletePulse() -> void:
	var count := ROUND_RESET_PULSE_COUNT
	var half := ROUND_RESET_PULSE_DURATION / count / 2.0
	var pulse := func(node: Control, sx: float, sy: float):
		if not is_instance_valid(node):
			return
		var base := node.scale
		var pt := node.create_tween().set_loops(count)
		pt.tween_property(node, "scale", Vector2(base.x * sx, base.y * sy), half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		pt.tween_property(node, "scale", base, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	pulse.call(_imgProgress, 1.0, 1.5)
	pulse.call(_txtProgress, 1.35, 1.35)
	pulse.call(_imgGift2, 1.2, 1.2)
	pulse.call(_nodeGift2, 1.2, 1.2)
	var ft := _imgProgress.create_tween().set_loops(count)
	ft.tween_property(_imgProgress, "modulate:a", 60 / 255.0, half)
	ft.tween_property(_imgProgress, "modulate:a", 1.0, half)


func _playRoundResetDrain() -> void:
	var fullWidth := _imgProgress.size.x
	var finalMilestone := _getFinalMilestone(_grandPrizeData.getMilestones())
	var maxValue := finalMilestone.getAccumulate() if finalMilestone else 0.0
	var steps := ROUND_RESET_DRAIN_STEPS
	var step := [0]
	var t := create_tween()
	for i in steps:
		t.tween_callback(func():
			step[0] += 1
			var remain := pow(1 - float(step[0]) / steps, 2)  # ease-out: fast then slower
			UIUtils.setCocosWidth(_imgProgress, fullWidth * remain)
			setTextProgress(roundf(maxValue * remain), maxValue))
		t.tween_interval(ROUND_RESET_DRAIN_DURATION / steps)


## pairs by milestone: [frame1, item1, frame2, item2]
func _getRoundResetGiftNodes() -> Array:
	var nodes := []
	for n in [_imgGift1, _nodeGift1, _imgGift2, _nodeGift2]:
		if is_instance_valid(n):
			nodes.append(n)
	return nodes


func _refreshMilestoneResourceRewards(data: Event36Data = null) -> void:
	if data == null:
		data = Event36Manager.getInstance().getData()
	if _grandPrizeData and data.getGrandPrize() != _grandPrizeData:
		return
	data.refreshMilestoneResourceRewards()


## the next two milestones not reached; [null, final] when the final one is the only one left
func _getNextDisplayMilestones(nextMilestone: EventMilestoneData) -> Array:
	var milestones: Array = _grandPrizeData.getMilestones() if _grandPrizeData else []
	var currentAccumulate := _grandPrizeData.getCurrentAccumulate() if _grandPrizeData else 0.0
	var result := []
	for milestone in milestones:
		if not milestone or milestone.getAccumulate() <= currentAccumulate:
			continue
		result.append(milestone)
		if result.size() >= DISPLAY_MILESTONE_COUNT:
			break
	if result.size() == 1 and nextMilestone and nextMilestone == _getFinalMilestone(milestones):
		return [null, nextMilestone]
	return result


static func _getFinalMilestone(milestones: Array) -> EventMilestoneData:
	return milestones[milestones.size() - 1] if milestones.size() > 0 else null


func setGifts(node: Control, milestone, img: Control, index: int) -> void:
	if not milestone:
		node.visible = false
		if img:
			img.visible = false
		return
	node.visible = true
	_syncGiftFrameTexture(img, milestone)
	_syncGiftItemCells(node, milestone.getGifts(), node == _nodeGift3, index)


func _syncGiftFrameTexture(img: Control, milestone) -> void:
	if not img:
		return
	img.visible = true
	var monetization: bool = milestone is Event36MilestoneData and milestone.isMonetization()
	UIUtils.loadTexture(img, GIFT_FRAME_MONETIZATION if monetization else GIFT_FRAME_NORMAL)


func _syncGiftItemCells(node: Control, gifts: Array, isBestItem: bool, index: int) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
	var layouts := []
	var s := getGiftScale()
	for gift in gifts:
		if not gift:
			continue
		var item := ItemCell.create()
		node.add_child(item)
		item.setMaxChar(17 if isBestItem else 4)
		item.setID(gift.getID())
		item.setAmount(gift.getAmount())
		item.scale = Vector2(s, s)
		item.setItemTouchCallback(true, _onItemTouched)
		if isBestItem:
			formatBestItem(item, null, index)
		else:
			formatItem(item, null, index)
		layouts.append(item)
	EventUiUtils.layoutHorizontal(layouts, getGiftCenterPoint(), 50)


func getPopup() -> Node:
	return Event36Manager.getInstance().getPopup()


func formatItem(item: ItemCell, size = null, _index: int = 0) -> void:
	EventRewardUtils.formatItemCell(item, size if size is Vector2 else Vector2(60, 60))
	item.setAmountY(15)
	LabelStyle.setFontSize(item._txtAmount, 22)
	item._refitAmount()
	LabelStyle.setTextColor(item._txtAmount, Color("#FFFF00"))
	LabelStyle.enableOutline(item._txtAmount, Color("#562F1F"), 2)


func formatBestItem(item: ItemCell, size = null, _index: int = 0) -> void:
	if not item:
		return
	item.setAlignVerticalCenter()
	item._imgItem.scale = Vector2.ONE
	var targetSize: Vector2 = size if size is Vector2 else Vector2(85, 85)
	var cs := item.getImgItemSize()
	var s: float = min(targetSize.x / cs.x, targetSize.y / cs.y)
	item._imgItem.scale = Vector2(s, s)
	item._imgBgr.scale = Vector2.ONE * (s * 0.7 / 0.35)
	LabelStyle.setFontSize(item._txtAmount, 24)
	item._refitAmount()
	LabelStyle.setTextColor(item._txtAmount, Color("#FFFFFF"))
	LabelStyle.enableOutline(item._txtAmount, Color("#000000"), 3)


func animEarnGifts(score: float, gifts: Array, callback: Callable) -> void:
	_attachClaimGiftNodeToPopup()
	super(score, gifts, callback)


## _nodeClaimGift goes to the popup's claim gift layer (top, dimmed) at its centre: the gifts drop in the middle of
## the screen instead of over the bar
func _attachClaimGiftNodeToPopup() -> void:
	var popup = getPopup()
	var layer = popup.getClaimGiftLayer() if popup and popup.has_method("getClaimGiftLayer") else null
	if not is_instance_valid(layer) or not is_instance_valid(_nodeClaimGift):
		return
	if _nodeClaimGift.get_parent() != layer:
		_nodeClaimGift.get_parent().remove_child(_nodeClaimGift)
		_nodeClaimGift.owner = null
		layer.add_child(_nodeClaimGift)
		_nodeClaimGift.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_nodeClaimGift.scale = Vector2.ONE
	_nodeClaimGift.position = (layer as Control).size * 0.5 - _nodeClaimGift.pivot_offset


## a short pulse of the token box
func animEarnScore(score: float) -> void:
	if score <= 0:
		return
	var node := getFrameTokenNode()
	if not is_instance_valid(node):
		return
	if _tokenPulse:
		_tokenPulse.kill()
		node.scale = node.get_meta(&"_pulseBase", node.scale)
	var base: Vector2 = node.scale
	node.set_meta(&"_pulseBase", base)
	_tokenPulse = node.create_tween()
	_tokenPulse.tween_property(node, "scale", base * 1.12, 0.12)
	_tokenPulse.tween_property(node, "scale", base, 0.12)


## spent tokens fly (bezier arc) from fromNode to the token box; callback when the last one lands
func collectSpentToken(fromNode: CanvasItem, amount: float, callback: Callable = Callable()) -> void:
	var toNode := getFrameTokenNode()
	var parent: Node = Event36Manager.getInstance().getPopup()
	if parent == null:
		parent = get_tree().current_scene if is_inside_tree() else null
	if not is_instance_valid(fromNode) or not is_instance_valid(toNode) or not is_instance_valid(parent) \
			or not (parent as CanvasItem).is_inside_tree():
		if callback.is_valid():
			callback.call()
		return
	var inv := (parent as CanvasItem).get_global_transform().affine_inverse()
	var fromPos := inv * _globalAnchor(fromNode)
	var toPos := inv * _globalAnchor(toNode)
	var tokenCount := getCollectTokenCount(amount)
	for i in tokenCount:
		_playCollectToken(parent, fromPos, toPos, i, callback if i == tokenCount - 1 else Callable())


static func _globalAnchor(node: CanvasItem) -> Vector2:
	var local := (node as Control).pivot_offset if node is Control else Vector2.ZERO
	return node.get_global_transform() * local


func getCollectTokenCount(amount: float) -> int:
	return int(maxf(MIN_COLLECT_TOKEN_COUNT, minf(MAX_COLLECT_TOKEN_COUNT, Event36Constants.toNumber(amount))))


func _playCollectToken(parent: Node, fromPos: Vector2, toPos: Vector2, index: int, callback: Callable) -> void:
	var token := TextureRect.new()
	token.texture = ResMgr.getTexture("event36_token.png")
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if token.texture:
		token.size = token.texture.get_size()
	token.pivot_offset = token.size * 0.5
	token.z_index = 100
	var delay := index * COLLECT_TOKEN_INTERVAL
	var offset := (index % 5 - 2) * 4.0
	# Godot y down: the arc goes up = the smaller y
	var control := Vector2((fromPos.x + toPos.x) * 0.5 + offset, minf(fromPos.y, toPos.y) - COLLECT_TOKEN_ARC_HEIGHT - absf(offset))
	parent.add_child(token)
	token.position = fromPos - token.pivot_offset
	var t := token.create_tween()
	t.tween_interval(delay)
	t.tween_method(func(k: float):  # cc.bezierTo(d, [control, control, toPos])
		var u := 1 - k
		var p := fromPos * u * u * u + control * 3 * u * u * k + control * 3 * u * k * k + toPos * k * k * k
		token.position = p - token.pivot_offset, 0.0, 1.0, COLLECT_TOKEN_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func():
		if callback.is_valid():
			callback.call())
	t.tween_callback(token.queue_free)


func getFrameTokenNode() -> Control:
	var f: Control = _nodes.get("_imgFrameToken")
	if f:
		return f
	return _imgTokenBox if _imgTokenBox else _imgToken


func getMaxColumn() -> int:
	return 6


func formatDropItem(item: ItemCell) -> void:
	formatDropItemCell(item, Vector2(50, 50))


func _onItemTouched(sender: Control, type: int) -> void:
	if type == 0:  # TOUCH_BEGAN
		return
	if _showItemHint(sender):
		return
	if _onClickGiftCallback.is_valid():
		_onClickGiftCallback.call(sender, int(sender.get_meta(&"id", 0)))


func _showItemHint(item: Control) -> bool:
	var popup = Event36Manager.getInstance().getPopup()
	if not popup:
		return false
	if popup.has_method("showItemHintAtNode"):
		popup.showItemHintAtNode(int(item.get_meta(&"id", 0)), -1, item, 20)
		return true
	return false


func _onShowInfo() -> void:
	var popup = Event36Manager.getInstance().getPopup()
	if popup and popup.has_method("showMilestonesPopup"):
		popup.showMilestonesPopup()


func setVisibleBtnMilestoneInfo(v: bool) -> void:
	if _panelInfo:
		_panelInfo.visible = v


func updateProgressSize(percent: float, s: float) -> void:
	UIUtils.setCocosWidth(_imgProgress, clampf(percent, 0, 1) * s)
	if _txtProgress:
		EventUiUtils.setX(_txtProgress, s * 0.5)


func getGiftCenterPoint() -> Vector2:
	return Vector2(0, 8)


func setTextProgress(current: float, next: float) -> void:
	var c := MeowUtils.formatNumber(current, 7, true)
	var n := MeowUtils.formatNumber(next, 7, true)
	var textCurrent := "<font outline=#000000,2 size=20 color=#FFFF00>" + c + "</font>"
	var textNext := "<font outline=#000000,2 size=20 color=#FFFFFF>" + n + "</font>"
	_setProgressString(textCurrent + "<font outline=#000000,2 size=20 color=#FFFFFF>/</font>" + textNext)


static func formatDropItemCell(item: ItemCell, size = null) -> void:
	if not item:
		return
	item.setAlignVerticalCenter()
	item._imgItem.scale = Vector2.ONE
	var targetSize: Vector2 = size if size is Vector2 else Vector2(50, 50)
	var cs := item.getImgItemSize()
	var s: float = min(targetSize.x / cs.x, targetSize.y / cs.y)
	item._imgItem.scale = Vector2(s, s)
	LabelStyle.enableOutline(item._txtAmount, Color("#562F1F"), 2)
	LabelStyle.enableShadow(item._txtAmount, Color("#562F1F"), Vector2(1, -1), 0)
