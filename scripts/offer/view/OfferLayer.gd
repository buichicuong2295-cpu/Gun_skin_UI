## OfferLayer — src/offer/view/root/OfferLayer.js + OfferLayerBase001.js, OfferLayerSpine.js and the popup themes
## (OfferLayer001..008: a banner picture; Spine001..004: a banner spine on the spine layout; OfferZLPPopup — was
## OfferZaloPayPopup — theme 12: the ZLP banner, ZLP pay buttons only, green, the offer's discount): the offer name, its hint,
## the countdown, the main item (amount + icon) over the bonus items (tap = item hint), the bonus percent stamp
## (>= 300 %), the pay buttons (OfferNodePay: one per channel with a pack for the price). The shown pack
## (OfferNodePay.EVENT_UPDATE_PACK) scales the bonus percent and the amounts by its channel's offer rate (setOfferBuff);
## a purchase (ShopModule.EVENT_PAY_SUCCESS_TRACKING) closes the popup. OfferPremiumLayer (themes 19..21) is its own
## class, OfferLayerPaymentChannel (the first pay offer) extends this one.
## The running magic wand (OfferCouponIcon on _nodeCoupon) adds its percent to the gold / gems (setOfferBuff); once
## shown, the wands fly from it to those amounts (first time a session) which count up green (_checkCouponAnim).
## The token row (setTokenBonus, _imgTokenBanner): the gold / gems of the normal pack at the price (an arrow switches
## gold <-> gems: the pay node's shop type) and the event tokens of the price (Event15Utils), by the channel's token rate.
## A channel rate under 1 drops a red arrow down the bonus stamp (back to >= 1: a green one up). A gun skin main item is
## its spine (showOff: idle, two shots, again) with its amount; a tap shows the item tooltip (_imgItemHint, 2 s).
class_name OfferLayer
extends PopupBehavior

const MIN_PERCENT_TO_SHOW_BONUS := 300
const MAX_BONUS_ITEM := 5

