## OfferPremiumLayer — src/offer/view/layer/OfferPremiumLayer.js + OfferPremiumLayer1.js (themes PREMIUM_NEW_1..3,
## layout offer_premium_layer_1_ccs): the two offers of an OfferPremium side by side, each with its main item, its
## bonus items (3 per row), its bonus percent stamp and its buy button (the offer's price); one countdown, the name.
## The running magic wand (OfferCouponIcon on each panel's _nodeCoupon) adds its percent to the gold / gems of both
## offers; once shown, the wands fly to them (OfferLayer's _checkCouponAnim, per panel).
## The payment channels (OfferChannelPanel at the banner's bottom): the selected channel gives each panel its pack (the
## cheapest of that channel for the offer's price: the buy button's channel logo and price, its token row, the channel's
## offer rate on the bonus percent), a buy pays it.
## The pack's gold / gems on each token row carry the change arrow (both shops having a pack of the channel at the
## price): the other currency becomes that offer's shop type (offer.__shopType) and the channel maps the panels again.
class_name OfferPremiumLayer
extends PopupBehavior

## theme -> [banner, time frame, name colour or null, time / panel 1 / panel 2 percent positions or null, name y]
const THEMES := {
	19: ["offer_popup_014.png", "offer_premium_frame_time_1vs3.png", null, null, null, null, -1.0],
	20: ["offer_popup_015.png", "offer_premium_frame_time_2.png", "#C8EC58", Vector2(0.5, 0.8124), Vector2(0.2465, 0.54),
		Vector2(0.6923, 0.54), 0.91],
	21: ["offer_popup_016.png", "offer_premium_frame_time_1vs3.png", "#FFC613", Vector2(0.5, 0.8187), Vector2(0.2465, 0.52),
		Vector2(0.6923, 0.52), 0.9195],
}

var _theme := 21
var _offer: Offer.Premium = null
var _offers: Array = []
var _panels: Array = []
var _exp := -1.0
var _tick := 0.0
var _isAuto := true
var _hintDelegate: ItemHintDelegate = null
var _popupIsShown := false
var _updateTextValueAnimated := false
var _channelPanel: OfferChannelPanel = null
var _channelID := -1
var _offerShopTypes := {}  # Offer -> shop type (JS offer.__shopType)
var _changeRewardPopup = null  # Event33Views.ChangeRewardPopup, made on the first arrow tap
var _exchangePanel: Control = null  # the panel whose arrow opened the popup (JS item.index -> getTokenWidget)


static func createTheme(theme: int) -> OfferPremiumLayer:
	var l := OfferPremiumLayer.new()
	l._theme = theme if THEMES.has(theme) else 21
	l._build()
	return l


func _build() -> void:
	syncAllChild(Res.offer_premium_layer_1_ccs)
	_initPopup(200)
	var cfg: Array = THEMES[_theme]
	var banner: TextureRect = ui("_imgBanner")
	var tex := load(GC.marketPath("texture/particular/" + cfg[0])) as Texture2D
	if tex:
		banner.texture = tex
	banner.mouse_filter = Control.MOUSE_FILTER_STOP
	banner.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed:
			_hintDelegate.hideItemHint())
	Utility._settings(ui("_txtTime")).font = Utility.getNumberFont()
	if hasUi("_txtNote"):
		(ui("_txtNote") as Label).text = Localization.text("KEY_TXT_OFFER_NOTE")
	(ui("_imgItemHint") as Control).visible = false
	_panels = [banner.get_node("_panelOffer1"), banner.get_node("_panelOffer2")]
	for p: Control in _panels:
		(p.get_node("_btnBuy/_iconChannel") as Control).visible = false  # shown once a channel gives the pack
		var btn: BaseButton = p.get_node("_btnBuy")
		btn.pressed.connect(_onBuy.bind(p))
	_hintDelegate = ItemHintDelegate.new(self)
	# _initPaymentChannel: at (0.5, 0.05) of the banner (Cocos y up), the default channel selected in the tree
	_channelPanel = OfferChannelPanel.create()
	_channelPanel.setDelegate(self)
	banner.add_child(_channelPanel)
	_channelPanel.position = Vector2(banner.size.x * 0.5, banner.size.y * (1 - 0.05))
	initOfferCoupons()


