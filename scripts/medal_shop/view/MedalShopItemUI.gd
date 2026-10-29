## MedalShopItemUI — ported from src/game/medal-shop/ui/MedalShopItemUI.js (layout Res.medal_shop_item_ui, 192×308)
## A shop item: name, attributes, icon (wings drawn with Wings), price with currency icon (or FREE), amount, life time,
## level lock, cooldown, red dot, new / hot deal (gold frame, -x %, old price struck, sale countdown).
## Tap: consumables -> MedalShopBuyPopup, others buy at once. The node's origin is the item centre.
## A gun skin is its spine preview (GunSkin.createForShop, idle) at the icon's place.
## TODO(GĐ3): fish skin previews (item icons for now), online reward (DailyModule) + blink particle,
##            fish skin tip, factor amount (super mode quick shop).
class_name MedalShopItemUI
extends BaseNode

const SIZE := Vector2(192, 308)
const COLOR_TEXTPRICE := Color8(255, 255, 255)
const NAME_FONT_SIZE := 27

var _id := -111
var _itemId := 0
var _textPrice: TextWithIcon = null
var _txtOldPrice: Label = null
var _txtLine: TextureRect = null
var _countDownTime := 0.0
var _levelRequired := 0
var _isLocked := false
var _havePopup := false
var _price := 0
var _priceUnit := 0
var _att := ""
var _oneClickToBuy := false
var _hotDeal: MedalShopData.HotDeal = null
var _endTimeSale := 0.0
var _saleCountdown := false


func _init() -> void:
	super()
	syncAllChild(_getCCSFile())
	custom_minimum_size = _getSize()
	_initStates()
	_addTextPrice()


func _ready() -> void:
	EventBus.addListenerToNode(self, MedalShopModule.EVENT_UPDATE_ITEM_UI, func(_v): syncData())


## @override (MedalShopQuickBuyItemUI)
func _getCCSFile() -> String:
	return Res.medal_shop_item_ui


func _getSize() -> Vector2:
	return SIZE


func _initStates() -> void:
	var btn: Control = ui("_btnItem")
	for n in ["_txtATT", "_imgTimeSale", "_imgOffer", "_nodeLock", "_reddot", "_imgNew", "_frameLifeTime"]:
		ui(n).visible = false
	for n in ["_txtATT", "_imgNew", "_frameLifeTime", "_textAmount"]:
		(ui(n) as CanvasItem).z_index = 1
	for n in ["_imgTimeSale", "_imgOffer"]:
		(ui(n) as CanvasItem).z_index = 2
	var lock: Control = ui("_textLock")
	lock.size.x = btn.size.x  # setTextAreaSize(btn size)
	lock.position.x = -btn.size.x * 0.5
	if lock is Label or lock is RichTextLabel:
		lock.set("autowrap_mode", TextServer.AUTOWRAP_WORD_SMART)
	# _textAmount anchor (1, 0.5) at (w - 15, h * 0.45); the texts size themselves in Cocos: one line here
	var amount: Control = ui("_textAmount")
	amount.position.x = btn.size.x - 15 - amount.size.x
	InventoryItemUI._singleLine(amount, 120, true)
	InventoryItemUI._singleLine(ui("_textName"), btn.size.x)
	InventoryItemUI._singleLine(ui("_textCountdown"), btn.size.x)
	InventoryItemUI._singleLine(ui("_textLifeTime"), 120)
	InventoryItemUI._singleLine(ui("_txtTimeSale"), 120)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnItem"):
		_onBtnItemClicked()


func _addTextPrice() -> void:
	var btn: Control = ui("_btnItem")
	_textPrice = TextWithIcon.create("", Utility.getNumberFont(), 35, "icon_medal.png")
	_textPrice.name = "_textPrice"
	btn.add_child(_textPrice)
	_textPrice.setIconScale(0.5)
	_textPrice.position = Vector2(btn.size.x * 0.5, btn.size.y * (1 - 0.16))
	_textPrice.setColor(COLOR_TEXTPRICE)
	_textPrice.enableOutline(Color.BLACK, 2)
	_textPrice.enableShadow(Color.BLACK, Vector2(0, 3))


