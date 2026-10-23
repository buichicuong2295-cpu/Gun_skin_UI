## EventGrandPrizeWidget — ported from src/game/event/view/EventGrandPrizeWidget.js + EventGrandPrizeBehavior.js
## Grand prize progress bar: the next 2 milestones + the final one as item cells on the bar, earnScore() fills the
## bar step by step, drops each unlocked milestone's gifts under the bar and then claims them.
## Subclasses (Event30GrandPrize...) adopt their layout's nested instance and override the format / getPopup hooks.
## Child names: _imgProgressBg, _imgProgress, _nodeGift1..3, _imgGift1..3, _txtProgress, _imgToken, _nodeClaimGift,
## _panelInfo.
class_name EventGrandPrizeWidget
extends BaseNode

var _tokenID: int = 0
var _onClickGiftCallback: Callable
var _grandPrizeData: EventGrandPrizeData = null
var _cacheGifts: Array = []  # ItemCell[]
var _dropGifts: Array = []  # ItemCell[]
var _claimGiftAfterAnim := true

var _imgProgressBg: Control
var _imgProgress: Control
var _imgToken: Control
var _txtProgress: Control  # HtmlText (or Label)
var _nodeGift1: Control
var _nodeGift2: Control
var _nodeGift3: Control
var _nodeClaimGift: Control
var _imgGift1: Control
var _imgGift2: Control
var _imgGift3: Control
var _panelInfo: Control


func _bindChildren() -> void:
	_imgProgressBg = ui("_imgProgressBg")
	_imgProgress = ui("_imgProgress")
	_imgToken = ui("_imgToken")
	_txtProgress = ui("_txtProgress")
	_nodeGift1 = ui("_nodeGift1")
	_nodeGift2 = ui("_nodeGift2")
	_nodeGift3 = ui("_nodeGift3")
	_nodeClaimGift = ui("_nodeClaimGift")
	_imgGift1 = _nodes.get("_imgGift1")
	_imgGift2 = _nodes.get("_imgGift2")
	_imgGift3 = _nodes.get("_imgGift3")
	_panelInfo = _nodes.get("_panelInfo")
	if _panelInfo:  # initPressableWidget(_panelInfo, _onShowInfo)
		_panelInfo.mouse_filter = Control.MOUSE_FILTER_STOP
		_panelInfo.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				Sound.playSoundEffect(SoundEffects.button_click)
				_onShowInfo())


func setOnClickGiftCallback(callback: Callable) -> void:
	_onClickGiftCallback = callback


# ──────────────────────── hooks ────────────────────────

func _onShowInfo() -> void:
	pass


func getPopup() -> Node:
	return null


func getGiftScale() -> float:
	return 1


func getGiftCenterPoint() -> Vector2:
	return Vector2(0, 30)


func getMaxColumn() -> int:
	return 6


func getItemDropMaxDx() -> float:
	return 60


func formatItem(item: ItemCell, size = null, _index: int = 0) -> void:
	EventRewardUtils.formatItemCell(item, size)


func formatBestItem(item: ItemCell, size = null, _index: int = 0) -> void:
	if not item:
		return
	item.setAlignVerticalCenter()
	item._imgItem.scale = Vector2.ONE
	var targetSize: Vector2 = size if size is Vector2 else Vector2(60, 60)
	var cs := item.getImgItemSize()
	var s: float = min(targetSize.x / cs.x, targetSize.y / cs.y)
	item._imgItem.scale = Vector2(s, s)
	item._imgBgr.scale = Vector2.ONE * (s * 0.7 / 0.35)
	LabelStyle.setTextColor(item._txtAmount, Color("#FCCE00"))
	LabelStyle.enableOutline(item._txtAmount, Color("#6e3723"), 3)
	item.setAmountY(item.getAmountY() - 10)
	_addAmountStroke(item)


## _txtAmountStroke: a copy of the amount under it with a 5 px outline (yellow; Event33: white); follows the amount's text / size
static func _addAmountStroke(item: ItemCell, color: Color = Color("#FFFF00")) -> void:
	var src := item._txtAmount
	var stroke := Label.new()
	stroke.name = "_txtAmountStroke"
	stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stroke.show_behind_parent = true
	stroke.horizontal_alignment = src.horizontal_alignment
	stroke.vertical_alignment = src.vertical_alignment
	src.add_child(stroke)
	var sync := func():
		stroke.text = src.text
		stroke.label_settings = src.label_settings.duplicate()
		stroke.label_settings.outline_color = color
		stroke.label_settings.outline_size = 5 * Utility.OUTLINE_FACTOR
		stroke.position = Vector2.ZERO
		stroke.size = src.size
	sync.call()
	src.resized.connect(sync)
	src.set_meta(&"_strokeSync", sync)


func formatDropItem(_item: ItemCell) -> void:
	pass