## the theme's time frame, name colour and the places (percent of the banner, Cocos y up)
func _adjust(cfg: Array) -> void:
	var imgTime: TextureRect = ui("_imgTime")
	Utility.reloadImageTexture(imgTime, cfg[1])
	var banner: Control = ui("_imgBanner")
	var txtName: Label = ui("_txtName")
	if cfg[2] != null:
		Utility.setTextColor(txtName, Color(cfg[2]))
	if _theme == 21:
		Utility.setOutline(txtName, Color.TRANSPARENT, 0)  # disableEffect
		TextUtils.fitTextWidth(txtName, 315)
	var place := func(n: Control, pp: Vector2) -> void:
		# setPositionPercent places the anchor point (= the layout's pivot; _imgTime's is its bottom centre)
		n.position = Vector2(banner.size.x * pp.x, banner.size.y * (1 - pp.y)) - n.pivot_offset
	if cfg[3] != null:
		place.call(imgTime, cfg[3])
		place.call(_panels[0], cfg[4])
		place.call(_panels[1], cfg[5])
	if float(cfg[6]) > 0:
		place.call(txtName, Vector2(0.5, cfg[6]))


func _ready() -> void:
	super()
	OfferNetworkManager.getInstance().addDelegate(self)
	OfferManager.getInstance().setPopup(self)


func _exit_tree() -> void:
	OfferNetworkManager.getInstance().removeDelegate(self)


func onOfferInfoResponse(_r) -> void:
	hide_popup()


func setIsAuto(v: bool) -> void:
	_isAuto = v


func getPackPrice() -> float:
	return _offers[0].getPrice() if not _offers.is_empty() else 0.0


## setData(OfferPremium): its first two offers in the two panels
func setData(offer: Offer) -> void:
	if not offer is Offer.Premium:
		return
	_offer = offer
	_adjust(THEMES[_theme])  # in the tree: the layout's rects are real
	_offers = _offer.getOffers()
	if _offers.size() < 2:
		return
	var txtName: Label = ui("_txtName")
	txtName.text = _offers[0].getName().to_upper()
	txtName.visible = txtName.text != ""
	if _theme == 21:
		TextUtils.fitTextWidth(txtName, 315)
	for i in 2:
		_fillPanel(_panels[i], _offers[i])
		_applyCoupon(_panels[i])
	_channelPanel.position = Vector2((ui("_imgBanner") as Control).size.x * 0.5, (ui("_imgBanner") as Control).size.y * (1 - 0.05))
	if _channelID >= 0:
		setPayChannel(_channelID)
	_exp = _offers[0].getEXP()
	(ui("_txtTime") as Label).visible = _exp >= 0
	_updateRemainTime()


func _fillPanel(panel: Control, offer: Offer) -> void:
	var box: Control = panel.get_node("_imgItemContainer")
	var items := offer.getItems()
	if not items.is_empty():
		_addMainItem(box, items[0])
	var pnl: Control = box.get_node("_imgRewardsBg/_pnlBonusItems")
	var cells := []
	for i in range(1, items.size()):
		var it: Offer.Item = items[i]
		var cell := ItemCell.create()
		cell.setID(it.getID())
		cell.setAmount(ceilf(it.getAmount()))
		pnl.add_child(cell)
		cell.setItemSize(Vector2(55, 55))
		cell.set_meta(&"originalAmount", ceilf(it.getAmount()))
		var itemId := it.getID()
		var img := cell.getImgItem()
		img.mouse_filter = Control.MOUSE_FILTER_STOP
		img.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed:
				_hintDelegate.showItemHintAtNode(itemId, 5, img, 30))
		cells.append(cell)
	# layoutGrid: 3 per row, 60 x 65 apart, centred at (0.5, 0.45) of the panel (Cocos y up)
	var n := cells.size()
	var rows := ceili(n / 3.0)
	var center := Vector2(pnl.size.x * 0.5, pnl.size.y * (1 - 0.45))
	for i in n:
		var r := i / 3
		var inRow := mini(3, n - r * 3)
		var c := i % 3
		cells[i].position = center + Vector2((c - (inRow - 1) * 0.5) * 60, (r - (rows - 1) * 0.5) * 65)
	_setBonusPercentage(box, offer.getBonusPercentage())
	_setTokenBonus(box, offer, (panel.get_meta(&"pack") if panel.has_meta(&"pack") else null))
	var txtBuy: Label = panel.get_node("_btnBuy/_txtBuy")
	var symbol := str(GC.MARKET.get("currencySymbol", Offer.getCurrencyCode()))
	txtBuy.text = MeowUtils.formatNumber(offer.getPrice(), 9, true) + " " + symbol  # pack.getPriceText()
	TextUtils.fitTextWidth(txtBuy, (panel.get_node("_btnBuy") as Control).size.x * 0.8)