## theme -> [layout kind ("base" | "spine"), banner file, spine atlas, spine animation, spine pos (Cocos), spine node
## scale, banner size (spine layout) or Vector2.ZERO]
const THEMES := {
	1: ["spine", "", Res.spine_offer_popup_001_spine_atlas, "animation", Vector2(135, -542), 0.85, Vector2.ZERO],
	2: ["base", "offer_popup_002.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO],
	3: ["base", "offer_popup_003.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO],
	4: ["spine", "", Res.spine_offer_popup_004_spine_atlas, "animation", Vector2(-6, 40), 1.0, Vector2(592, 870)],
	5: ["base", "offer_popup_005.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO],
	6: ["base", "offer_popup_006.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO],
	7: ["base", "offer_popup_007.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO],
	8: ["base", "offer_popup_001.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO],
	10: ["spine", "offer_popup_border.png", Res.spine_onboard_banner_atlas, "idle", Vector2.ZERO, 1.0, Vector2(592, 857)],
	11: ["spine", "", Res.spine_schedule_banner_atlas, "anim", Vector2(0, 0), 1.0, Vector2.ZERO],
	12: ["base", "popup_zlp_2.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO],  # OfferZLPPopup
}

var _offer: Offer = null
var _id := 0
var _exp := -1.0
var _price := 0.0
var _bonusPercentage := 0
var _theme := 0
var _isAuto := true
var _tick := 0.0
var _bonusItems: Array = []
var _mainItem: TextWithIcon = null
var _nodePay: OfferNodePay = null
var _txtHint: CustomRichText = null
var _hintDelegate: ItemHintDelegate = null
var _nameFontSize := 35
var _defaultShopType: int = ShopConstant.SHOP_TYPE.SHOP_GOLD  # OfferLayerBase001.DEFAULT_SHOP_TYPE
var _pack: PaymentPackageInfo = null
var _trackingFromFlow = null
var _couponIcon: OfferCouponIcon = null
var _popupIsShown := false
var _updateTextValueAnimated := false
var _tokens: Array = []  # ItemCell[] in _imgTokenBanner
var _changeRewardPopup = null  # Event33Views.ChangeRewardPopup, made on the first arrow tap
var _exchangeOptions: Array = []  # Event33Data.RewardOption[]
var _exchangeSelectedId := 0
var _isNerf := false
var _tooltipItemId := -1  # _imgItemHint.getTag()
var _tooltipSeq := 0  # stopAllActions: the last show's 2 s hide only


## OfferLayer.create(theme): the premium themes get OfferPremiumLayer, unknown ones the 001 look
static func create(theme: int) -> PopupBehavior:
	if theme in [OfferConstant.THEME.PREMIUM_NEW_1, OfferConstant.THEME.PREMIUM_NEW_2, OfferConstant.THEME.PREMIUM_NEW_3]:
		return OfferPremiumLayer.createTheme(theme)
	var l := OfferLayer.new()
	l._theme = theme if THEMES.has(theme) else 0
	l._build()
	return l


func _build() -> void:
	var cfg: Array = THEMES.get(_theme, ["base", "offer_popup_001.png", "", "", Vector2.ZERO, 1.0, Vector2.ZERO])
	syncAllChild(Res.offer_layer_spine if cfg[0] == "spine" else Res.offer_layer_base_001_ccs)
	_initPopup(200)
	_initCCS(cfg)
	_hintDelegate = ItemHintDelegate.new(self)
	initOfferCoupons()


## the parts placed from the layout's rects (real once in the tree): the spine banner size, the hint, the pay node
func _layoutInTree() -> void:
	var cfg: Array = THEMES.get(_theme, ["base", "", "", "", Vector2.ZERO, 1.0, Vector2.ZERO])
	if cfg[0] == "spine":
		_initSpine(cfg)
	_initHint()
	_initNodePay()


func _initCCS(cfg: Array) -> void:
	# (_imgTitle: the layout already shows title_khuyen_mai.png)
	var banner: Control = ui("_imgBanner")
	if cfg[1] != "":
		var tex := load(GC.marketPath("texture/particular/" + cfg[1])) as Texture2D
		if tex:
			if banner is NinePatchRect:
				(banner as NinePatchRect).texture = tex
			else:
				(banner as TextureRect).texture = tex
	banner.mouse_filter = Control.MOUSE_FILTER_STOP  # swallows touches; a tap hides the item hint
	banner.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed:
			hideHint())
	var txtTime: Label = ui("_txtTime")
	Utility._settings(txtTime).font = Utility.getNumberFont()
	_nameFontSize = Utility._settings(ui("_txtName")).font_size
	if hasUi("_txtNote"):
		(ui("_txtNote") as Label).text = Localization.text("KEY_TXT_OFFER_NOTE")
	(ui("_imgItemHint") as Control).visible = false


## OfferLayerSpine: the banner sized for the theme, its spine on _nodeSpine
func _initSpine(cfg: Array) -> void:
	var root: Control = ui("_layoutRoot")
	var bs: Vector2 = cfg[6]
	if bs != Vector2.ZERO:  # setBannerSize: the layout keeps its centre
		var c := root.position + root.size * 0.5
		root.size = bs
		root.position = c - bs * 0.5
	if hasUi("_txtNote"):
		TextUtils.fitTextWidth(ui("_txtNote"), 400)  # smallerTextWidth
	var node: Control = ui("_nodeSpine")
	if _theme == 11:
		node.position.y -= 50  # y += 50 (Cocos)
		(ui("_imgBonusBg") as TextureRect).texture = ResMgr.getFrame("stamp_red.png")
	if _theme == 10:
		node.get_parent().move_child(node, 0)  # zOrder -1
	node.scale = Vector2.ONE * float(cfg[5])
	var spine := SpineUtils.createFromAtlas(cfg[2])
	if spine:
		spine.get_animation_state().set_animation(cfg[3], true, 0)
		var p: Vector2 = cfg[4]
		spine.position = Vector2(p.x, -p.y)
		node.add_child(spine)


## the hint under the name (rich text, centred, 150 below the name)
func _initHint() -> void:
	var txtName: Label = ui("_txtName")
	var banner: Control = ui("_imgBanner")
	_txtHint = CustomRichText.create(_hintStr(Localization.text("TXT_OFFER_HINT_DEFAULT")), Vector2(RoomUtil.WIN_SIZE.x, 200),
		Utility.getDefaultFont(), 25)
	txtName.get_parent().add_child(_txtHint)
	var nameCenter := txtName.position + txtName.size * 0.5
	_txtHint.position = Vector2(banner.position.x + banner.size.x * 0.5, nameCenter.y + 150) - _txtHint.size * 0.5  # centre 150 under the name


func _hintStr(s: String) -> String:
	return s.replace("<stroke>", OfferConstant.HINT_STROKE).replace("<color>", OfferConstant.HINT_COLOR)


## the pay node where the buy button is (the button hidden)
func _initNodePay() -> void:
	var btn: Control = ui("_btnBuy")
	btn.visible = false
	_nodePay = OfferNodePay.create(_defaultShopType)
	btn.get_parent().add_child(_nodePay)
	_nodePay.position = btn.position + btn.size * 0.5
	_nodePay.setShopType(_defaultShopType)
	_nodePay.setLogCallback(onClickPay)


func onClickPay() -> void:
	OfferManager.getInstance().sendAutoPopupTracking(OfferManager.FEATURE.OFFER, OfferManager.POPUP_ACTION.PopupClickPay,
		str(_id), _pack.channel if _pack else 0, _isAuto, 0, _trackingFromFlow)


func _ready() -> void:
	super()
	OfferNetworkManager.getInstance().addDelegate(self)
	OfferManager.getInstance().setPopup(self)
	addListenerNode()


## addListenerNode: the shown pack, a purchase
func addListenerNode() -> void:
	EventBus.addListenerToNode(self, OfferNodePay.EVENT_UPDATE_PACK, updatePack)
	EventBus.addListenerToNode(self, ShopModule.EVENT_PAY_SUCCESS_TRACKING, onPaySuccessTracking)


func _exit_tree() -> void:
	OfferNetworkManager.getInstance().removeDelegate(self)


## a new OFFER_INFO: the shown offer may be gone
func onOfferInfoResponse(_r) -> void:
	hide_popup()


func setIsAuto(v: bool) -> void:
	_isAuto = v


func setTrackingFromFlow(fromFlow) -> void:
	_trackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null


## setData(offer) once the layer is in the tree (OfferManager.showOffer adds it first)
func setData(offer: Offer) -> void:
	_offer = offer
	if offer == null:
		return
	if _nodePay == null:
		_layoutInTree()
	_bonusPercentage = offer.getBonusPercentage()
	_id = offer.getID()
	setOfferName(offer.getName())
	setHint(offer.getHint())
	_nodePay.setIgnoreChannels(offer.getIgnoreChannels())
	setPrice(offer.getPrice())
	setEXP(offer.getEXP())
	setItems(offer.getItems())
	setBonusPercentage(offer.getBonusPercentage())
	if _theme == OfferConstant.THEME.THEME_REPAY_ZLP:
		_setZLPData(offer)
	if _pack == null and _nodePay.getCurrentPack():  # onEnter
		setPaymentPack(_nodePay.getCurrentPack())
	elif _pack:  # the pay node showed its pack before the items were made
		setOfferBuff(_pack)


func getID() -> int:
	return _id


## OfferZLPPopup.setData: ZLP only, the offer's discount, green buttons, the hint at 40 % of the banner (Cocos y)
func _setZLPData(offer: Offer) -> void:
	_nodePay.setChannel(ShopConstant.CHANNEL.ZLP)
	_nodePay.setDiscount(offer.getDiscount())
	_nodePay.loadBtnsPayFile("btn_green_2.png")
	var parent := _txtHint.get_parent() as Control
	if parent:
		_txtHint.position.y = parent.size.y - (ui("_imgBanner") as Control).size.y * 0.40 - _txtHint.size.y * 0.5


func setOfferName(n: String) -> void:
	var txt: Label = ui("_txtName")
	txt.visible = n != ""
	txt.text = n.to_upper()
	LabelStyle.setFontSize(txt, _nameFontSize)
	TextUtils.fitTextWidth(txt, (ui("_imgBanner") as Control).size.x * 0.87)


func setHint(hint: String) -> void:
	_txtHint.setString(_hintStr(hint))


func setPrice(price: float) -> void:
	_price = price
	setTokenBonus()
	(ui("_txtBuy") as Label).text = MeowUtils.formatNumber(price, 13, true) + " " + Offer.getCurrencyCode() if price > 0 \
		else Localization.text("shop_title_pay_now")
	_nodePay.setPrice(price)


func getPackPrice() -> float:
	return _pack.price if _pack else 0.0


## OfferNodePay.EVENT_UPDATE_PACK {"pack"}
func updatePack(d) -> void:
	if d is Dictionary and d.get("pack") is PaymentPackageInfo:
		setPaymentPack(d["pack"])


func setPaymentPack(pack: PaymentPackageInfo, checkCoupon: bool = true) -> void:
	_pack = pack
	setTokenBonus()
	setOfferBuff(pack)
	if _popupIsShown and checkCoupon:
		_checkCouponAnimations()


## the channel's offer rate on the bonus percent, the main item and the bonus items; the gold / gems also get the
## magic wand's percent
func setOfferBuff(pack: PaymentPackageInfo) -> void:
	if pack == null:
		return
	var channelRate := OfferData.getInstance().getChannelRate(pack.channel)
	var couponPercent := _getCouponPercent()
	setBonusPercentage(ceili(_bonusPercentage * channelRate))
	if _mainItem and _mainItem.has_meta(&"itemId"):
		var itemId: int = _mainItem.get_meta(&"itemId")
		var totalRate := channelRate + couponPercent / 100.0 if _isCouponItem(itemId) else channelRate
		var amount := ceilf(float(_mainItem.get_meta(&"originalAmount")) * totalRate)
		_mainItem.set_meta(&"amountValue", amount)
		var txt := GameUtils.formatTextAmountItem(itemId, amount, 13, true)
		if _mainItem.get_meta(&"isPercent", false):
			txt = "+" + GameUtils.formatTextAmountItem(itemId, amount, 13, false) + "%"
		_mainItem.setString(txt)
	for w: Control in _bonusItems:
		if not is_instance_valid(w) or not w.has_meta(&"itemId"):
			continue
		var txt := w.get_node_or_null("txtAmount") as Label
		if txt == null:
			continue
		var amount := _calcNewBonusItemAmount(w, channelRate, couponPercent)
		w.set_meta(&"amountValue", amount)
		txt.text = GameUtils.formatTextAmountItem(w.get_meta(&"itemId"), amount, 4, true)
		TextUtils.fitTextWidth(txt, w.size.x - 10)
		var ms := txt.get_minimum_size()
		txt.size = ms
		txt.position = Vector2(w.size.x - 10 - ms.x, w.size.y - 20 - ms.y * 0.5)
	if channelRate < 1:  # anim arrow
		if not _isNerf:
			playAnimBonusPercentDown()
	elif _isNerf:
		playAnimBonusPercentUp()


## the green arrow (icon_rank_up_1, scale 1.4) from the stamp's bottom left: up 0.8 of its height, fading out
func playAnimBonusPercentUp() -> void:
	_isNerf = false
	_playAnimBonusArrow("icon_rank_up_1.png", 0.0, 1.0)


## the red arrow (icon_rank_down_1) from the stamp's top left: down 0.8 of its height, fading out
func playAnimBonusPercentDown() -> void:
	_isNerf = true
	_playAnimBonusArrow("icon_rank_down_1.png", 1.0, -1.0)


## the arrow at (-10, startY * height) of _imgBonusBg (Cocos y up), moveBy dir * 0.8 height (0.5 s sine) + fadeOut 0.7 s
func _playAnimBonusArrow(frame: String, startY: float, dir: float) -> void:
	var bg: Control = ui("_imgBonusBg")
	var old := bg.get_node_or_null("arrow")
	if old:
		old.name = "arrow_old"
		old.queue_free()
	var arrow := TextureRect.new()
	arrow.name = "arrow"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.texture = ResMgr.getFrame(frame)
	if arrow.texture:
		arrow.size = arrow.texture.get_size()
	arrow.pivot_offset = arrow.size * 0.5
	arrow.scale = Vector2.ONE * 1.4
	arrow.position = Vector2(-10, bg.size.y * (1 - startY)) - arrow.pivot_offset
	bg.add_child(arrow)
	var t := arrow.create_tween().set_parallel()
	t.tween_property(arrow, "modulate:a", 0.0, 0.7)
	var move := t.tween_property(arrow, "position:y", arrow.position.y - dir * bg.size.y * 0.8, 0.5)
	move.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _calcNewBonusItemAmount(widget: Control, channelRate: float, couponPercent: float = 0.0) -> float:
	var totalRate := channelRate + couponPercent / 100.0 if _isCouponItem(widget.get_meta(&"itemId")) else channelRate
	return floorf(float(widget.get_meta(&"originalAmount")) * totalRate)


static func _isCouponItem(itemId: int) -> bool:
	return OfferConstant.OFFER_COUPON.AFFECTED_ITEM_IDS.has(itemId)


# ──────────────────────── Offer coupon ────────────────────────

## the coupon that runs out first, on _nodeCoupon (the layer without one)
func initOfferCoupons() -> void:
	var coupon := OfferManager.getInstance().getNextExpiringCoupon()
	if coupon == null:
		return
	_couponIcon = OfferCouponIcon.create()
	_couponIcon.setCoupon(coupon)
	var parent: Node = ui("_nodeCoupon") if hasUi("_nodeCoupon") else getRootNode()
	parent.add_child(_couponIcon)


func getCouponIcon() -> OfferCouponIcon:
	return _couponIcon if is_instance_valid(_couponIcon) else null


func _onShowDone() -> void:
	super()
	_popupIsShown = true
	_checkCouponAnimations()


func _checkCouponAnimations() -> void:
	_checkCouponAnim()
	OfferManager.getInstance().setCouponTrailAnimated(true)


## the gold / gem amounts: a wand flies to each, then it counts up green (later: green at once)
func _checkCouponAnim() -> void:
	var percent := _getCouponPercent()
	if percent <= 0:
		if is_instance_valid(_couponIcon):
			_couponIcon.queue_free()
		_couponIcon = null
		return
	if _mainItem and _mainItem.has_meta(&"itemId") and _isCouponItem(_mainItem.get_meta(&"itemId")):
		_animUpdateTxtAmount(_mainItem, float(_mainItem.get_meta(&"amountValue", _mainItem.get_meta(&"originalAmount"))),
			percent, 13)
	for w: Control in _bonusItems:
		if not is_instance_valid(w) or not w.has_meta(&"itemId") or not _isCouponItem(w.get_meta(&"itemId")):
			continue
		var txt := w.get_node_or_null("txtAmount") as Label
		if txt:
			_animUpdateTxtAmount(txt, float(w.get_meta(&"amountValue", w.get_meta(&"originalAmount"))), percent, 4)
	_updateTextValueAnimated = true


func _animUpdateTxtAmount(text: Control, current: float, percent: float, maxChar: int = 4) -> void:
	OfferCouponUtils.animUpdateTxtAmount(self, _couponIcon, text, current, percent, maxChar, _updateTextValueAnimated)


func _getCouponPercent() -> float:
	if not is_instance_valid(_couponIcon):
		return 0.0
	var couponData := _couponIcon.getCouponData()
	if couponData == null or couponData.isExpired():
		return 0.0
	return maxf(0.0, couponData.getPercentValue())


## a purchase: the offer is bought
func onPaySuccessTracking(_d = null) -> void:
	hide_popup()


func setEXP(exp: float) -> void:
	_exp = exp
	(ui("_txtTime") as Label).visible = exp >= 0
	if exp >= 0:
		_updateRemainTime()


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
		var t: Label = ui("_txtTime")
		t.text = TimeUtil.formatCountdownTime(remain)
		TextUtils.fitTextWidth(t, 80)


## items[0] = the main item, the others the bonus row
func setItems(items: Array) -> void:
	if items.is_empty():
		return
	_bonusItems = []
	for i in range(1, items.size()):
		_addBonusItem(items[i])
	_layoutBonusItems()
	_addMainItem(items[0])


## the main item: "<amount>" (or "+<n>%") with its picture, yellow outlined, above the bonus row
func _addMainItem(item: Offer.Item) -> void:
	if item == null:
		return
	var itemId := item.getID()
	var amount := item.getAmount()
	if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.GUN_SKIN) and GunSkin.has(itemId):
		_addGunSkinMainItem(itemId, amount)
		return
	var strAmount := GameUtils.formatTextAmountItem(itemId, amount, 13, true)
	if item.getType() == OfferConstant.ITEM_TYPE.PERCENT:
		strAmount = "+" + GameUtils.formatTextAmountItem(itemId, amount, 13, false) + "%"
	var text := TextWithIcon.create(strAmount, Utility.getNumberFont(), 50, item.getMainImageName())
	var box: Control = ui("_imgItemContainer")
	box.add_child(text)
	var py := 0.80 if not _bonusItems.is_empty() else 0.57
	text.position = Vector2(box.size.x * 0.5, box.size.y * (1 - py))
	text.setColor(Color8(243, 255, 47))
	text.enableOutline(Color8(110, 47, 8), 3)
	text.fitIconHeight()
	text.set_meta(&"itemId", itemId)
	text.set_meta(&"originalAmount", amount)
	text.set_meta(&"isPercent", item.getType() == OfferConstant.ITEM_TYPE.PERCENT)
	_mainItem = text


## _addGunSkinMainItem: with bonus items the item box grows to 310 (the stamp at y 420) and the gun sits at 0.65 of it
## (else 0.5); the gun (showOff) fits 100 wide in a 100 x 100 widget, its amount (40, yellow outlined) left of the widget's
## bottom; the widget centre at (0.5 width + half the amount's width); a tap shows its tooltip
func _addGunSkinMainItem(itemId: int, amount: float) -> void:
	var box: Control = ui("_imgItemContainer")
	var percentY := 0.5
	if not _bonusItems.is_empty():
		box.offset_top = box.offset_bottom - 310  # the bottom stays (anchor (0.5, 0))
		var bg: Control = ui("_imgBonusBg")
		bg.position.y = box.size.y - 420 - bg.pivot_offset.y
		percentY = 0.65
	const ITEM_SIZE := 100.0
	var gunSkinContainer := Control.new()
	gunSkinContainer.name = "_gunSkinContainer"
	gunSkinContainer.size = Vector2(ITEM_SIZE, ITEM_SIZE)
	gunSkinContainer.mouse_filter = Control.MOUSE_FILTER_STOP
	var gunSkin := GunSkin.create(itemId, 0)
	gunSkin.scale = Vector2.ONE * (ITEM_SIZE / gunSkin.getWidth())
	gunSkin.position = gunSkinContainer.size * 0.5  # alignCenter
	_setUpForShop(gunSkin)
	gunSkinContainer.add_child(gunSkin)
	_showOff(gunSkin)
	var txtAmount := Utility.createText(GameUtils.formatTextAmountItem(itemId, amount, 13, true), 40)
	txtAmount.name = "txtAmount"
	Utility.setTextColor(txtAmount, Color8(243, 255, 47))
	Utility.setOutline(txtAmount, Color8(110, 47, 8), 3)
	var ms := txtAmount.get_minimum_size()
	txtAmount.size = ms
	txtAmount.position = Vector2(-ms.x, ITEM_SIZE - ms.y)  # anchor (1, 0) at (0, 0) (Cocos)
	gunSkinContainer.add_child(txtAmount)
	box.add_child(gunSkinContainer)
	var c := Vector2(box.size.x * 0.5 + ms.x * 0.5, box.size.y * percentY)  # the widget's centre (Cocos y up)
	gunSkinContainer.position = Vector2(c.x, box.size.y - c.y) - gunSkinContainer.size * 0.5
	var tipPos := Vector2(c.x + ITEM_SIZE, c.y + 220 + ITEM_SIZE / 2)  # (JS: the box's point, on the layer)
	gunSkinContainer.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			showItemToolTip(itemId, tipPos))


## SpineGunSkin.setUpForShop: the spine upright, 50 under the skin's centre (Cocos (w / 2, h / 2 - 50))
static func _setUpForShop(gunSkin: GunSkin) -> void:
	for c in gunSkin.get_children():
		if c is Node2D:
			c.position = Vector2(0, 50)
			c.rotation = 0


## BaseGunSkin.showOff: idle, 1.5 s, shoot, 0.2 s, shoot, 0.2 s, forever
static func _showOff(gunSkin: GunSkin) -> void:
	var t := gunSkin.create_tween().set_loops()
	t.tween_callback(gunSkin.playAnimIdle)
	t.tween_interval(1.5)
	t.tween_callback(gunSkin.playAnimShoot)
	t.tween_interval(0.2)
	t.tween_callback(gunSkin.playAnimShoot)
	t.tween_interval(0.2)


## showItemToolTip(itemId, pos): the item's name (fit 150), its attributes, its icon (fit 100) in _imgItemHint, its
## bottom centre at pos (Cocos, on the layer); hidden after 2 s; the same item again hides it
func showItemToolTip(itemId: int, pos: Vector2) -> void:
	var item := ItemsManager.getInstance().getItemConfig(itemId)
	if item == null:
		return
	if _tooltipItemId == itemId:
		hideItemTooltip()
		return
	var hint: Control = ui("_imgItemHint")
	var labelName: Label = ui("_labelItemName")
	labelName.text = item.getName()
	TextUtils.fitTextWidth(labelName, 150)
	(ui("_labelDescription") as Label).text = InventoryUtils.getAttributesDescription(item)
	(ui("_imgDayBg") as Control).visible = false
	var img: TextureRect = ui("_imgItem")
	img.texture = ResMgr.getFrame(item.getIcon())
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var root := hint.get_parent() as Control
	hint.position = Vector2(pos.x, root.size.y - pos.y) - hint.pivot_offset
	hint.visible = true
	hint.modulate.a = 1
	hint.scale = Vector2.ONE
	_tooltipItemId = itemId
	RewardActions.scaleIn(hint)
	_tooltipSeq += 1
	var seq := _tooltipSeq
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_instance_valid(self) and _tooltipSeq == seq:
			hideItemTooltip())


func hideItemTooltip() -> void:
	_tooltipItemId = -1
	var hint: Control = ui("_imgItemHint")
	if hint.visible:
		RewardActions.scaleOut(hint, 0.2, 0.0, 0.2, func(): hint.visible = false)


## a bonus item: the box picture (when the item has no box of its own), its icon, the amount bottom-right
func _addBonusItem(item: Offer.Item) -> Control:
	if item == null:
		return null
	var pnl: Control = ui("_pnlBonusItems")
	var w := pnl.size.x / MAX_BONUS_ITEM
	var h := pnl.size.y
	var widget := Control.new()
	widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
	widget.size = Vector2(w, h)
	widget.set_meta(&"itemId", item.getID())
	widget.set_meta(&"originalAmount", item.getAmount())
	pnl.add_child(widget)
	_bonusItems.append(widget)
	var bg: TextureRect = null
	var bgTex := ResMgr.getFrame("box_item.png")
	if bgTex and not item.hasIconBox():
		bg = TextureRect.new()
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.texture = bgTex
		bg.size = bgTex.get_size()
		var s := minf(w / bg.size.x, h / bg.size.y)  # fitMin
		bg.pivot_offset = bg.size * 0.5
		bg.scale = Vector2.ONE * s
		bg.position = Vector2(w, h) * 0.5 - bg.size * 0.5
		widget.add_child(bg)
	var img := TextureRect.new()
	img.texture = ResMgr.getFrame(item.getIcon() if item.getIcon() != "" else item.getImageName())
	if img.texture == null:
		img.texture = ResMgr.getFrame(item.getMainImageName())
	if img.texture:
		img.size = img.texture.get_size()
		img.pivot_offset = img.size * 0.5
		img.position = Vector2(w, h) * 0.5 - img.size * 0.5
		var sc := 0.65
		if bg:
			var target := bg.size * bg.scale.x * 0.65
			sc = minf(target.x / img.size.x, target.y / img.size.y)
		img.scale = Vector2.ONE * sc
	widget.add_child(img)
	var itemId := item.getID()
	img.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			showHint(itemId, img))
	var txt := Utility.createText(GameUtils.formatTextAmountItem(itemId, item.getAmount(), 4), 25)
	txt.name = "txtAmount"
	Utility.setOutline(txt, Color.BLACK, 2)
	widget.add_child(txt)
	var ms := txt.get_minimum_size()
	txt.size = ms
	txt.position = Vector2(w - 10 - ms.x, h - 20 - ms.y * 0.5)  # anchor (1, 0.5) at (w - 10, 20) Cocos
	txt.visible = item.getAmount() != 0
	return widget


## the bonus row centred in the panel (one fifth each), 0.55 up
func _layoutBonusItems() -> void:
	var pnl: Control = ui("_pnlBonusItems")
	var itemW := pnl.size.x / MAX_BONUS_ITEM
	var n := _bonusItems.size()
	var x := pnl.size.x * 0.5 - (n / 2.0 - 0.5) * itemW
	for w: Control in _bonusItems:
		w.position = Vector2(x - w.size.x * 0.5, pnl.size.y * (1 - 0.55) - w.size.y * 0.5)
		x += itemW


func setBonusPercentage(percent: int) -> void:
	var bg: Control = ui("_imgBonusBg")
	if percent < MIN_PERCENT_TO_SHOW_BONUS:
		bg.visible = false
		return
	bg.visible = true
	var title: Label = ui("_txtBonusTitle")
	var pc: Label = ui("_txtBonusPercentage")
	title.visible = true
	pc.visible = true
	title.text = Localization.text("txt_bonus")
	pc.text = "%d%%" % percent
	TextUtils.fitTextWidth(title, bg.size.x - 10)
	TextUtils.fitTextWidth(pc, bg.size.x - 10)


# ──────────────────────── token row (OfferLayerBase001.setTokenBonus) ────────────────────────

const IGNORE_NERF_TOKEN := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN, -1]


## the pack's gold / gems (with the arrow) then the event tokens of the price, centred at 0.6 of the banner, 80 apart
func setTokenBonus() -> void:
	if not hasUi("_imgTokenBanner"):
		return
	for t in _tokens:
		if is_instance_valid(t):
			t.queue_free()
	_tokens = []
	var banner: Control = ui("_imgTokenBanner")
	var price := _pack.price if _pack else _price
	var pack := getPackDiamond() if _defaultShopType == ShopConstant.SHOP_TYPE.SHOP_DIAMOND else getPackGold()
	var tokens: Array = []
	if pack:
		var v := pack.getValue()
		tokens.append({"id": int(v["itemId"]), "amount": float(v["amount"]), "canExchange": true})
	if _pack:
		tokens.append_array(Event15Utils.getListTokenEvent(price, _pack.channel))
	else:
		tokens.append_array(Event15Utils.getListTokenEvent(price))
	var rate := ShopModuleData.getInstance().getTokenRate(_pack.channel) if _pack else 1.0
	var M := Event15Utils.GIFT_BUNDLE_MARKER_ID
	var ignore := IGNORE_NERF_TOKEN + [M.OFFER_1ST, M.EVENT25_MILESTONE]
	for token: Dictionary in tokens:
		var id := int(token["id"])
		var amount: float = token["amount"] if ignore.has(id) else floorf(token["amount"] * rate)
		var item := ItemCell.create()
		var iconScale := Event15Utils.GIFT_BUNDLE_ICON_INNER_SCALE if Event15Utils.isGiftBundleMarker(id) else 0.6
		if token.has("icon"):
			item.setIcon(token["icon"], iconScale, int(token.get("extraId", 0)))
		else:
			item.setID(id)
		Event15Utils.attachBundleOverlayIcon(item, token)
		item.setAmount(floorf(amount))
		item.setAlignVerticalCenter()
		item.setItemTouchCallback(true, func(sender: Control, _type: int):
			showHint(item.getID() if item.getID() else id, sender))
		banner.add_child(item)
		if token.get("canExchange", false):
			_addBtnExchange(item, id)
		_tokens.append(item)
	EventUiUtils.layoutHorizontal(_tokens, Vector2(banner.size.x * 0.5, banner.size.y * 0.6), 80)


## the arrow on the gold / gems: the other currency's pack at the same price (none without both)
func _addBtnExchange(item: ItemCell, selectedId: int) -> void:
	var packGold := getPackGold()
	var packDiamond := getPackDiamond()
	_exchangeOptions = []
	if packGold:
		_exchangeOptions.append(Event33Data.RewardOption.create3(ItemConstants.ITEM_ID.GOLD, packGold.getValueAmount(),
			selectedId == ItemConstants.ITEM_ID.GOLD))
	if packDiamond:
		_exchangeOptions.append(Event33Data.RewardOption.create3(ItemConstants.ITEM_ID.GEM, packDiamond.getValueAmount(),
			selectedId == ItemConstants.ITEM_ID.GEM))
	_exchangeSelectedId = selectedId
	if packGold == null or packDiamond == null:
		return
	CCZOrder.setLocalZOrder(item, 1)
	var btn := TextureButton.new()
	btn.name = "_exchangeBtn"
	btn.texture_normal = ResMgr.getTexture("change_arrow.png")
	if btn.texture_normal:
		btn.size = btn.texture_normal.get_size()
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2(0.625, 0.625)
	item._pnlBackground.add_child(btn)
	EventUiUtils.setPos(btn, Vector2(item._pnlBackground.size.x * 0.3, item._pnlBackground.size.y * 0.7))
	btn.pressed.connect(_onBtnExchangeGiftClicked.bind(item))


func _onBtnExchangeGiftClicked(item: ItemCell) -> void:
	if _changeRewardPopup == null:
		var placeholder: Control = load(Ccs.CCChangeRewardPopup).instantiate()
		placeholder.name = "_changeRewardPopup"
		_rootNode.add_child(placeholder)
		_changeRewardPopup = Event33Views.ChangeRewardPopup.adoptFrom(placeholder)
		_changeRewardPopup.setOnDoneCallback(_onChangeReward)
		_changeRewardPopup.z_index = 100
	for o in _exchangeOptions:
		o.setIsSelected(o.getID() == _exchangeSelectedId)
	var worldPos := GameUtils.getWorldPosition(item)
	var popupSize: Vector2 = _changeRewardPopup.getPopupSize()
	var win := GameUtils.getWinSize(self)
	worldPos.x = clampf(worldPos.x, popupSize.x * 0.5, win.x - popupSize.x * 0.5)
	_changeRewardPopup.setGiftOptions(0, _exchangeOptions)
	EventUiUtils.setPos(_changeRewardPopup, GameUtils.toNodeSpace(_changeRewardPopup.get_parent(), worldPos))
	_changeRewardPopup.show_popup()


## the chosen currency: its pack, the pay node's shop type (kept for the next offers, as DEFAULT_SHOP_TYPE)
func _onChangeReward(_index: int, selectedItemId: int, _optionWidget) -> void:
	_changeRewardPopup.hide_popup()
	var pack: PaymentPackageInfo = null
	if selectedItemId == ItemConstants.ITEM_ID.GEM:
		pack = getPackDiamond()
		_defaultShopType = ShopConstant.SHOP_TYPE.SHOP_DIAMOND
	elif selectedItemId == ItemConstants.ITEM_ID.GOLD:
		pack = getPackGold()
		_defaultShopType = ShopConstant.SHOP_TYPE.SHOP_GOLD
	ShopModuleData.getInstance().setShopType(_defaultShopType)
	_nodePay.setShopType(_defaultShopType)
	if pack:
		setPaymentPack(pack)


## the normal gold / gems pack of the pay node's channel at its price
func getPackGold() -> PaymentPackageInfo:
	return _packOf(ShopModule.getInstance().shopDataGold, ShopConstant.SHOP_TYPE.SHOP_GOLD)


func getPackDiamond() -> PaymentPackageInfo:
	return _packOf(ShopModule.getInstance().shopDataDiamond, ShopConstant.SHOP_TYPE.SHOP_DIAMOND)


func _packOf(shopData: ShopModuleData, shopType: int) -> PaymentPackageInfo:
	if _pack == null or shopData == null:
		return null
	var channel := shopData.getChannelInfo(_pack.channel)
	var pack := channel.getPackWithPrice(_pack.price) if channel else null
	if pack:
		pack.shopType = shopType
	return pack


func showHint(itemId: int, node: CanvasItem) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, 30)


func hideHint() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()


func hide_popup() -> void:
	hideHint()
	super()


func _onClose() -> void:
	OfferManager.getInstance().setPopup(null)
	super()
