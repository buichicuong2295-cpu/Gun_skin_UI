## EventMilestoneWidget — ported from src/game/event/view/milestonePopup/EventMilestoneWidgetBehavior.js
## + EventMilestoneFinalWidgetBehavior.js: one milestone row of the milestone popup (gift icon + amount, token
## accumulate, claimed mark). Zero-size node, origin = the Cocos position of the widget.
## Build with create(layout) for a list row, or adoptFinal(placeholder) for the nested final widget.
## Subclasses override _onItemTouched / setIsUnlocked (Event30MilestoneWidget).
class_name EventMilestoneWidget
extends BaseNode

var _info: EventMilestoneData = null
var _itemId: int = 0
var _itemW := 0.0
var _isFinal := false
# final widget (EventMilestoneFinalWidgetBehavior)
var _minCurrentTokenY := 0.0
var _minProgressHeight := 0.0
var progressHeight := 0.0
var _measuredInTree := false


func _bindWidget() -> void:
	var img: Control = _nodes.get("_imgItem")
	if img:
		_itemW = img.size.x
	setTxtClaimedVisible(false)
	var m: Control = _nodes.get("_imgMilestone")
	if m:
		GameUtils.initPressableWidget(m, _onItemTouched)


func _bindFinal() -> void:
	_isFinal = true
	_bindWidget()
	var cur: Control = ui("_imgCurrentToken")
	var prog: Control = ui("_imgProgress")
	_measureFinal()
	cur.visible = false
	prog.visible = false
	var wall: Control = _nodes.get("_panelWall")
	if wall:
		GameUtils.initPressableWidget(wall, _onItemTouched)


func setTxtClaimedVisible(v: bool) -> void:
	var t: Control = _nodes.get("_txtClaimed")
	if t:
		t.visible = v


func _onItemTouched() -> void:
	pass


func setInfo(info: EventMilestoneData) -> void:
	_info = info
	if not _info:
		return
	var gifts := info.getGifts()
	if gifts.size() > 0:
		setGift(gifts[0])
	setTokenAccumulate(info.getAccumulate())


func setIsUnlocked(isUnlocked: bool) -> void:
	setTxtClaimedVisible(isUnlocked)
	GameUtils.setGrayScaleEnabled(ui("_imgTokenBg"), not isUnlocked)


func setGift(gift) -> void:
	if not gift:
		return
	var itemId: int = gift.getID()
	_itemId = itemId
	var img: Control = ui("_imgItem")
	if _isFinal:
		match itemId:
			ItemConstants.ITEM_ID.GOLD:
				img.scale = Vector2.ONE
				Utility.reloadImageTexture(img, "SupperGold.png")
			ItemConstants.ITEM_ID.GEM:
				img.scale = Vector2.ONE
				Utility.reloadImageTexture(img, "ui_icon_diamond_4.png")
			ItemConstants.ITEM_ID.MEDAL:
				img.scale = Vector2(0.55, 0.55)
				Utility.reloadImageTexture(img, "piece_shell_3.png")
			_:
				Utility.reloadImageTexture(img, ItemUtils.getItemImage(itemId))
				EventUiUtils.fitMin(img, 100, 100)  # fitSize
	else:
		Utility.reloadImageTexture(img, ItemUtils.getItemImage(itemId))
		EventUiUtils.fitMin(img, _itemW, _itemW)  # fitSize
	setItemAmount(itemId, gift.getAmount())
	if not img.has_meta(&"_pressable"):
		img.set_meta(&"_pressable", true)
		GameUtils.initPressableWidget(img, _onItemTouched)  # initPressableWidgetWithoutScale


func getItemId() -> int:
	return _itemId


func setItemAmount(itemId: int, itemAmount: float) -> void:
	var text := GameUtils.formatTextAmountItem(itemId, itemAmount, 13)
	(ui("_txtItemAmount") as Label).text = text
	var t2: Label = _nodes.get("_txtItemAmount2")
	if t2:
		t2.text = text


func setIndex(_index: int) -> void:
	pass


func setTokenAccumulate(tokenAccumulate: float) -> void:
	(ui("_txtToken") as Label).text = MeowUtils.formatNumber(tokenAccumulate, 9, true)


func getInfo() -> EventMilestoneData:
	return _info


func getMilestoneId() -> int:
	return _info.getID() if _info else -1


## Cocos y of the token badge bottom (parent space)
func getMilestoneY() -> float:
	return EventUiUtils.getPos(self).y - (ui("_imgTokenBg") as Control).size.y * 0.5


## the current token's lowest y and the progress heights; read again once in the tree (out of it the anchored
## nodes are not laid out yet: the token badge went above the title)
func _measureFinal() -> void:
	var cur: Control = ui("_imgCurrentToken")
	var prog: Control = ui("_imgProgress")
	_minCurrentTokenY = EventUiUtils.getPos(cur).y
	_minProgressHeight = prog.size.y
	progressHeight = (ui("_imgProgressMax") as Control).size.y - prog.size.y


## final widget: progress inside the widget once the last normal milestone is passed
func showProgress(currentAccumulate: float, percent: float) -> void:
	if not _measuredInTree and is_inside_tree():
		_measuredInTree = true
		_measureFinal()
	var cur: Control = ui("_imgCurrentToken")
	var prog: Control = ui("_imgProgress")
	cur.visible = true
	prog.visible = true
	(ui("_txtCurrentToken") as Label).text = MeowUtils.formatNumber(currentAccumulate, 7, true)
	percent = clampf(percent, 0, 1)
	EventUiUtils.setY(cur, _minCurrentTokenY + progressHeight * percent)
	UIUtils.setCocosHeight(prog, _minProgressHeight + progressHeight * percent)