## the main item: amount + picture (33), 0.81 up the item box
func _addMainItem(box: Control, item: Offer.Item) -> void:
	var itemId := item.getID()
	var strAmount := GameUtils.formatTextAmountItem(itemId, item.getAmount(), 13, true)
	if item.getType() == OfferConstant.ITEM_TYPE.PERCENT:
		strAmount = "+" + GameUtils.formatTextAmountItem(itemId, item.getAmount(), 13, false) + "%"
	var text := TextWithIcon.create(strAmount, Utility.getNumberFont(), 33, item.getMainImageName())
	text.name = "_mainItem"
	box.add_child(text)
	text.position = Vector2(box.size.x * 0.5, box.size.y * (1 - 0.81))
	text.setColor(Color8(243, 255, 47))
	text.enableOutline(Color8(110, 47, 8), 3)
	text.fitIconHeight()
	text.set_meta(&"itemId", itemId)
	text.set_meta(&"originalAmount", item.getAmount())
	text.set_meta(&"isPercent", item.getType() == OfferConstant.ITEM_TYPE.PERCENT)


## setTokenBonus(panelOffer): the gold / gems of the pack a buy pays (as _onBuy) and the event tokens of its price, by
## its channel's token rate, in the panel's _imgTokenBanner: 4 per row, cells fitting a quarter of its width / half its
## height, centred at (0.5, 0.45)
func _setTokenBonus(box: Control, offer: Offer, pack: PaymentPackageInfo = null) -> void:
	var banner := box.get_node_or_null("_imgTokenBanner") as Control
	if banner == null:
		return
	for c in banner.get_children():
		if c is ItemCell:
			c.queue_free()
	if pack == null:  # no channel yet: the pack a buy would pay
		pack = ShopModule.getInstance().getMinPackForPrice(_shopTypeOf(offer), offer.getPrice())
	var tokens: Array = []
	if pack:
		var v := pack.getValue()
		tokens.append({"id": int(v["itemId"]), "amount": float(v["amount"]), "canExchange": bool(v.get("canExchange", false))})
		tokens.append_array(Event15Utils.getListTokenEvent(pack.price, pack.channel))
	else:
		tokens.append_array(Event15Utils.getListTokenEvent(offer.getPrice()))
	var rate := ShopModuleData.getInstance().getTokenRate(pack.channel) if pack else 1.0
	var M := Event15Utils.GIFT_BUNDLE_MARKER_ID
	var ignore := OfferLayer.IGNORE_NERF_TOKEN + [M.OFFER_1ST, M.EVENT25_MILESTONE]
	const MAX_COL := 4
	var cellSize := minf(banner.size.x * 0.92 / MAX_COL, banner.size.y * 0.92 / 2)
	var cells: Array = []
	for token: Dictionary in tokens:
		var id := int(token["id"])
		var amount: float = token["amount"] if ignore.has(id) else token["amount"] * rate
		var cell := ItemCell.create()
		if token.has("icon"):
			cell.setIcon(token["icon"], 0.5, int(token.get("extraId", 0)))
		else:
			cell.setID(id)
		cell.setAmount(ceilf(amount))
		banner.add_child(cell)
		cell.setItemSize(Vector2(cellSize, cellSize))
		Event15Utils.attachBundleOverlayIcon(cell, token)
		if token.get("canExchange", false) and pack:
			_addBtnExchange(cell, box.get_parent(), pack, id)
		var img := cell.getImgItem()
		img.mouse_filter = Control.MOUSE_FILTER_STOP
		img.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed:
				_hintDelegate.showItemHintAtNode(id, 5, img, 30))
		cells.append(cell)
	EventUiUtils.layoutGrid(cells, Vector2(banner.size.x * 0.5, banner.size.y * 0.45), cellSize + 8, cellSize + 10, MAX_COL)


