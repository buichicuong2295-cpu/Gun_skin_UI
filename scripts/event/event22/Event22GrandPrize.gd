## Event22GrandPrize — ported from src/game/event/event22/view/Event22GrandPrize.js (layout
## Res.ccs_event_event22_GrandPrize): vertical grand prize bar — _imgProgress is replaced by a bottom-to-top
## cc.ProgressTimer of "event22_milestone_3.png" (TextureProgressBar here).
class_name Event22GrandPrize
extends EventGrandPrizeWidget

var _progressH := 0.0  # the progress sprite height (JS this._imgProgress.height)


static func create() -> Event22GrandPrize:
	var g := Event22GrandPrize.new()
	g.syncAllChild(Res.ccs_event_event22_GrandPrize)
	g.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(g._rootNode)
	g._bindChildren()
	g._initProgress()
	return g


func _initProgress() -> void:
	var tex := ResMgr.getTexture("event22_milestone_3.png")
	if _imgProgress:
		_imgProgress.queue_free()
	var bar := TextureProgressBar.new()
	bar.name = "_imgProgress"
	bar.texture_progress = tex
	bar.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP  # setMidpoint(0.5, 0), setBarChangeRate(0, 1)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 50
	var s := tex.get_size() if tex else Vector2.ZERO
	bar.size = s
	bar.pivot_offset = s * 0.5
	_imgProgressBg.add_child(bar)
	_imgProgressBg.move_child(bar, 0)
	EventUiUtils.setPos(bar, Vector2(_imgProgressBg.size.x * 0.5, _imgProgressBg.size.y * 0.52))
	_imgProgress = bar
	_progressH = s.y
	EventUiUtils.setLocalZOrder(bar, 1)
	for n in [_nodeGift1, _nodeGift2, _nodeGift3, _txtProgress]:
		EventUiUtils.setLocalZOrder(n, 2)
	EventUiUtils.setLocalZOrder(_imgToken, 3)


func _onShowInfo() -> void:
	var popup = Event22Module.getInstance().getPopup()
	if popup:
		popup.showMilestonesPopup()


func getPopup() -> Node:
	return Event22Module.getInstance().getPopup()


func animEarnScore(_score: float) -> void:
	pass


func formatItem(item: ItemCell, size = null, _index: int = 0) -> void:
	Event22Utils.formatItemCell(item, size)


func updateProgressSize(percent: float, s: float) -> void:
	var percentSize := s / _progressH if _progressH > 0 else 0.0
	(_imgProgress as TextureProgressBar).value = clampf(percent * 100 * percentSize, 0, 100)


func getCurrentSize(node: Control) -> float:
	return EventUiUtils.getPos(node).y - EventUiUtils.getPos(_imgProgress).y + _progressH * 0.45


func getGiftScale() -> float:
	return 0.8


func getGiftCenterPoint() -> Vector2:
	return Vector2(0, 10)


func getMaxColumn() -> int:
	return 5


func formatBestItem(item: ItemCell, size = null, index: int = 0) -> void:
	super(item, size if size is Vector2 else Vector2(70, 70), index)
	LabelStyle.setFontSize(item._txtAmount, 29)
	item._refitAmount()
	if item._txtAmount.has_meta(&"_strokeSync"):
		(item._txtAmount.get_meta(&"_strokeSync") as Callable).call()