func updateProgressSize(percent: float, s: float) -> void:
	UIUtils.setCocosWidth(_imgProgress, percent * s)
	EventUiUtils.setX(_txtProgress, s * 0.5)


func getCurrentSize(node: Control) -> float:
	return EventUiUtils.getPos(node).x - EventUiUtils.getPos(_imgProgress).x


func setTextProgress(current: float, next: float) -> void:
	_setProgressString(MeowUtils.formatNumber(current, 7, true) + "/" + MeowUtils.formatNumber(next, 7, true))


func _setProgressString(t: String) -> void:
	if _txtProgress.has_method("setString"):
		_txtProgress.setString(t)
	else:
		(_txtProgress as Label).text = t


# ──────────────────────── EventGrandPrizeBehavior ────────────────────────

func setInfo(grandPrizeData: EventGrandPrizeData) -> void:
	_grandPrizeData = grandPrizeData
	updateProgress()


static func _at(arr: Array, i: int):
	return arr[i] if i >= 0 and i < arr.size() else null


func updateProgress() -> void:
	var milestones := _grandPrizeData.getShowingMilestones()
	var nextMilestone = _at(milestones, 0)
	var length := milestones.size()
	setGifts(_nodeGift1, _at(milestones, length - 3), _imgGift1, 1)
	setGifts(_nodeGift2, _at(milestones, length - 2), _imgGift2, 2)
	setGifts(_nodeGift3, _at(milestones, length - 1), _imgGift3, 3)
	var node := findNearestNode()
	var currentAccumulate := _grandPrizeData.getCurrentAccumulate()
	var nextAccumulate: float = nextMilestone.getAccumulate() if nextMilestone else currentAccumulate
	var width := getCurrentSize(node)
	var percent := currentAccumulate / nextAccumulate if nextAccumulate != 0 else 0.0
	setTextProgress(currentAccumulate, nextAccumulate)
	updateProgressSize(percent, width)


func setGifts(node: Control, milestone, img: Control, index: int) -> void:
	if not milestone:
		node.visible = false
		if img:
			img.visible = false
		return
	node.visible = true
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
	if img:
		img.visible = true
	var s := getGiftScale()
	var layouts := []
	var isBestItem := node == _nodeGift3
	for gift in milestone.getGifts():
		var item := ItemCell.create()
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
		node.add_child(item)
	EventUiUtils.layoutHorizontal(layouts, getGiftCenterPoint(), 50)


## sender = the item's _imgItem (meta id)
func _onItemTouched(sender: Control, _type: int) -> void:
	if _onClickGiftCallback.is_valid():
		_onClickGiftCallback.call(sender, int(sender.get_meta(&"id", 0)))


func setClaimGiftAfterAnim(b: bool) -> void:
	_claimGiftAfterAnim = b


func layoutDropGifts() -> void:
	var maxDx := getItemDropMaxDx()
	var dx := _imgProgressBg.size.x / maxi(_dropGifts.size(), 1)
	if dx > maxDx:
		dx = maxDx
	for i in _dropGifts.size():
		if _dropGifts[i]:
			EventUiUtils.setPos(_dropGifts[i], Vector2(dx * i, 0))


func getNextDropPosition() -> Vector2:
	var maxDx := getItemDropMaxDx()
	var dx := _imgProgressBg.size.x / maxi(_dropGifts.size(), 1)
	if dx > maxDx:
		dx = maxDx
	return Vector2(dx * _dropGifts.size(), 0)


func getDropItems() -> Array:
	return _dropGifts


func clearDropItems() -> void:
	_dropGifts = []
	for c in _nodeClaimGift.get_children():
		c.queue_free()


func findNearestNode() -> Control:
	for node in [_nodeGift1, _nodeGift2, _nodeGift3]:
		if node and node.visible:
			return node
	return _nodeGift3


func getDropItem() -> ItemCell:
	return _cacheGifts.pop_front() if _cacheGifts.size() > 0 else null


func getNodeClaimToken() -> Control:
	return _imgToken


## score earned this turn: drop the gifts of every milestone passed, then claim them (callback when done)
func earnScore(score: float, callback: Callable) -> void:
	var cloneData := EventGrandPrizeData.clone(_grandPrizeData)
	var gifts := cloneData.earnScore(score)
	animEarnGifts(score, gifts, callback)


func animEarnScore(score: float) -> void:
	GameUtils.animEarnItem(_tokenID, score, _imgToken, Vector2(_imgToken.size.x * 0.5, _imgToken.size.y * 0.5),
		0, 1000, 0, false)