func syncData() -> void:
	var d := MedalShopData.getInstance().getItemHotDeal(MedalShopData.getInstance().shopId2ItemId(_id))
	if d and MedalShopData.checkHotDealAvailable(d):
		setHotDeal(d)
	else:
		clearHotDeal()
	_refreshFactorAmount()


func _onBtnItemClicked() -> void:
	if _id == ItemConstants.ITEM_ID.ONLINE_REWARD:
		DailyModule.getInstance().sendClaimOnlineRewardReq()
		return
	if _havePopup and _price > 0:
		_showPopupConfirm()
		return
	var itemId := MedalShopData.getInstance().shopId2ItemId(_id)
	if ItemsManager.getInstance().checkItemGroup(itemId, ItemConstants.GROUP.CONSUMABLE) and not _oneClickToBuy:
		MedalShopBuyPopup.showPopup(_id, _price, _priceUnit)
	else:
		MedalShopModule.getInstance().sendBuyMedalShopItemRequest(_id)


## setItemName(name): 27 px, shrunk to 95 % of the button
func setItemName(n: String) -> void:
	var t = ui("_textName")
	InventoryItemUI._setText(t, n)
	InventoryItemUI._fitWidth(t, (ui("_btnItem") as Control).size.x * 0.95)


func getItemName() -> String:
	var t = ui("_textName")
	return t.text if t is Label else (t as RichTextLabel).get_parsed_text()


func setPrice(price: int, priceUnit: int) -> void:
	_priceUnit = priceUnit
	_price = price
	if price > 0:
		var unitIcon := ItemUtils.getItemImage(priceUnit)
		if unitIcon != "":
			_textPrice.setIcon(unitIcon)
		_textPrice.setFont(Utility.getNumberFont())
		_textPrice.setString(MeowUtils.formatNumber(price, 13, true))
	else:
		_textPrice.setFont(Utility.getDefaultFont())
		_textPrice.setString(Localization.text("FREE"))
		_textPrice.setIconVisible(false)


func setCountdown(seconds: float) -> void:
	_countDownTime = seconds
	refreshTextCountdown()
	setCountdownVisible(seconds > 0)


func refreshTextCountdown() -> void:
	InventoryItemUI._setText(ui("_textCountdown"), TimeUtil.formatCountdownTime(_countDownTime))


func getCountdown() -> float:
	return _countDownTime


func setCountdownVisible(v: bool) -> void:
	ui("_textCountdown").visible = v
	_textPrice.visible = not v
	if v or not _isLocked:
		setActive(not v)


func _process(dt: float) -> void:
	if _countDownTime > 0:
		_countDownTime -= dt
		if _countDownTime <= 0:
			_countDownTime = 0
			setCountdownVisible(false)
		else:
			refreshTextCountdown()
	if _saleCountdown:
		var remain := _endTimeSale - TimeUtil.now()
		if remain > 0:
			_setTextTimeSale(remain)
		else:
			_saleCountdown = false
			clearHotDeal()


func setActive(active: bool) -> void:
	var btn: BaseButton = ui("_btnItem")
	btn.disabled = not active
	btn.modulate = Color.WHITE if active else Color8(147, 144, 144)


func setAmount(amount: int) -> void:
	var t = ui("_textAmount")
	InventoryItemUI._setText(t, "x" + MeowUtils.formatNumber(amount, 8, true))
	(t as Control).visible = amount > 1
	if _price > 0:
		_textPrice.setString(MeowUtils.formatNumber(_price * amount, 13, true))
	if _hotDeal:
		_textPrice.setString(MeowUtils.formatNumber(_hotDeal.getDiscountPrice() * amount, 13, true))
		if _txtOldPrice:
			_txtOldPrice.visible = not (_factorAmount > 1)


