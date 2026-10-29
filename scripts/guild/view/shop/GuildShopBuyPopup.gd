## GuildShopBuyPopup — ported from src/game/guild/view/guild-shop/GuildShopBuyPopup.js (extends MedalShopBuyPopup,
## layout Res.medal_shop_buy_popup): buy a guild shop item with contribute points: the medal shop's buy popup with the
## guild item, my points as the resource, the weekly limit as its "hot deal" (no discount badge), eternal items
## bought one at a time (no +/-), blind boxes without description / typing (icon higher). Closes when this shop item
## is bought (GUILD_SHOP_BUY_SUCCESS).
## GuildManager.getItemLimitData returns a dict: it is turned into the medal shop's HotDeal here.
## A gun skin preview is the medal shop's spine, scale 0.8 and 20 px higher.
class_name GuildShopBuyPopup
extends MedalShopBuyPopup

const POPUP_NAME := "GuildShopBuyPopup"
const BLIND_BOX_ITEM_PARENT_HEIGHT_RATIO := 0.6

var _data: GuildShopItemData = null


## JS GuildShopBuyPopup.showPopup(data, cost) (the medal shop popup's static showPopup takes other arguments)
static func showGuildPopup(data: GuildShopItemData, cost: float) -> GuildShopBuyPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var existing := parent.get_node_or_null(POPUP_NAME)
	if existing:
		return existing as GuildShopBuyPopup
	var popup := GuildShopBuyPopup.new()
	popup.name = POPUP_NAME
	popup.setData(data)
	popup.setPrice(int(cost))
	popup.setUnitPrice(ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT)
	popup.syncData()
	popup.calcTotalPrice()
	PopupManager.showLayer(popup, POPUP_NAME, parent)
	return popup


## the guild shop listens to its own buy event, not the medal shop's
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	EventBus.addListenerToNode(self, CustomEvent.GUILD_SHOP_BUY_SUCCESS, _onGuildShopBuySuccess)


func setData(data: GuildShopItemData) -> void:
	if data == null:
		return
	_data = data
	setItemId(data.getItemId())


func getData() -> GuildShopItemData:
	return _data


func setItemId(itemId: int) -> void:
	_itemId = itemId
	_itemShopId = _data.getShopID() if _data else 0
	var nameLabel := ui("_txtItemName") as Label
	if nameLabel:
		nameLabel.text = ItemUtils.getName(_itemId)
		TextUtils.fitTextWidth(nameLabel, (ui("_imgPopup") as Control).size.x * 0.65)
	setIcon(_itemId)
	_syncEternalBuyState()


func _isEternalItem() -> bool:
	var cfg := ItemsManager.getInstance().getItemConfig(_itemId)
	if cfg == null:
		return false
	return cfg.getAttributes().any(func(a): return int(a.get("type", 0)) == ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM)


func _syncEternalBuyState() -> void:
	var isEternal := _isEternalItem()
	ui("_btnDecrease").visible = not isEternal
	ui("_btnIncrease").visible = not isEternal
	if not isEternal:
		return
	if _editBox:
		_editBox.text = "1"
	(ui("_txtAmount") as Label).text = "1"
	(ui("_btnDecrease") as BaseButton).disabled = true
	(ui("_btnIncrease") as BaseButton).disabled = true


func getValueEditBox(isUseMax: bool = true) -> int:
	if _isEternalItem():
		return 1
	return super(isUseMax)


func calcTotalPrice(isUseMax: bool = true) -> void:
	super(isUseMax)
	_syncEternalBuyState()


func syncData() -> void:
	_syncHotDeal()
	_syncBlindBoxPresentation(_itemId)


func getUserResourceForBuying() -> float:
	if _unitPrice == ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT:
		return GuildManager.getInstance().getMyPoint()
	return super()


func getTextNotifyByUnitPrice() -> String:
	if _unitPrice == ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT:
		return Localization.text("txt_guild_not_enough_contribute_point")
	return super()


## the weekly limit of the item as the medal shop's hot deal
func _syncHotDeal() -> void:
	var limit = GuildManager.getInstance().getItemLimitData(_data)
	clearHotDeal()
	if limit is Dictionary:
		var d := MedalShopData.HotDeal.new()
		d.setItemID(int(limit.get("itemId", 0)))
		d.setLimitAmount(int(limit.get("limitAmount", 0)))
		d.setAvailableAmount(int(limit.get("availableAmount", 0)))
		d.setDiscountPercent(int(limit.get("discountPercent", 0)))
		d.setEndTime(int(limit.get("endTime", 0)))
		d.setDiscountPrice(int(limit.get("discountPrice", _price)))
		_isHotDeal = true
		_amountHotDeal = d.getAvailableAmount()
		setHotDeal(d)


func setHotDeal(d: MedalShopData.HotDeal) -> void:
	super(d)
	ui("_imgOffer").visible = false


func onBtnBuyClicked() -> void:
	var amount := 1 if _isEternalItem() else getValueEditBox()
	GuildManager.getInstance().requestShopBuy(_itemId, amount, _data.getShopID() if _data else 0)


func setIcon(itemId: int) -> void:
	super(itemId)
	_syncBlindBoxPresentation(itemId)
	if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.GUN_SKIN) and is_instance_valid(_gunSkin):
		_gunSkin.scale = Vector2(0.8, 0.8)
		_gunSkin.position.y -= 20


func _syncBlindBoxPresentation(itemId: int) -> void:
	var isBlindBox := _isBlindBoxItem(itemId)
	if hasUi("_txtDescription"):
		ui("_txtDescription").visible = not isBlindBox
	if isBlindBox and _editBox:
		_editBox.editable = false
		_editBox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if isBlindBox:
		_setBlindBoxItemPosition()


func _setBlindBoxItemPosition() -> void:
	var img := ui("_imgItem") as Control
	var parent := img.get_parent() as Control if img else null
	if parent == null:
		return
	UIUtils.setCocosY(img, parent.size.y * BLIND_BOX_ITEM_PARENT_HEIGHT_RATIO)


func _isBlindBoxItem(itemId: int) -> bool:
	var cfg := ItemsManager.getInstance().getItemConfig(itemId)
	if cfg == null:
		return false
	var category := cfg.getCategory()
	return cfg.getGroup() == ItemConstants.GROUP.BLIND_BOX or category == "blind_box" or category == "BLIND_BOX"


func _onGuildShopBuySuccess(shopID) -> void:
	if _data == null or shopID == null:
		return
	if _data.getShopID() != int(shopID):
		return
	hide_popup()