func animEarnGifts(score: float, gifts: Array, callback: Callable) -> void:
	for gift in gifts:
		var item := ItemCell.create()
		item.setID(gift.getID())
		item.setAmount(gift.getAmount())
		item.scale = Vector2.ZERO
		formatItem(item, Vector2(90, 90))
		formatDropItem(item)
		_cacheGifts.append(item)
		_nodeClaimGift.add_child(item)
	EventUiUtils.layoutGrid(_cacheGifts, Vector2.ZERO, 100, 120, getMaxColumn())
	for c in _cacheGifts:
		if is_instance_valid(c):
			c.set_meta(&"pos", EventUiUtils.getPos(c))
	animEarnScore(score)
	animIncreaseProgress(score, gifts, callback)
	var popup = getPopup()
	if popup:
		popup.highLight([self])


## the progress reached a milestone and its gift flew out. Subclasses override it to add an animation (e.g. on a
## round reset); call next when done so the score animation goes on.
## isRoundReset: the last milestone was passed and the progress restarted a new round
func onMilestoneReached(_isRoundReset: bool, next: Callable) -> void:
	updateProgress()
	next.call()


func animIncreaseProgress(score: float, gifts: Array, onFinished: Callable) -> void:
	if score <= 0:
		if _nodeClaimGift.get_child_count() > 0:
			collectGifts(gifts, onFinished)
		return
	var nextMilestone := _grandPrizeData.getNextMilestone()
	if not nextMilestone:
		return
	var callback := Callable()
	var newScore := 0.0
	var currScore := _grandPrizeData.getCurrentAccumulate()
	var nextScore := nextMilestone.getAccumulate()
	var needScore := nextScore - currScore
	if needScore > score:
		newScore = _grandPrizeData.addScore(score)
		score = 0
	else:  # unlock new milestone
		newScore = _grandPrizeData.addScore(needScore)
		score -= needScore
		var restScore := score
		# addScore returns the score before the wrap: current < newScore = the last milestone passed, a new round
		var isRoundReset := _grandPrizeData.getCurrentAccumulate() < newScore
		callback = func():
			var item := getDropItem()
			if not is_instance_valid(item):
				return
			var pos: Vector2 = item.get_meta(&"pos", Vector2.ZERO) if _claimGiftAfterAnim else getNextDropPosition()
			var node := findNearestNode()
			item.position = GameUtils.toLocal(_nodeClaimGift, GameUtils.getWorldPosition(node))
			var target := UIUtils.cocosToLocal(_nodeClaimGift, pos)
			var from := item.position
			var t := item.create_tween()
			t.set_parallel(true)
			t.tween_property(item, "scale", Vector2.ONE, 0.2)
			t.tween_method(func(k: float):  # cc.jumpTo(0.2, pos, 80, 1)
				item.position = from.lerp(target, k) + Vector2(0, -80 * 4 * k * (1 - k)), 0.0, 1.0, 0.2)
			t.chain().tween_callback(func():
				onMilestoneReached(isRoundReset, func():
					if not is_instance_valid(item):
						return
					var t2 := item.create_tween()
					t2.tween_interval(0.1)
					t2.tween_callback(func():
						animIncreaseProgress(restScore, gifts, onFinished)
						_dropGifts.append(item))))
	var dt := 0.02
	var time := 30
	var plusScore := newScore - currScore
	var ds := 0.0
	if plusScore >= time:
		ds = floorf(plusScore / time)
	else:
		ds = 1
		time = int(plusScore)
	var node := findNearestNode()
	var width := getCurrentSize(node)
	var counter := [currScore]
	var rep := create_tween()
	for i in time:
		rep.tween_callback(func():
			setTextProgress(counter[0], nextScore)
			updateProgressSize(counter[0] / nextScore, width)
			counter[0] += ds)
		rep.tween_interval(dt)
	var done := create_tween()
	done.tween_interval(time * dt)
	done.tween_callback(func():
		var currentScore := _grandPrizeData.getCurrentAccumulate()
		setTextProgress(currentScore, nextScore)
		updateProgressSize(currentScore / nextScore, width)
		if _cacheGifts.size() <= 0:
			collectGifts(gifts, onFinished)
		elif callback.is_valid():
			callback.call()
		else:
			collectGifts(gifts, onFinished))


func collectGifts(gifts: Array, callback: Callable) -> void:
	if not _claimGiftAfterAnim:
		layoutDropGifts()
		return
	var popup = getPopup()
	for child in _nodeClaimGift.get_children():
		var t: Tween = child.create_tween()
		t.tween_interval(0.5)
		t.tween_property(child, "modulate:a", 0.0, 0.2)
		t.tween_callback(child.queue_free)
	var tw := create_tween()
	tw.tween_interval(1)
	tw.tween_callback(func():
		if popup and popup.has_method("claimGifts"):
			popup.claimGifts(gifts, callback)
		else:
			var rewards := EventRewardUtils.convertEventGiftDataToRewardItemData(gifts)
			RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards), callback)
		if popup:
			popup.unHighlight()
		if gifts.size() <= 0 and callback.is_valid():
			callback.call())
