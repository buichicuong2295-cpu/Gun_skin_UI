## OfferLayerPaymentChannel — src/offer/view/layer/OfferLayerPaymentChannel.js (layout Res.ccs_offer_Offer1stPopup,
## banner offer_popup_008.png): the first pay offer of one pay channel (OfferFistPayData). "First pay reward", the
## channel's name + logo, the price of its cheapest pack with a gift (else its cheapest pack), the gifts of its packs +
## the pack's gold / gems + the running events' tokens (+ the next Event25 milestone bundle; not the channel's own first
## pay bundle: that is this popup) (a 5-column grid, gun skins first), its hour left. The pay buttons are only that channel's
## (OfferNodePay.setChannel); a purchase on it closes the popup.
## JS setData(channelInfo, remainTime) is setChannelData here (OfferLayer.setData takes an Offer).
class_name OfferLayerPaymentChannel
extends OfferLayer

const BANNER := "offer_popup_008.png"
const NODE_NAME := "FIRST_PAY_OFFER_"

var _channelInfo: PaymentChannelInfo = null


static func createLayer() -> OfferLayerPaymentChannel:
	var l := OfferLayerPaymentChannel.new()
	l.syncAllChild(Res.ccs_offer_Offer1stPopup)
	l._initPopup(200)
	l._initCCS(["base", BANNER, "", "", Vector2.ZERO, 1.0, Vector2.ZERO])
	l._hintDelegate = ItemHintDelegate.new(l)
	l.initOfferCoupons()
	return l


## OfferLayerPaymentChannel.showOffer(channelInfo, remainTime, parent, closeCallback, isAuto, fromFlow): once per
## channel on `parent`, after the shop info of the channel's shop; closeCallback runs once (closed, or nothing opens)
static func showOffer(channelInfo: PaymentChannelInfo, remainTime: float, parent: Node = null,
		closeCallback: Callable = Callable(), isAuto: bool = true, fromFlow = null) -> void:
	var done := [false]
	var complete := func():
		if done[0]:
			return
		done[0] = true
		if closeCallback.is_valid():
			closeCallback.call()
	if channelInfo == null:
		complete.call()
		return
	if parent == null or not is_instance_valid(parent):
		parent = PopupManager.getParentForPopup()
	var nodeName := NODE_NAME + str(channelInfo.channel)
	if parent == null or parent.get_node_or_null(nodeName):
		complete.call()
		return
	var shopType := channelInfo.getShopType() if channelInfo.getShopType() != 0 else ShopConstant.SHOP_TYPE.SHOP_GOLD
	OfferManager.getInstance().requestShopInfo(shopType, func():
		if done[0]:
			return
		if not is_instance_valid(parent) or parent.get_node_or_null(nodeName):
			complete.call()
			return
		var popup := createLayer()
		popup.name = nodeName
		popup.setIsAutoPopup(isAuto)
		popup.setTrackingFromFlow(fromFlow)
		parent.add_child(popup)
		popup.setChannelData(channelInfo, remainTime)  # in the tree: the anchored layout has its real rects
		popup.setCloseCallback(complete)
		popup.setHideCallback(complete)
		popup.show_popup()
		OfferManager.getInstance().sendAutoPopupTracking(OfferManager.FEATURE.OFFER_1ST,
			OfferManager.POPUP_ACTION.PopupView, "0", channelInfo.channel, isAuto, 0, fromFlow))


func setOfferName(n: String) -> void:
	super(n)
	TextUtils.fitTextWidth(ui("_txtName"), 335)


## the default hint (green), 150 under the name, centred on the banner
func _initHint() -> void:
	var str_ := Localization.text("TXT_OFFER_HINT_DEFAULT").replace("<stroke>", "<stroke = 2;#015752>") \
		.replace("<color>", "<color = #49FFB0>")
	var txtName: Label = ui("_txtName")
	var banner: Control = ui("_imgBanner")
	_txtHint = CustomRichText.create(str_, Vector2(RoomUtil.WIN_SIZE.x, 200), Utility.getDefaultFont(), 25)
	txtName.get_parent().add_child(_txtHint)
	var nameCenter := txtName.position + txtName.pivot_offset
	_txtHint.position = Vector2(banner.size.x * 0.5, nameCenter.y + 150) - _txtHint.size * 0.5


func setIsAutoPopup(isAuto: bool = false) -> void:
	_isAuto = isAuto


