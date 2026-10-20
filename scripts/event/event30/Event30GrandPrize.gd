## Event30GrandPrize — ported from src/game/event/event30/view/Event30GrandPrize.js (layout Ccs.Event30GrandPrize)
class_name Event30GrandPrize
extends EventGrandPrizeWidget

var _layoutProgress: Control


static func adoptFrom(placeholder: Control) -> Event30GrandPrize:
	var c := Event30GrandPrize.new()
	EventUiUtils.adopt(c, placeholder)
	c._bindChildren()
	c._layoutProgress = c.ui("_layoutProgress")
	c._tokenID = ItemConstants.ITEM_ID.EVENT_21_SUB_TOKEN  # EventGrandPrizeWidget._initData (Event30 keeps it)
	return c


func getPopup() -> Node:
	return Event30Manager.getInstance().getPopup()


func formatItem(item: ItemCell, size = null, index: int = 0) -> void:
	if index == 3:
		size = Vector2(110, 110)
	EventRewardUtils.formatItemCell(item, size)
	item.setAmountY(25)
	LabelStyle.setFontSize(item._txtAmount, 28)
	item._refitAmount()
	LabelStyle.setTextColor(item._txtAmount, Color("#FFFFFF"))
	LabelStyle.enableOutline(item._txtAmount, Color("#000000"), 2)


func formatBestItem(item: ItemCell, size = null, _index: int = 0) -> void:
	if not item:
		return
	item.setAlignVerticalCenter()
	item._imgItem.scale = Vector2.ONE
	var targetSize: Vector2 = size if size is Vector2 else Vector2(80, 80)
	var cs := item.getImgItemSize()
	var s: float = min(targetSize.x / cs.x, targetSize.y / cs.y)
	item._imgItem.scale = Vector2(s, s)
	item._imgBgr.scale = Vector2.ONE * (s * 0.7 / 0.35)
	LabelStyle.setFontSize(item._txtAmount, 26)
	item._refitAmount()
	LabelStyle.setTextColor(item._txtAmount, Color("#FFFFFF"))
	LabelStyle.enableOutline(item._txtAmount, Color("#000000"), 3)


func animEarnScore(score: float) -> void:
	var scene = Event30Manager.getInstance().getPopup()
	if not scene:
		return
	GameUtils.animEarnItem(ItemConstants.ITEM_ID.EVENT_30_SUB_TOKEN, score, scene,
		GameUtils.toNodeSpace(scene, GameUtils.getWorldPosition(_imgToken)), 0, 1000, 0, false)


func getMaxColumn() -> int:
	return 6


func formatDropItem(item: ItemCell) -> void:
	formatDropItemCell(item, Vector2(60, 60))


func _onShowInfo() -> void:
	var popup = Event30Manager.getInstance().getPopup()
	if popup:
		popup.showMilestonesPopup()


func setVisibleBtnMilestoneInfo(v: bool) -> void:
	_panelInfo.visible = v


func updateProgressSize(percent: float, s: float) -> void:
	UIUtils.setCocosWidth(_imgProgress, percent * s)


func getCurrentSize(node: Control) -> float:
	if node == _nodeGift3:
		return EventUiUtils.getPos(_layoutProgress).x - EventUiUtils.getPos(_imgProgress).x
	return EventUiUtils.getPos(node).x - EventUiUtils.getPos(_imgProgress).x


func setTextProgress(current: float, next: float) -> void:
	var textCurrent := "<font outline=#000000,2 size=26 color=#ff00>" + str(int(current)) + "</font>"
	var textNext := "<font outline=#000000,2 size=26 color=#FFFFFF>" + str(int(next)) + "</font>"
	var text := "<font outline=#000000,2 size=26 color=#FFFFFF>" + Localization.text("txt_progress") + "</font>"
	_setProgressString(text.replace("{number1}", textCurrent).replace("{number2}", textNext))


static func formatDropItemCell(item: ItemCell, size = null) -> void:
	if not item:
		return
	item.setAlignVerticalCenter()
	item._imgItem.scale = Vector2.ONE
	var targetSize: Vector2 = size if size is Vector2 else Vector2(50, 50)
	var cs := item.getImgItemSize()
	var s: float = min(targetSize.x / cs.x, targetSize.y / cs.y)
	item._imgItem.scale = Vector2(s, s)
	LabelStyle.enableOutline(item._txtAmount, Color("#5A0667"), 2)
	LabelStyle.enableShadow(item._txtAmount, Color("#5A0667"), Vector2(1, -1), 0)
