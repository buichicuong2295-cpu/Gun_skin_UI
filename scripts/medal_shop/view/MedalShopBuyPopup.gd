## MedalShopBuyPopup — ported from src/game/medal-shop/ui/MedalShopBuyPopup.js (layout Res.medal_shop_buy_popup)
## Buy a consumable in bulk: item icon (wings drawn), name, description, amount (invisible edit box over the amount
## frame + / - buttons, held = repeat, faster after 1.5 s), total price with the currency icon, "not enough" notice,
## hot deal (-x %, remaining x/y, sale countdown). Buying closes it (or resets it on a hot deal).
## A gun skin is its spine preview (GunSkin.createForShop, idle) 15 px under the icon's place.
class_name MedalShopBuyPopup
extends PopupBehavior

const UNIT_TIME_BASIC_BUY := 45  # ms
const UNIT_TIME_QUICK_BUY := 7

var _itemShopId := 0
var _itemId := 0
var _price := 100
var _unitPrice := 1
var _amountHotDeal := 0
var _isHotDeal := false
var _hotDealData: MedalShopData.HotDeal = null
var _txtPrice: TextWithIcon = null
var _editBox: LineEdit = null
var _value := 1
var _endTimeSale := 0.0
var _saleCountdown := false
var _holdDir := 0  # +1 / -1 while a +/- button is held
var _holdTime := 0.0
var _holdAcc := 0.0
var _gunSkin: GunSkin = null


static func showPopup(shopId: int, price: int, unitPrice: int) -> MedalShopBuyPopup:
	var parent: Node = MedalShopUI.getCurrent()
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("MedalShopBuyPopup"):
		return null
	var popup := MedalShopBuyPopup.new()
	popup.setItemId(shopId)
	popup.setPrice(price)
	popup.setUnitPrice(unitPrice)
	popup.syncData()
	popup.calcTotalPrice()
	popup.name = "MedalShopBuyPopup"
	popup.z_index = 9
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Res.medal_shop_buy_popup)
	_initPopup()
	_initEditBox()
	_initTextPrice()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	ui("_txtNotify").visible = false
	ui("_imgOffer").visible = false
	var ts: Control = ui("_imgTimeSale")
	ts.position.y -= 5  # _imgTimeSale.y += 5 (Cocos y up)
	for n in ["_btnIncrease", "_btnDecrease"]:
		var b: BaseButton = ui(n)
		b.button_down.connect(_onHoldStart.bind(1 if n == "_btnIncrease" else -1))
		b.button_up.connect(_onHoldEnd)


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, MedalShopModule.EVENT_HIDE_POPUP_BUY, func(_v): resetAfterBuyItem())


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnBuy"):
		onBtnBuyClicked()


## the amount frame takes taps for typing; the label shows the formatted value
func _initEditBox() -> void:
	var box: Control = ui("_imgEditBox")
	_editBox = LineEdit.new()
	_editBox.size = box.size
	_editBox.modulate.a = 0.0  # setOpacity(0)
	_editBox.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_editBox.text = "1"
	_editBox.focus_entered.connect(func(): ui("_txtAmount").visible = false)
	_editBox.focus_exited.connect(func():
		ui("_txtAmount").visible = true
		editBoxReturn())
	_editBox.text_submitted.connect(func(_t): _editBox.release_focus())
	box.add_child(_editBox)
	_setAmountText(1)


func _initTextPrice() -> void:
	var btn: Control = ui("_btnBuy")
	_txtPrice = TextWithIcon.create("333", Utility.getDefaultFont(), 37, "common_small_gold.png")
	_txtPrice.position = Vector2(btn.size.x * 0.53, btn.size.y * (1 - 0.575))
	_txtPrice.setIconScale(0.9)
	_txtPrice.enableOutline(Color("#8f5519"), 1)
	btn.add_child(_txtPrice)


func syncData() -> void:
	var d := MedalShopData.getInstance().getItemHotDeal(_itemId)
	clearHotDeal()
	if d and MedalShopData.checkHotDealAvailable(d):
		_isHotDeal = true
		_amountHotDeal = d.getAvailableAmount()
		setHotDeal(d)


## getValueEditBox(isUseMax): 1..max
func getValueEditBox(isUseMax: bool = true) -> int:
	var v := _editBox.text.to_int() if _editBox else 1
	if v < 1:
		v = 1
	var mx := getMaxAmountCanBuy()
	if v > mx and isUseMax:
		v = mx
	return v