func _setBonusPercentage(box: Control, percent: int) -> void:
	var bg: Control = box.get_node("_imgBonusBg")
	if percent < OfferLayer.MIN_PERCENT_TO_SHOW_BONUS:
		bg.visible = false
		return
	bg.visible = true
	var title: Label = bg.get_node("_txtBonusTitle")
	var pc: Label = bg.get_node("_txtBonusPercentage")
	title.text = Localization.text("txt_bonus")
	pc.text = "%d%%" % percent
	TextUtils.fitTextWidth(title, bg.size.x - 10)
	TextUtils.fitTextWidth(pc, bg.size.x - 10)


## setPayChannel(channel), from the channel panel: each panel's pack on that channel (mapOfferWithBtn), its channel logo,
## price text (_updateTextPrice), token row and the channel's offer rate on its bonus percent (setOfferBuff)
func setPayChannel(channel: int) -> void:
	_channelID = channel
	if _offers.size() < 2:
		return
	for i in 2:
		var panel: Control = _panels[i]
		var offer: Offer = _offers[i]
		var shop := ShopModule.getInstance().getCacheShopData(_shopTypeOf(offer))
		var info := shop.getChannelInfo(channel) if shop else null
		if info == null:
			continue
		var pack := info.getMinPackForPrice(offer.getPrice())
		panel.set_meta(&"pack", pack)
		var icon: TextureRect = panel.get_node("_btnBuy/_iconChannel")
		var logo := ResMgr.getFrame(ShopConstant.channelToLogo(channel))
		if logo:
			icon.texture = logo  # reloadImageTextureWithOldSize: the layout's rect stays
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.visible = logo != null
		if pack:
			var txtBuy: Label = panel.get_node("_btnBuy/_txtBuy")
			txtBuy.text = pack.getPriceText()
			TextUtils.fitTextWidth(txtBuy, (panel.get_node("_btnBuy") as Control).size.x * 0.8)
		var box: Control = panel.get_node("_imgItemContainer")
		_setTokenBonus(box, offer, pack)
		_setBonusPercentage(box, ceili(offer.getBonusPercentage() * OfferData.getInstance().getChannelRate(channel)))


## the shop of the offer's main item (gems -> the gem shop, else gold), or the currency chosen on its token row
func _shopTypeOf(offer: Offer) -> int:
	if _offerShopTypes.has(offer):
		return _offerShopTypes[offer]
	var main := offer.getMainItem()
	return ShopConstant.SHOP_TYPE.SHOP_DIAMOND if main and main.getID() == ShopConstant.SHOP_TYPE.SHOP_DIAMOND \
		else ShopConstant.SHOP_TYPE.SHOP_GOLD


# ──────────────────────── gold <-> gem exchange (OfferLayerBase001.addBtnExchange) ────────────────────────

## the gold / gem pack of the pack's channel at its price (getPackGold / getPackDiamond)
static func _exchangePack(shopData: ShopModuleData, shopType: int, pack: PaymentPackageInfo) -> PaymentPackageInfo:
	if pack == null or shopData == null:
		return null
	var channel := shopData.getChannelInfo(pack.channel)
	var p := channel.getPackWithPrice(pack.price) if channel else null
	if p:
		p.shopType = shopType
	return p


