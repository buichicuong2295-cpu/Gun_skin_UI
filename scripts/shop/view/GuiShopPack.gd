## GuiShopPack — ported from src/game/shop/ui/GuiShopPack.js (VN market; built in code like the JS)
## One pack of a shop tab: the pack picture, the amount (gold / gems with the bonus), the price button, the event
## tokens the payment gives (ribbon), the channel-of-the-day tag, the ZaloPay discount, the offer icon. Tap = pay
## on the tab's channel (ATM / VISA / VietQR pages, SMS carrier, Zing card form, ZaloPay confirm, mobile money).
## The Control is the button (size = btn_payment_01.png); `node` sits at its centre and holds the content
## (JS positions are y-up from that centre).
## TODO(GĐ4): the VIP pack look (SHOP_VIP) and the piggy bank pack look (SHOP_FISHY_BANK: hammer / bonus icons).
class_name GuiShopPack
extends Control

const BTN_FILE := {NORMAL = "btn_payment_01.png", OFFER = "btn_payment_03.png", PASS = "btn_payment_02.png"}
const ZOOM_SCALE := -0.05
const CHANNEL := ShopConstant.CHANNEL

var _tab = null  # GuiShopTab
var _packInfo: PaymentPackageInfo = null
var packInfo: PaymentPackageInfo = null
var _carrier := 0
var packId := 0
var type := 0
var index := 0
var bonus: float = 0
var amount: float = 0
var price: float = 0
var channel := 0
var mask := 0
var _tokens: Array = []
var _offer: Offer = null
var _offerIcon: Node = null
var _discountPrice: float = 0

var btn: TextureButton
var node: Control
var imageIcon: TextureRect
var imageBonus: TextureRect
var labelBonusHint: Label
var labelAmount: TextWithIcon
var btnPrice: TextureRect
var labelPrice: Label
var labelBonusAmount: Label
var redLine: TextureRect
var evtTokenRibbon: TextureRect
var channelDayIcon: TextureRect = null
var imgDiscount: TextureRect = null
var labelOriginalPrice: Label = null


