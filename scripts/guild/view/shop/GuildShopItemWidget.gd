## GuildShopItemWidget — ported from src/game/guild/view/guild-shop/GuildShopItemWidget.js
## (layout Ccs.GuildShopItemWidget): a guild shop item: name, icon, amount, the contribute point cost; grey and locked
## ("guild level x required") under the required guild level; weekly limited items show "rare", "left x/y" and the
## time to the weekly reset (refreshed every second in its last day), their buy button grey when sold out.
## Tap (not locked / sold out) = the buy callback. UIUtils.setContainer: the node is the cell's size (190.6 x 330).
class_name GuildShopItemWidget
extends BaseNode

var _data: GuildShopItemData = null
var _buyPressedCallback: Callable = Callable()
var _isLocked := false
var _isLimited := false
var _endTimeLimit := 0.0
var _updating := false


static func create() -> GuildShopItemWidget:
	var w := GuildShopItemWidget.new()
	w.syncAllChild(Ccs.GuildShopItemWidget)
	GuildQuestUi.applyTextures(w, "GuildShopItemWidget")
	GuildQuestUi.setContainer(w, w.ui("_root"))
	w._initUI()
	return w


func _initUI() -> void:
	name = "GuildShopItemWidget"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the whole cell takes the tap (the buy button is inside it)
	GuildQuestUi.initPressableInList(ui("_root"), _onBuyPressed)
	ui("_imgBonus").visible = false
	(ui("_txtBonus") as Label).text = Localization.text("txt_guild_shop_highlight")
	ui("_txtAmountLimit").visible = false
	ui("_layoutTimeLimit").visible = false


## onEnter
func _enter_tree() -> void:
	EventBus.addListenerToNode(self, CustomEvent.GUILD_SHOP_BUY_SUCCESS, onGuildShopBuySuccess)


func setData(data: GuildShopItemData) -> void:
	_data = data
	setItem(data.getItemData())
	setCost(data.getPointCost())
	setRequiredLevel(data.getRequiredGuildLevel())
	setLimited(data.getLimited())


func setItem(itemData: ItemGiftData) -> void:
	var itemConfig := ItemsManager.getInstance().getItemConfig(itemData.getID())
	(ui("_txtName") as Label).text = itemConfig.getName() if itemConfig else ""
	var img := ui("_imgItem") as Control
	img.scale = Vector2.ONE
	Utility.reloadImageTexture(img, itemConfig.getIcon() if itemConfig else ItemUtils.getItemImage(itemData.getID()))
	EventUiUtils.fitMin(img, 100, 100)
	(ui("_txtAmount") as Label).text = GameUtils.formatTextAmountItem(itemData.getID(), itemData.getAmount())


func setCost(cost: float) -> void:
	(ui("_txtCost") as Label).text = GuildUtils.formatNumber(cost)
	GuildQuestUi.alignCenterNodes([ui("_imgCostIcon"), ui("_txtCost")], 8)


func setRequiredLevel(requiredLevel: int) -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	setIsLocked(myGuild.getLevel() < requiredLevel, requiredLevel)


func setIsLocked(isLocked: bool, requiredLevel: int) -> void:
	_isLocked = isLocked
	ui("_nodeLock").visible = isLocked
	(ui("_root") as Control).modulate = Color("#7B7B7B") if isLocked else Color.WHITE
	if not isLocked:
		return
	(ui("_txtLock") as Label).text = Localization.text("txt_require_guild_level").replace("{x}", str(requiredLevel))


func refreshLimit() -> void:
	setLimited(_data.getLimited() if _data else null)


func setLimited(limit) -> void:
	var rootH: float = (ui("_root") as Control).size.y
	UIUtils.setCocosY(ui("_imgItem"), (0.62 if limit else 0.55) * rootH)
	UIUtils.setCocosY(ui("_txtAmount"), (0.42 if limit else 0.35) * rootH)
	ui("_imgBonus").visible = limit != null
	ui("_txtAmountLimit").visible = limit != null
	ui("_layoutTimeLimit").visible = limit != null
	_isLimited = limit != null and int(limit["max"]) - int(limit["current"]) <= 0
	GameUtils.setGrayScaleEnabled(ui("_layoutBuy"), _isLimited)
	if limit != null:
		(ui("_txtAmountLimit") as Label).text = Localization.text("txt_remain") + ": " + \
			str(int(limit["max"]) - int(limit["current"])) + "/" + str(int(limit["max"]))
		setEndTimeLimit(GuildManager.getInstance().getWeeklyResetShopTime() * 0.001)
	else:
		_updating = false


func setEndTimeLimit(endTime: float) -> void:
	_endTimeLimit = endTime
	var remainTime := _endTimeLimit - TimeUtil.now()
	_setTextTimeLimit(remainTime)
	_updating = remainTime <= 86400


func _process(_dt: float) -> void:
	if not _updating:
		return
	var remainTime := _endTimeLimit - TimeUtil.now()
	if remainTime > 0:
		_setTextTimeLimit(remainTime)
	else:
		_updating = false
		refreshLimit()


func _setTextTimeLimit(remainTime: float) -> void:
	(ui("_txtTimeLimit") as Label).text = TimeUtil.formatCountdownTime(remainTime)


func setBuyPressedCallback(callback: Callable) -> void:
	_buyPressedCallback = callback


func _onBuyPressed() -> void:
	if _isLocked or _isLimited:
		return
	if _buyPressedCallback.is_valid():
		_buyPressedCallback.call(self)


func getData() -> GuildShopItemData:
	return _data


func isLocked() -> bool:
	return _isLocked


func isSoldOut() -> bool:
	return _isLimited


func onGuildShopBuySuccess(shopID) -> void:
	if _data == null or shopID == null:
		return
	if _data.getShopID() != int(shopID):
		return
	refreshLimit()