func editBoxReturn() -> void:
	var v := getValueEditBox()
	_editBox.text = str(v)
	_setAmountText(v)
	calcTotalPrice()


func _setAmountText(v: int) -> void:
	var t: Label = ui("_txtAmount")
	t.text = MeowUtils.formatNumber(v, 13, true)
	Utility._settings(t).font_size = 40
	t.remove_meta(&"_defaultFontSize")
	TextUtils.fitTextWidth(t, (ui("_imgEditBox") as Control).size.x - 20)


func setPrice(price: int) -> void:
	_price = price


func setUnitPrice(unitPrice: int) -> void:
	_unitPrice = unitPrice
	_txtPrice.setIcon(getIconByUnitPrice(unitPrice))


func setItemId(shopId: int) -> void:
	_itemShopId = shopId
	_itemId = MedalShopData.getInstance().shopId2ItemId(shopId)
	var name: Label = ui("_txtItemName")
	var config := ItemsManager.getInstance().getItemConfig(_itemId)
	name.text = config.getName() if config else ""
	TextUtils.fitTextWidth(name, (ui("_imgPopup") as Control).size.x * 0.65)
	setIcon(_itemId)


func setIcon(itemId: int) -> void:
	var img: Control = ui("_imgItem")
	img.visible = false
	var gunSkin := GunSkin.createForShop(itemId) 		if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.GUN_SKIN) else null
	if gunSkin:
		gunSkin.position = InventoryItemUI._anchorCenter(img) + Vector2(0, 15)
		img.get_parent().add_child(gunSkin)
		gunSkin.playAnimIdle()
		_gunSkin = gunSkin
	elif ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.WING) and Wings.has(itemId):
		var wings := Wings.create(itemId)
		wings.position = InventoryItemUI._anchorCenter(img) + Vector2(0, 70)
		wings.rotation_degrees = -90
		wings.scale = Vector2(0.6, 0.6)
		img.get_parent().add_child(wings)
	else:
		img.visible = true
		Utility.reloadImageTexture(img, ItemUtils.getItemImage(itemId))
	var desc: Label = ui("_txtDescription")
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	desc.text = InventoryUtils.getHtmlDescription(config) if config else ""
	TextUtils.adjustFontSizeWithArea(desc, Vector2((ui("_imgPopup") as Control).size.x * 0.8, 65))


func calcTotalPrice(isUseMax: bool = true) -> void:
	var amount := getValueEditBox(isUseMax)
	var mx := getMaxAmountCanBuy()
	var total := getTotalPrice(amount)
	_txtPrice.setString(MeowUtils.formatNumber(total, 7, true))
	var popup: Control = ui("_imgPopup")
	var box: Control = ui("_imgEditBox")
	var notEnough := getUserResourceForBuying() < total
	UIUtils.setCocosY(box, popup.size.y * (0.35 if notEnough else 0.31))
	ui("_txtNotify").visible = notEnough
	(ui("_btnBuy") as BaseButton).disabled = notEnough
	if notEnough:
		(ui("_txtNotify") as Label).text = getTextNotifyByUnitPrice()
	(ui("_btnDecrease") as BaseButton).disabled = amount <= 1
	(ui("_btnIncrease") as BaseButton).disabled = amount >= mx
	if _isHotDeal and _hotDealData:
		var avail := maxi(_hotDealData.getAvailableAmount() - amount, 0)
		(ui("_txtLimitSale") as Label).text = Localization.text("txt_remain") + ": " + str(avail) + "/" + str(_hotDealData.getLimitAmount())


func onBtnBuyClicked() -> void:
	MedalShopModule.getInstance().sendBuyMedalShopItemRequest(_itemShopId, getValueEditBox())


func onBtnDecreaseClicked() -> void:
	var v := getValueEditBox(false)
	if v > 1:
		v -= 1
		_editBox.text = str(v)
		_setAmountText(v)
		calcTotalPrice(false)
	else:
		_onHoldEnd()


func onBtnIncreaseClicked() -> void:
	var v := getValueEditBox()
	if v < getMaxAmountCanBuy():
		v += 1
		_editBox.text = str(v)
		_setAmountText(v)
		calcTotalPrice()
	else:
		_onHoldEnd()


## press = one step, then after 200 ms one step per 45 ms, per 7 ms after 1.5 s (startLaunchModifyAmount)
func _onHoldStart(dir: int) -> void:
	if dir > 0:
		onBtnIncreaseClicked()
	else:
		onBtnDecreaseClicked()
	_holdDir = dir
	_holdTime = 0.0
	_holdAcc = 0.0