## the arrow (change_arrow, scale 0.525) at (0.3, 1.25) of the cell's background; hidden without both packs
func _addBtnExchange(cell: ItemCell, panel: Control, pack: PaymentPackageInfo, selectedId: int) -> void:
	var sm := ShopModule.getInstance()
	var packGold := _exchangePack(sm.shopDataGold, ShopConstant.SHOP_TYPE.SHOP_GOLD, pack)
	var packDiamond := _exchangePack(sm.shopDataDiamond, ShopConstant.SHOP_TYPE.SHOP_DIAMOND, pack)
	var options := []
	if packGold:
		options.append(Event33Data.RewardOption.create3(ItemConstants.ITEM_ID.GOLD, packGold.getValueAmount(),
			selectedId == ItemConstants.ITEM_ID.GOLD))
	if packDiamond:
		options.append(Event33Data.RewardOption.create3(ItemConstants.ITEM_ID.GEM, packDiamond.getValueAmount(),
			selectedId == ItemConstants.ITEM_ID.GEM))
	CCZOrder.setLocalZOrder(cell, 1)
	var btn := TextureButton.new()
	btn.name = "_exchangeBtn"
	btn.texture_normal = ResMgr.getTexture("change_arrow.png")
	if btn.texture_normal:
		btn.size = btn.texture_normal.get_size()
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2.ONE * 0.525
	cell._pnlBackground.add_child(btn)
	EventUiUtils.setPos(btn, Vector2(cell._pnlBackground.size.x * 0.3, cell._pnlBackground.size.y * 1.25))
	btn.visible = packGold != null and packDiamond != null
	btn.pressed.connect(onBtnExchangeGiftClicked.bind(cell, panel, options))


## onBtnExchangeGiftClicked: the options popup over the cell, kept inside the screen
func onBtnExchangeGiftClicked(cell: ItemCell, panel: Control, options: Array) -> void:
	if _changeRewardPopup == null:
		var placeholder: Control = load(Ccs.CCChangeRewardPopup).instantiate()
		placeholder.name = "_changeRewardPopup"
		_rootNode.add_child(placeholder)
		_changeRewardPopup = Event33Views.ChangeRewardPopup.adoptFrom(placeholder)
		_changeRewardPopup.setOnDoneCallback(_onChangeReward)
		_changeRewardPopup.z_index = 100
	_exchangePanel = panel
	var worldPos := GameUtils.getWorldPosition(cell)
	var popupSize: Vector2 = _changeRewardPopup.getPopupSize()
	var win := GameUtils.getWinSize(self)
	worldPos.x = clampf(worldPos.x, popupSize.x * 0.5, win.x - popupSize.x * 0.5)
	_changeRewardPopup.setGiftOptions(_panels.find(panel), options)
	EventUiUtils.setPos(_changeRewardPopup, GameUtils.toNodeSpace(_changeRewardPopup.get_parent(), worldPos))
	_changeRewardPopup.show_popup()


## _onChangeReward: the chosen currency is the offer's shop type, the channel maps both panels again
func _onChangeReward(_index: int, selectedItemId: int, _optionWidget) -> void:
	_changeRewardPopup.hide_popup()
	var i := _panels.find(_exchangePanel)
	if i < 0 or i >= _offers.size():
		return
	var offer: Offer = _offers[i]
	_offerShopTypes[offer] = selectedItemId  # ITEM_ID.GOLD / GEM = SHOP_TYPE.SHOP_GOLD / SHOP_DIAMOND
	if _channelID >= 0:
		setPayChannel(_channelID)
	else:
		_setTokenBonus(_exchangePanel.get_node("_imgItemContainer"), offer, null)


## the panel's pack (the selected channel's; without one the cheapest of the shop's default channel); ZLP asks first
## (ShopModule.showPopupConfirmBuy). No shop data: the gold shop at the price.
func _onBuy(panel: Control) -> void:
	var i := _panels.find(panel)
	var offer: Offer = _offers[i] if i >= 0 and i < _offers.size() else null
	if offer == null:
		return
	var shopType := _shopTypeOf(offer)
	var pack: PaymentPackageInfo = (panel.get_meta(&"pack") if panel.has_meta(&"pack") else null)
	if pack == null:
		pack = ShopModule.getInstance().getMinPackForPrice(shopType, offer.getPrice())
	if pack == null:
		ShopModule.getInstance().openShop(shopType, 0, offer.getPrice())
		return
	OfferManager.getInstance().sendAutoPopupTracking(OfferManager.FEATURE.OFFER, OfferManager.POPUP_ACTION.PopupClickPay,
		str(offer.getID()), pack.channel, _isAuto, 0, null)
	ShopModule.getInstance().showPopupConfirmBuy(self, pack, pack.channel)


# ──────────────────────── Offer coupon ────────────────────────