## GuiShopPack.getNodeName: _pnlPack<local id> / _pnlPackIap<iap id>
static func getNodeName(info: PaymentPackageInfo) -> String:
	if info.idIAP != "":
		var s := ""
		for ch in info.idIAP:
			s += ch if ((ch >= "0" and ch <= "9") or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z")) else "_"
		return "_pnlPackIap" + s
	return "_pnlPack" + str(info.idLocalPayment)


static func create(shopType: int, info: PaymentPackageInfo, idx: int, tab = null) -> GuiShopPack:
	var p := GuiShopPack.new()
	p._initBtn()
	p._initData(shopType, info, idx, tab)
	p._initUIWithPackInfo(info)
	p._addEventsToken()
	return p


func _initData(shopType: int, info: PaymentPackageInfo, idx: int, tab) -> void:
	name = getNodeName(info)
	_tab = tab
	_packInfo = info
	packId = info.idLocalPayment
	type = shopType
	index = idx
	amount = info.amount
	price = info.price
	channel = info.channel


func _initBtn() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	btn = TextureButton.new()
	btn.name = "_btnBuyPack"
	btn.texture_normal = ResMgr.getFrame(BTN_FILE.NORMAL)
	if btn.texture_normal:
		btn.size = btn.texture_normal.get_size()
	size = btn.size
	custom_minimum_size = size
	pivot_offset = size * 0.5
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.button_down.connect(func():
		Sound.playSoundEffect(SoundEffects.button_click)
		node.scale = Vector2.ONE * (1 + ZOOM_SCALE))
	btn.button_up.connect(func(): node.scale = Vector2.ONE)
	btn.pressed.connect(onTouchEndEvent)
	add_child(btn)


func _label(text: String, font: Font, fontSize: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = fontSize
	l.label_settings = ls
	return l


## a child centred at the Cocos point p (y up) from the pack centre
func _place(c: Control, p: Vector2) -> void:
	if c is Label:
		c.reset_size()
	c.pivot_offset = c.size * 0.5
	c.position = Vector2(p.x, -p.y) - c.size * 0.5


func _image(file: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = ResMgr.getFrame(file)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if t.texture:
		t.size = t.texture.get_size()
	return t


func _initUIWithPackInfo(info: PaymentPackageInfo) -> void:
	packInfo = info
	var h := btn.size.y
	node = Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = btn.size * 0.5
	btn.add_child(node)
	imageIcon = _image(ShopConstant.getPackIconByType(type, index))
	node.add_child(imageIcon)
	_place(imageIcon, Vector2.ZERO)
	imageIcon.scale = Vector2.ONE * (0.7 if index > 2 else 1.0)
	imageBonus = _image("ui_pannel_title_red.png")
	imageBonus.visible = false
	node.add_child(imageBonus)
	_place(imageBonus, Vector2(0, h * 0.435))
	labelBonusHint = _label(Localization.text("txt_bonus"), Utility.getDefaultFont(), 17)
	labelBonusHint.label_settings.font_color = Color8(250, 208, 219)
	labelBonusHint.label_settings.outline_color = Color8(135, 2, 37)
	labelBonusHint.label_settings.outline_size = 4
	imageBonus.add_child(labelBonusHint)
	labelBonusHint.reset_size()
	labelBonusHint.position = Vector2(imageBonus.size.x * 0.5245, imageBonus.size.y * (1 - 0.5936)) - labelBonusHint.size * 0.5
	var iconFile := "common_small_gold.png" if type == ShopConstant.SHOP_TYPE.SHOP_GOLD else "common_small_diamond.png"
	labelAmount = TextWithIcon.create(MeowUtils.formatNumber(info.amount, 4, true), Utility.getNumberFont(), 40, iconFile)
	labelAmount.setDx(0)
	labelAmount.setColor(Color("#FFFA6E"))
	labelAmount.enableOutline(Color("#781d1d"), 6)
	labelAmount.setIconScale(0.75)
	node.add_child(labelAmount)
	labelAmount.position = Vector2(10, -h * 0.22)
	var maxW := btn.size.x - 20
	if labelAmount.getWidth() > maxW:
		labelAmount.scale = Vector2.ONE * (maxW / labelAmount.getWidth())
	btnPrice = _image("btn_green_3.png")
	node.add_child(btnPrice)
	_place(btnPrice, Vector2(0, -125))
	labelPrice = _label(info.getPriceText(), Utility.getNumberFont(), 30)
	labelPrice.label_settings.outline_color = Color("#284516")
	labelPrice.label_settings.outline_size = 2
	labelPrice.label_settings.shadow_color = Color("#284516")
	labelPrice.label_settings.shadow_offset = Vector2(0, 1)
	node.add_child(labelPrice)
	TextUtils.fitTextWidth(labelPrice, btnPrice.size.x - 20)
	_place(labelPrice, Vector2(0, -115))
	labelBonusAmount = _label("0", Utility.getNumberFont(), 20)
	labelBonusAmount.label_settings.font_color = Color("#781d1d")
	labelBonusAmount.visible = false
	node.add_child(labelBonusAmount)
	_place(labelBonusAmount, Vector2(0, h * 0.295))
	redLine = _image("line_red.png")
	redLine.visible = false
	redLine.modulate.a = 125 / 255.0
	node.add_child(redLine)
	_place(redLine, Vector2(0, h * 0.295))
	evtTokenRibbon = _image("ribbon_payment.png")
	evtTokenRibbon.visible = false
	evtTokenRibbon.clip_contents = true
	node.add_child(evtTokenRibbon)
	_place(evtTokenRibbon, Vector2(0, -60))
	mask = info.mask
	syncState()


func syncState() -> void:
	_checkChannelDay()
	_checkZalopayPromotion()


## the best event-token channel of the day: "x<rate>" tag on the ribbon
func _checkChannelDay() -> void:
	var info = ShopModuleData.getInstance().getChannelDay()
	if info and info["channel"] == _packInfo.channel:
		if channelDayIcon == null:
			channelDayIcon = _image("icon_tag_red.png")
			evtTokenRibbon.add_child(channelDayIcon)
			channelDayIcon.position = Vector2(evtTokenRibbon.size.x * 0.875, evtTokenRibbon.size.y * 0.45) - channelDayIcon.size * 0.5
			var t := _label("x" + str(info["bonus"]), Utility.getDefaultFont(), 27)
			t.label_settings.font_color = Color("#FDFF78")
			t.label_settings.outline_color = Color("#A70C0C")
			t.label_settings.outline_size = 6
			t.rotation_degrees = 60
			channelDayIcon.add_child(t)
			t.reset_size()
			t.pivot_offset = t.size * 0.5
			t.position = Vector2(channelDayIcon.size.x * 0.6, channelDayIcon.size.y * 0.6) - t.size * 0.5
	elif channelDayIcon:
		channelDayIcon.queue_free()
		channelDayIcon = null


## the ZaloPay first-pay / repay discount of this price (level 50+ or reborn)
func _checkZalopayPromotion() -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	if int(me.get("level", 0)) < 50 and int(me.get("levelReborn", 0)) < 1:
		return
	if channel != CHANNEL.ZALOPAY or not SystemModule.isOn("USE_EVENT_ZALOPAY"):
		return
	var sm := ShopModule.getInstance()
	var first: Array = sm.getZaloPayPromoFirstPay()
	var repay: Array = sm.getZaloPayPromoRePay()
	if first.size() > 0:
		for d in first:
			if packInfo.price == float(d["price"]):
				_addDiscount("zalopay_sale_90.png", d["price"], d["discount"])
	elif repay.size() > 0:
		for d in repay:
			if packInfo.price == float(d["price"]):
				_addDiscount("zalopay_sale_50.png", d["price"], d["discount"])


func _addDiscount(filename: String, _oldPrice: float, discountPrice: float) -> void:
	_removeDiscount()
	_discountPrice = discountPrice
	if filename != "":
		imgDiscount = _image(filename)
		imgDiscount.scale = Vector2.ONE * 0.25
		node.add_child(imgDiscount)
		_place(imgDiscount, Vector2(-55, 20))
	labelPrice.text = packInfo.getPriceTextDiscount(discountPrice)
	_place(labelPrice, Vector2(0, -125))
	labelOriginalPrice = _label(packInfo.getPriceText(), Utility.getDefaultFont(), 20)
	labelOriginalPrice.label_settings.font_color = Color("#6E2904")
	node.add_child(labelOriginalPrice)
	TextUtils.fitTextWidth(labelOriginalPrice, btn.size.x - 15)
	_place(labelOriginalPrice, Vector2(0, -125 + labelPrice.size.y * 0.5 + 7))
	var strike := ColorRect.new()
	strike.color = Color.RED
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strike.size = Vector2(labelOriginalPrice.size.x * 0.8, 2)
	strike.position = Vector2(labelOriginalPrice.size.x * 0.1, labelOriginalPrice.size.y * 0.55)
	labelOriginalPrice.add_child(strike)
	if ShopConstant.checkNoOfferShopType(type):
		if imgDiscount:
			imgDiscount.scale = Vector2.ONE * 0.3
	else:
		setBtnFile(BTN_FILE.OFFER)


func _removeDiscount() -> void:
	for n in [imgDiscount, labelOriginalPrice]:
		if n and is_instance_valid(n):
			n.queue_free()
	imgDiscount = null
	labelOriginalPrice = null


## the event tokens a payment of this price gives (x the channel's token rate), on the ribbon
func _addEventsToken() -> void:
	for t in _tokens:
		if is_instance_valid(t):
			t.queue_free()
	_tokens = []
	var tokens: Array = Event15Popup.getListTokenEvent(price)
	var rate := ShopModuleData.getInstance().getTokenRate(_packInfo.channel)
	for tk in tokens:
		var id := int(tk.get("id", 0))
		if id <= 0:
			continue
		var item := ItemCell.create()
		item.setID(id)
		item.setAmount(float(tk.get("amount", 0)) if id == ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN else floorf(float(tk.get("amount", 0)) * rate))
		item.scale = Vector2.ONE * 0.75
		item.setItemTouched(false)
		_tokens.append(item)
		evtTokenRibbon.add_child(item)
	EventUiUtils.layoutHorizontal(_tokens, Vector2(evtTokenRibbon.size.x * 0.5, evtTokenRibbon.size.y * 0.25), 50)
	evtTokenRibbon.visible = tokens.size() > 0


func onTouchEndEvent() -> void:
	node.scale = Vector2.ONE
	var d := ShopModuleData.getInstance()
	d.setCurrentPackPrice(price)
	d.setCurrentPackId(packId)
	d.setCurrentChannel(channel)
	var sm := ShopModule.getInstance()
	match channel:
		CHANNEL.ATM:
			sm.showGuiAtm(price, CHANNEL.ATM)
		CHANNEL.SMS:
			ChooseSimLayer.show_(PopupManager.getParentForPopup(), _packInfo)
		CHANNEL.ZING:
			var zing = sm.getPannelZing()
			if zing:
				zing.focus()
		CHANNEL.ZALOPAY:
			showPopupConfirmZaloPay()
		CHANNEL.CREDIT:
			sm.showGuiCC(price, CHANNEL.CREDIT)
		CHANNEL.BANK_TRANSFER:
			sm.cmdSendVietQRBuyInfo(type, price)
		CHANNEL.MOBILE_MONEY:
			ShopMobileMoneyLayer.show_(price)
		_:
			PopupManager.showPopupUnavailable()  # TODO(GĐ4): IAP / other markets


## "pay <price> for <gold / gems> with ZaloPay?" (above the min price), then the ZaloPay link
func showPopupConfirmZaloPay() -> void:
	var p := price - _discountPrice if _discountPrice > 0 else price
	var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", MeowUtils.formatNumber(p, 9, true)) \
		.replace("@currency@", Localization.text("PAYMENT_CURRENCY_CODE_VN")) \
		.replace("@shopType@", Localization.text(ShopConstant.getShopTypeResource(type)))
	ShopModule.getInstance().showPopupConfirmZLP(message, ShopConstant.getPackIconByType(type, index), func():
		ShopModule.getInstance()._isHaveZaloPay = false
		PaymentQuickPayAPI.payZaloPay(_packInfo, type), price)


## setBonus(bonus %): the struck old amount + the amount with the bonus (+ the VIP payment bonus)
func setBonus(b: float) -> void:
	var vipBonus := VipData.getInstance().getVipBenefitBonusValue(VipConstants.BENEFIT_PAYMENT_BONUS)
	if ShopConstant.checkNoOfferShopType(type) or vipBonus == 0:  # (as the JS: the bonus shows with a VIP bonus only)
		redLine.visible = false
		imageBonus.visible = false
		labelBonusAmount.visible = false
		labelAmount.setString(MeowUtils.formatNumber(amount, 4, true))
		return
	setBonusState(b + vipBonus)


func setBonusState(b: float) -> void:
	bonus = b
	redLine.visible = true
	labelBonusAmount.visible = true
	labelBonusHint.text = Localization.text("txt_bonus") + " " + str(b) + "%"
	labelBonusAmount.text = MeowUtils.formatNumber(floorf(amount), 4, true)
	labelAmount.setString(MeowUtils.formatNumber(floorf(amount + amount * bonus * 0.01), 4, true))
	var h := btn.size.y
	_place(labelBonusAmount, Vector2(0, h * 0.295))
	if redLine.size.x > 0:
		redLine.scale.x = labelBonusAmount.size.x / redLine.size.x


func resetBonus() -> void:
	setBonus(0)


func setCarrier(c: int) -> void:
	_carrier = c


func getPackWidth() -> float:
	return btn.size.x


func getPackHeight() -> float:
	return btn.size.y + (70 if type == ShopConstant.SHOP_TYPE.SHOP_VIP else 20)


func removeOfferIcon() -> void:
	if _offerIcon and is_instance_valid(_offerIcon):
		_offerIcon.queue_free()
	_offerIcon = null


func setOfferIcon(offerID: int) -> void:
	removeOfferIcon()
	_offerIcon = OfferManager.getInstance().createIcon(offerID)
	if _offerIcon:
		btn.add_child(_offerIcon)
		_offerIcon.position = Vector2(btn.size.x * 0.8, btn.size.y * (1 - 0.915))
		_offerIcon.scale = Vector2.ONE * 0.7
		if _offerIcon.has_method(&"setOfferLayerParent"):
			_offerIcon.setOfferLayerParent(ShopModule.getInstance().getShopLayer())


## setOffer(offer): the offer's icon, the offer look; a ZaloPay repay offer's discount on the price
func setOffer(offer: Offer) -> void:
	if ShopConstant.checkNoOfferShopType(type):
		return
	_offer = offer
	if offer == null:
		removeOffer()
		return
	setOfferIcon(offer.getID())
	setBtnFile(BTN_FILE.OFFER)
	if offer.getGroup() == OfferConstant.GROUP.ZALO_PAY and offer.getDiscount() > 0:
		_addDiscount("", _packInfo.price, floorf(_packInfo.price * offer.getDiscount() * 0.01))


func removeOffer() -> void:
	_offer = null
	removeOfferIcon()
	setBonus(0)
	if not ShopConstant.checkNoOfferShopType(type):
		setBtnFile(BTN_FILE.NORMAL)


func hasOffer() -> bool:
	return _offer != null


func resyncOffer() -> void:
	setOffer(_offer)


func setBtnFile(file: String) -> void:
	btn.texture_normal = ResMgr.getFrame(file)


func getPackInfo() -> PaymentPackageInfo:
	return _packInfo