func _onHoldEnd() -> void:
	_holdDir = 0


func _process(dt: float) -> void:
	if _holdDir != 0:
		_holdTime += dt * 1000.0
		if _holdTime > 200:
			_holdAcc += dt * 1000.0
			var unit := UNIT_TIME_QUICK_BUY if _holdTime > 1500 else UNIT_TIME_BASIC_BUY
			while _holdAcc >= unit and _holdDir != 0:
				_holdAcc -= unit
				if _holdDir > 0:
					onBtnIncreaseClicked()
				else:
					onBtnDecreaseClicked()
	if _saleCountdown:
		var remain := _endTimeSale - TimeUtil.now()
		if remain > 0:
			_setTextTimeSale(remain)
		else:
			_saleCountdown = false
			clearHotDeal()


func getMaxAmountCanBuy() -> int:
	var mx := floori(getUserResourceForBuying() / maxf(getPriceAfterDiscount(), 1))
	if _isHotDeal and mx > _amountHotDeal:
		mx = _amountHotDeal
	return 1 if mx == 0 else mx


func getPriceAfterDiscount() -> float:
	return _hotDealData.getDiscountPrice() if _isHotDeal and _hotDealData else _price


func getTotalPrice(amount: int) -> float:
	var dp := getPriceAfterDiscount()
	if _isHotDeal:
		if amount <= _amountHotDeal:
			return amount * dp
		return _amountHotDeal * dp + (amount - _amountHotDeal) * _price
	return _price * amount


func getUserResourceForBuying() -> float:
	var info := LobbyModule.getInstance().getMyUserInfo()
	match _unitPrice:
		ItemConstants.ITEM_ID.GEM:
			return info.get("ticket", 0)
		ItemConstants.ITEM_ID.MEDAL:
			return info.get("medal", 0)
	return info.get("gold", 0)


func getTextNotifyByUnitPrice() -> String:
	match _unitPrice:
		ItemConstants.ITEM_ID.GEM:
			return Localization.text("txt_bc_out_of_tickets")
		ItemConstants.ITEM_ID.MEDAL:
			var medal := Localization.text("txt_item_medal")
			return Localization.text("wheel_text_fail_out_ticket").replace("@ticketName@!", medal).replace("@ticketName@", medal)
	return Localization.text("txt_bc_out_of_gold")


func resetAfterBuyItem() -> void:
	if not _isHotDeal:
		hide_popup()
	else:
		_editBox.text = "1"
		_setAmountText(1)
		syncData()
		calcTotalPrice(false)


func setHotDeal(d: MedalShopData.HotDeal) -> void:
	_hotDealData = d
	ui("_imgOffer").visible = true
	ui("_imgLimitSale").visible = true
	(ui("_txtOffer") as Label).text = "-" + str(d.getDiscountPercent()) + "%"
	(ui("_txtLimitSale") as Label).text = Localization.text("txt_remain") + ": " + str(d.getAvailableAmount()) + "/" + str(d.getLimitAmount())
	UIUtils.setCocosY(ui("_imgItem"), (ui("_imgPopup") as Control).size.y * 0.665)
	_txtPrice.setString(MeowUtils.formatNumber(ceili(_price * (1 - d.getDiscountPercent() / 100.0)), 13, true))
	ui("_imgTimeSale").visible = true
	_endTimeSale = d.getEndTime()
	var remain := _endTimeSale - TimeUtil.now()
	_setTextTimeSale(remain)
	_saleCountdown = remain <= 86400


func clearHotDeal() -> void:
	_hotDealData = null
	_amountHotDeal = 0
	_isHotDeal = false
	_saleCountdown = false
	ui("_imgTimeSale").visible = false
	ui("_imgOffer").visible = false
	ui("_imgLimitSale").visible = false
	UIUtils.setCocosY(ui("_imgItem"), (ui("_imgPopup") as Control).size.y * 0.68)
	calcTotalPrice(false)


func _setTextTimeSale(remain: float) -> void:
	(ui("_txtTimeSale") as Label).text = TimeUtil.formatCountdownTime(remain)


static func getIconByUnitPrice(unitPrice: int) -> String:
	match unitPrice:
		ItemConstants.ITEM_ID.GOLD:
			return "common_small_gold.png"
		ItemConstants.ITEM_ID.GEM:
			return "common_small_diamond.png"
		ItemConstants.ITEM_ID.MEDAL:
			return "icon_medal_small.png"
		ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT:
			return "guild_contribute_point_small.png"
	return "icon_medal_small.png"
