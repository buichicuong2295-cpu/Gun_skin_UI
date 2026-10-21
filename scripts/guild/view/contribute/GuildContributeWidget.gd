## GuildContributeWidget — ported from src/game/guild/view/guild-contribute/GuildContributeWidget.js
## (layout Ccs.GuildContributeWidget): one contribution: its pack picture (pack1..), the rewards (contribute points +
## guild xp, tap = hint), the action button: "free x times" or the cost (gold / gem); grey when today's limit is
## reached. UIUtils.setContainer: the node is the item's size (484 x 123).
class_name GuildContributeWidget
extends BaseNode

var _data: GuildContributeConfigData.ItemInfo = null
var _rewardWidgets: Array = []
var _contributePressCallback: Callable = Callable()
var _itemPressCallback: Callable = Callable()


static func create() -> GuildContributeWidget:
	var w := GuildContributeWidget.new()
	w.syncAllChild(Ccs.GuildContributeWidget)
	GuildQuestUi.applyTextures(w, "GuildContributeWidget")
	GuildQuestUi.setContainer(w, w.ui("_layoutRoot"))
	GuildQuestUi.initPressableInList(w.ui("_layoutContributeAction"), w._onPressContribute)
	return w


func setData(data: GuildContributeConfigData.ItemInfo) -> void:
	_data = data
	_setCost(data.getItemId(), data.getCost())
	_setPoint(data.getPoint())
	setRemainFreeCnt(data.getFreeCnt())


## pack1.png .. by the position in the list (JS's guard `index <= 0 && index > 3` never holds)
func setIndex(index: int) -> void:
	var img: Control = ui("_imgRewardIcon")
	var frame := "guild-contribute/pack%d.png" % (index + 1)
	if ResMgr.getTexture(frame) == null:
		frame = "guild-contribute/pack1.png"
	UIUtils.loadTexture(img, frame)


func setRemainFreeCnt(count: int) -> void:
	var isFree := count > 0
	ui("_layoutFree").visible = isFree
	ui("_layoutCost").visible = not isFree
	if count > 0:
		(ui("_txtFreeRemainCnt") as Label).text = str(count) + " " + Localization.text("TXT_EVT03_PER_SPIN")


func _setPoint(points: float) -> void:
	for w in _rewardWidgets:
		w.queue_free()
	_rewardWidgets = []
	var box: Control = ui("_layoutReward")
	for item in [ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT, points),
			ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_XP, points)]:
		var widget := GuildItemReward.create(3)
		box.add_child(widget)
		widget.setData(item)
		GuildQuestUi.initPressableInList(widget.ui("_layoutRoot"), _onPressItem.bind(widget))
		_rewardWidgets.append(widget)
	GuildQuestUi.flexColumn(box, _rewardWidgets, "center", "flex-start", 7)


func _setCost(itemId: int, cost: float) -> void:
	var txt := ui("_txtContributeCost") as Label
	txt.text = GuildUtils.formatNumber(cost, 10)
	var img := ui("_imgContributeCost") as Control
	Utility.reloadImageTexture(img, ItemUtils.getItemImage(itemId))
	img.scale = Vector2.ONE
	EventUiUtils.fitMin(img, 35, 35)
	GuildQuestUi.alignCenterNodes([txt, img], 5)


func getData() -> GuildContributeConfigData.ItemInfo:
	return _data


func getContributeActionNode() -> Control:
	return ui("_layoutContributeAction")


func setPressCallback(callback: Callable) -> void:
	_contributePressCallback = callback


func _onPressContribute() -> void:
	if _contributePressCallback.is_valid():
		_contributePressCallback.call(self)


func setPressItemCallback(callback: Callable) -> void:
	_itemPressCallback = callback


func _onPressItem(itemWidget: GuildItemReward) -> void:
	if _itemPressCallback.is_valid():
		_itemPressCallback.call(itemWidget)


func grayScaleBtnAction() -> void:
	GameUtils.setGrayScaleEnabled(ui("_imgActionBg"), true)
	GameUtils.setGrayScaleEnabled(ui("_imgContributeCost"), true)
	for n in ["_txtFree", "_txtFreeRemainCnt", "_txtContributeCost"]:
		Utility.setTextColor(ui(n), Color("#4F4F4F"))
	ui("_imgRedDot").visible = false


func onContribute() -> void:
	setRemainFreeCnt(_data.getFreeCnt())


func updateData(data: GuildContributeConfigData.ItemInfo) -> void:
	_data = data
	setRemainFreeCnt(data.getFreeCnt())


func getRewardWidgets() -> Array:
	return _rewardWidgets