## setIcon(icon): a gun skin spine at the icon's place, wings drawn (rotated -90, scale 0.4, 60 px lower), everything
## else uses the item image
func setIcon(icon: String) -> void:
	var img: TextureRect = ui("_imageIcon")
	var itemId := MedalShopData.getInstance().shopId2ItemId(_id)
	var gunSkin := GunSkin.createForShop(itemId) if itemId else null
	if gunSkin:
		gunSkin.position = InventoryItemUI._anchorCenter(img)
		img.get_parent().add_child(gunSkin)
		gunSkin.playAnimIdle()
		if _id == ItemConstants.ITEM_ID.ONLINE_REWARD:
			addBlinkBlinkEffect()
		return
	if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.WING) and Wings.has(itemId):
		var wings := Wings.create(itemId)
		if wings:
			wings.position = InventoryItemUI._anchorCenter(img) + Vector2(0, 60)
			wings.rotation_degrees = -90
			wings.scale = Vector2(0.4, 0.4)
			img.get_parent().add_child(wings)
			img.visible = false
			return
	if icon != "":
		Utility.reloadImageTexture(img, icon)
	if _id == ItemConstants.ITEM_ID.ONLINE_REWARD:
		addBlinkBlinkEffect()


## sparkles on the free gift icon
func addBlinkBlinkEffect() -> void:
	var img: Control = ui("_imageIcon")
	var p := UIUtils.addParticleEffect(self, Res.blink_plist, Vector2.ZERO)
	if p:
		p.position = InventoryItemUI._anchorCenter(img) + (img.get_parent() as Control).position
		p.z_index = 1


func getIcon() -> Control:
	return ui("_imageIcon")


func getLevelRequired() -> int:
	return _levelRequired


## Utility.getTextLevelRequired(level)
func setLevelRequired(level: int) -> void:
	_levelRequired = level
	InventoryItemUI._setText(ui("_textLock"), Localization.text("TXT_LEVEL_REQUIRED").replace("@level@", str(level)))
	if level <= 0:
		setLock(false)


func setLock(lock: bool) -> void:
	_isLocked = lock
	ui("_nodeLock").visible = lock
	if lock or not ui("_textCountdown").visible:
		setActive(not lock)
	if lock:
		ui("_textCountdown").visible = false


func isLocked() -> bool:
	return _isLocked


func show_item(delay: float) -> void:
	modulate.a = 0.0
	var btn: BaseButton = ui("_btnItem")
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(self, "modulate:a", 1.0, 0.1)
	t.tween_callback(func(): btn.mouse_filter = Control.MOUSE_FILTER_STOP)


func setRedDotVisisble(v: bool) -> void:
	ui("_reddot").visible = v


func hasRedDot() -> bool:
	return ui("_reddot").visible


func setId(id: int) -> void:
	_id = id
	name = "shop_item_%d" % id


func getId() -> int:
	return _id


func setItemId(v: int) -> void:
	_itemId = v


func getItemId() -> int:
	return _itemId


func setNewStatus(isNew: bool) -> void:
	ui("_imgNew").visible = isNew
	_setButtonTexture("ui_btn_square_gold.png" if isNew else "ui_btn_square.png")


func setButtonGold() -> void:
	_setButtonTexture("ui_btn_square_gold.png")


func setButtonNormal() -> void:
	_setButtonTexture("ui_btn_square.png")


## setFactorAmount(amount): super mode multiplier of the quick shop; a hot deal caps it at its remaining amount
var _factorAmount := 1
var _baseFactorAmount := -1


func setFactorAmount(amount: int) -> void:
	_baseFactorAmount = amount
	_factorAmount = _resolveFactorAmount(amount)
	setAmount(_factorAmount)


func _resolveFactorAmount(amount: int) -> int:
	if _hotDeal == null or not MedalShopData.checkHotDealAvailable(_hotDeal):
		return amount
	var avail := _hotDeal.getAvailableAmount()
	return amount if avail >= amount else maxi(1, avail)


func _refreshFactorAmount() -> void:
	if _baseFactorAmount >= 0:
		setFactorAmount(_baseFactorAmount)


func _setButtonTexture(file: String) -> void:
	UIUtils.loadButtonTextures(ui("_btnItem"), file, file, file)