## setData(channelInfo, remainTime)
func setChannelData(channelInfo: PaymentChannelInfo, remainTime: float) -> void:
	if channelInfo == null:
		return
	if _nodePay == null:
		_layoutInTree()
	_channelInfo = channelInfo
	var channel := channelInfo.channel
	var pack := channelInfo.getMinPriceGiftPack()
	if pack == null:
		pack = channelInfo.getMinPricePack()
	setOfferName(Localization.text("txt_first_pay_reward").to_upper())
	setHint("")
	setPrice(pack.price if pack else 0.0)
	_pack = pack  # before getItems: the pack's gold / gems (setPaymentPack once the items are there)
	setItems(getItems(channelInfo))
	if pack:
		setPaymentPack(pack)
	setEXP(TimeUtil.now() + remainTime)
	setBonusPercentage(100)
	(ui("_txtChannel") as Label).text = Localization.text(ShopConstant.getChannelNameKey(channel))
	Utility.reloadImageTexture(ui("_imgIconChannel"), ShopConstant.channelToLogo(channel))
	if _nodePay:
		_nodePay.setLogCallback(func():
			OfferManager.getInstance().sendAutoPopupTracking(OfferManager.FEATURE.OFFER_1ST,
				OfferManager.POPUP_ACTION.PopupClickPay, "0", channel, _isAuto, 0, _trackingFromFlow)
			OfferManager.getInstance().markOfferFirstPayClickTracking(channel, _isAuto, _trackingFromFlow))
		_nodePay.setChannel(channel)


func getChannelInfo() -> PaymentChannelInfo:
	return _channelInfo


## the channel's gifts, then the pack's gold / gems and the events' tokens (rated by the channel's token rate,
## gold / gems / membership token / the gift bundles not; a bundle shows its own picture), gun skins first
func getItems(channelInfo: PaymentChannelInfo) -> Array:
	var items := []
	for gift in channelInfo.getListGifts():
		if gift:
			var item := Offer.Item.new()
			item.setID(gift.getItemID())
			item.setAmount(gift.amount)
			items.append(item)
	var price := _pack.price if _pack else _price
	var rate := ShopModuleData.getInstance().getTokenRate(_pack.channel) if _pack else 1.0
	var ignoreNerfToken := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN, -1,
		Event15Utils.GIFT_BUNDLE_MARKER_ID.OFFER_1ST, Event15Utils.GIFT_BUNDLE_MARKER_ID.EVENT25_MILESTONE]
	var tokens := []
	if _pack:
		var v := _pack.getValue()
		tokens.append({"id": v["itemId"], "amount": v["amount"], "data": v})
	# excludeFirstPayGift: this is the Offer 1st popup -- its first pay gift again in the token row is redundant
	tokens.append_array(Event15Utils.getListTokenEvent(price, _pack.channel if _pack else 0, {"excludeFirstPayGift": true}))
	for token: Dictionary in tokens:
		var item := Offer.Item.new()
		var id: int = token["id"]
		item.setID(id)
		if str(token.get("icon", "")) != "":
			item.setIcon(token["icon"])
			item.setID(int(token.get("extraId", id)))
		item.setAmount(token["amount"] if ignoreNerfToken.has(id) else floorf(token["amount"] * rate))
		if token.has("data"):
			item.set_meta(&"bonusData", token["data"])
		items.append(item)
	var im := ItemsManager.getInstance()
	var isSkin := func(it): return 1 if im.checkItemCategory(it.getID(), ItemConstants.CATEGORY.GUN_SKIN) else 0
	items.sort_custom(func(a, b): return isSkin.call(a) > isSkin.call(b))
	return items


## all the items in the bonus grid (no main item)
func setItems(items: Array) -> void:
	if items.is_empty():
		return
	_bonusItems = []
	for item: Offer.Item in items:
		var widget := _addBonusItem(item)
		if widget and item.has_meta(&"bonusData"):
			widget.set_meta(&"bonusData", item.get_meta(&"bonusData"))
	_layoutBonusItems()


## the pack's gold / gems keep their amount with the channel bonus (original + bonus) + the magic wand's percent of
## the original; the others as OfferLayer. (The JS adds the coupon bonus into the data each time: not repeated here.)
func _calcNewBonusItemAmount(widget: Control, channelRate: float, couponPercent: float = 0.0) -> float:
	var data = widget.get_meta(&"bonusData") if widget.has_meta(&"bonusData") else null
	if not (data is Dictionary) or not float(data.get("originalAmount", 0)):
		return super(widget, channelRate, couponPercent)
	var originalAmount := float(data["originalAmount"])
	return originalAmount + floorf(originalAmount * couponPercent / 100.0) + float(data.get("bonusAmount", 0))


## 5 columns, 90 x 85 apart, scale 0.9, centred in the panel
func _layoutBonusItems() -> void:
	var pnl: Control = ui("_pnlBonusItems")
	for w: Control in _bonusItems:
		w.pivot_offset = w.size * 0.5
		w.scale = Vector2.ONE * 0.9
	EventUiUtils.layoutGrid(_bonusItems, pnl.size * 0.5, 90, 85, 5)


## a purchase on this channel closes the popup
func onPaySuccessTracking(d = null) -> void:
	if _channelInfo == null or not (d is Dictionary):
		return
	if int(d.get("channel", -1)) == _channelInfo.channel:
		hide_popup()