## addOfferCouponToPanel on both panels
func initOfferCoupons() -> void:
	var coupon := OfferManager.getInstance().getNextExpiringCoupon()
	if coupon == null:
		return
	for p: Control in _panels:
		var nodeCoupon := p.get_node_or_null("_nodeCoupon")
		if nodeCoupon == null:
			continue
		var icon := OfferCouponIcon.create()
		icon.setCoupon(coupon)
		icon.name = "_couponIcon"
		nodeCoupon.add_child(icon)


func getCouponIcon(panel: Control) -> OfferCouponIcon:
	return panel.get_node_or_null("_nodeCoupon/_couponIcon") as OfferCouponIcon


func _getCouponPercent(panel: Control) -> float:
	var icon := getCouponIcon(panel)
	if icon == null or icon.is_queued_for_deletion():
		return 0.0
	var data := icon.getCouponData()
	if data == null or data.isExpired():
		return 0.0
	return maxf(0.0, data.getPercentValue())


## the panel's gold / gem amounts (the main item, the bonus cells) with the coupon (setOfferBuff, channel rate 1)
func _couponTexts(panel: Control) -> Array:
	var out := []  # [text control, amount, maxChar]
	var box: Control = panel.get_node("_imgItemContainer")
	var main := box.get_node_or_null("_mainItem") as TextWithIcon
	if main and not main.get_meta(&"isPercent", false) and OfferLayer._isCouponItem(main.get_meta(&"itemId", 0)):
		out.append([main, float(main.get_meta(&"amountValue", main.get_meta(&"originalAmount"))), 13])
	for cell in box.get_node("_imgRewardsBg/_pnlBonusItems").get_children():
		if cell is ItemCell and OfferLayer._isCouponItem(cell.getID()) and cell.getTxtAmount():
			out.append([cell.getTxtAmount(), float(cell.get_meta(&"amountValue", cell.getAmount())), cell.getMaxChar()])
	return out


func _applyCoupon(panel: Control) -> void:
	var percent := _getCouponPercent(panel)
	if percent <= 0:
		return
	var box: Control = panel.get_node("_imgItemContainer")
	var main := box.get_node_or_null("_mainItem") as TextWithIcon
	if main and not main.get_meta(&"isPercent", false) and OfferLayer._isCouponItem(main.get_meta(&"itemId", 0)):
		var amount := ceilf(float(main.get_meta(&"originalAmount")) * (1 + percent / 100.0))
		main.set_meta(&"amountValue", amount)
		main.setString(GameUtils.formatTextAmountItem(main.get_meta(&"itemId"), amount, 13, true))
	for cell in box.get_node("_imgRewardsBg/_pnlBonusItems").get_children():
		if cell is ItemCell and OfferLayer._isCouponItem(cell.getID()):
			var amount := floorf(float(cell.get_meta(&"originalAmount", cell.getAmount())) * (1 + percent / 100.0))
			cell.set_meta(&"amountValue", amount)
			cell.setAmount(amount)


func _onShowDone() -> void:
	super()
	_popupIsShown = true
	_checkCouponAnimations()


## both panels, then the trail is done for the session
func _checkCouponAnimations() -> void:
	var animated := _updateTextValueAnimated
	for p: Control in _panels:
		_updateTextValueAnimated = animated
		_checkCouponAnim(p)
	OfferManager.getInstance().setCouponTrailAnimated(true)


func _checkCouponAnim(panel: Control) -> void:
	var percent := _getCouponPercent(panel)
	var icon := getCouponIcon(panel)
	if percent <= 0:
		if icon:
			icon.queue_free()
		return
	for e: Array in _couponTexts(panel):
		OfferCouponUtils.animUpdateTxtAmount(self, icon, e[0], e[1], percent, e[2], _updateTextValueAnimated)
	_updateTextValueAnimated = true


func _process(dt: float) -> void:
	_tick += dt
	if _tick >= 0.5:
		_tick = 0
		_updateRemainTime()


func _updateRemainTime() -> void:
	if _exp < 0:
		return
	var remain := _exp - Time.get_unix_time_from_system()
	if remain <= 0:
		if visible and not _isHiding:
			hide_popup()
	else:
		(ui("_txtTime") as Label).text = TimeUtil.formatCountdownTime(remain)


func hide_popup() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()
	super()


func _onClose() -> void:
	OfferManager.getInstance().setPopup(null)
	super()