func setLifeTime(lifeTime: float) -> void:
	ui("_frameLifeTime").visible = lifeTime > 0
	var text := str(roundi(lifeTime) if is_equal_approx(lifeTime, roundf(lifeTime)) else lifeTime) + " " + Localization.text("day_text")
	if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
		var w := text.split(" ")
		w.reverse()
		text = " ".join(w)
	InventoryItemUI._setText(ui("_textLifeTime"), text)


## getIconPosition: Cocos world position of the icon
func getIconPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("_imageIcon"))


func setHavePopupConfirm(b: bool) -> void:
	_havePopup = b


func _showPopupConfirm() -> void:
	var popup := PopupManager.showPopupInform(Localization.text("BUY_ITEM_CONFIRM").replace("@itemName@", getItemName()),
		"emo_2.png", false, "popup_medal_shop_buy_confirm", func(): MedalShopModule.getInstance().sendBuyMedalShopItemRequest(_id))
	if popup:
		popup.setBtnCloseVisible(true)


func setAttDescription(att: String) -> void:
	_att = att
	var t = ui("_txtATT")
	(t as Control).visible = att != ""
	if att != "":
		InventoryItemUI._setText(t, Localization.text(att))
		InventoryItemUI._fitWidth(t, (ui("_btnItem") as Control).size.x - 20)
	else:
		InventoryItemUI._setText(t, "")


func setEnableOneClickToBuy(b: bool) -> void:
	_oneClickToBuy = b


func clearHotDeal() -> void:
	_hotDeal = null
	_saleCountdown = false
	setButtonNormal()
	ui("_txtATT").visible = _att != ""
	ui("_imgTimeSale").visible = false
	ui("_imgOffer").visible = false
	var btn: Control = ui("_btnItem")
	_textPrice.position.x = btn.size.x * 0.5
	if _price > 0:
		_textPrice.setString(MeowUtils.formatNumber(_price, 13, true))
	if _txtOldPrice:
		_txtOldPrice.queue_free()
		_txtOldPrice = null


func setHotDeal(d: MedalShopData.HotDeal) -> void:
	clearHotDeal()
	_hotDeal = d
	setButtonGold()
	addTextDiscountPrice(_price)
	ui("_imgOffer").visible = true
	ui("_txtATT").visible = false
	InventoryItemUI._setText(ui("_txtOffer"), "-" + str(d.getDiscountPercent()) + "%")
	_textPrice.setString(MeowUtils.formatNumber(d.getDiscountPrice(), 13, true))
	ui("_imgTimeSale").visible = true
	setEndTimeSale(d.getEndTime())


## old price on the left, struck through; the new price moves right
func addTextDiscountPrice(price: int) -> void:
	var btn: Control = ui("_btnItem")
	_textPrice.position.x = btn.size.x * 0.64
	_txtOldPrice = Utility.createText(MeowUtils.formatNumber(price, 7, true), 30)
	Utility.setOutline(_txtOldPrice, Color.BLACK, 2)
	_txtOldPrice.name = "_txtOldPrice"
	_txtOldPrice.z_index = 2
	btn.add_child(_txtOldPrice)
	TextUtils.fitTextWidth(_txtOldPrice, 50)
	var ts := _txtOldPrice.get_minimum_size()
	_txtOldPrice.size = ts
	_txtOldPrice.position = Vector2(10, _textPrice.position.y + 5 - ts.y * 0.5)
	var line := TextureRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.texture = ResMgr.getTexture("mini_red_line.png")
	if line.texture:
		line.size = line.texture.get_size()
	line.pivot_offset = line.size * 0.5
	line.scale = Vector2(1.1, 1.1)
	line.rotation_degrees = -15
	line.position = Vector2(ts.x * 0.5, ts.y * (1 - 0.45)) - line.size * 0.5
	_txtOldPrice.add_child(line)
	_txtLine = line


func setEndTimeSale(endTime: float) -> void:
	_endTimeSale = endTime
	var remain := endTime - TimeUtil.now()
	_setTextTimeSale(remain)
	_saleCountdown = remain <= 86400


func _setTextTimeSale(remain: float) -> void:
	InventoryItemUI._setText(ui("_txtTimeSale"), TimeUtil.formatCountdownTime(remain))
