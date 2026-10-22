## OfferNodePay — src/offer/view/root/OfferNodePay.js (OfferNodePay + OfferButtonPay, layouts Res.offer_node_pay /
## Res.offer_button_pay): the pay buttons of an offer / event pack. One button per payment channel of the shop
## (ShopModule.getCacheShopData(shopType)) that has a pack for the price, the cheapest such pack (channel logo + its
## price, the old price struck out on a discount), paged with prev / next (NodePayBehavior). Switching or laying out
## dispatches EVENT_UPDATE_PACK {"pack": PaymentPackageInfo}. A tap pays the pack on its channel
## (PaymentQuickPayAPI.onPay; ZaloPay asks ShopModule.showPopupConfirmZLP first).
## Port only: with no shop data yet (no channel has a pack) one button shows the price and opens the gold shop at it
## (ShopModule.openShop), so a caller that did not ask the shop info (Event25) still sells.
## TODO(GĐ3): LogUtils.logPaymentAction(OFFER, CLICK) in OfferButtonPay.onPay (logging is not ported).
class_name OfferNodePay
extends NodePayBehavior

const EVENT_UPDATE_PACK := "OFFER_UPDATE_PACK"
const TIME_ACTION := 0.3
const BUTTON_WIDTH := 420.0  # OfferButtonPay.WIDTH

var _shopType: int = ShopConstant.SHOP_TYPE.SHOP_GOLD
var _shopModuleData: ShopModuleData = null
var _price := 0.0
var _channel := -1
var _discount := 0
var _ignoreChannels: Array = []
var _parentNode: Node = null
var _logCallback: Callable = Callable()
var _btnsFile := ""


## OfferNodePay.create(shopType): zero-size node, origin = the button centre
static func create(shopType: int = ShopConstant.SHOP_TYPE.SHOP_GOLD) -> OfferNodePay:
	var n := OfferNodePay.new()
	n.name = "_nodePay"
	n.syncAllChild(Res.offer_node_pay)
	n.size = Vector2.ZERO
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(n._rootNode)
	n._bindNodePay()
	n._shopType = shopType if shopType != 0 else ShopConstant.SHOP_TYPE.SHOP_GOLD
	n._shopModuleData = ShopModule.getInstance().getCacheShopData(n._shopType)
	n._updateBtnState()
	return n


func _getButtonWidth() -> float: return BUTTON_WIDTH
func _getPageTurnActionTime() -> float: return TIME_ACTION


## the buttons: the channels with a pack for the price (only _channel when set, minus the ignored ones), SMS / the
## default channel first
func _syncData() -> void:
	_clearBtns()
	var channels: Array = _shopModuleData.getChannelsHasPrice(_price) if _shopModuleData else []
	if _channel > 0:
		channels = channels.filter(func(c): return c and c.channel == _channel)
	if not _ignoreChannels.is_empty():
		channels = channels.filter(func(c): return c and not _ignoreChannels.has(c.channel))
	ShopModuleData.getInstance().sortChannels(channels)
	var index := 0
	for c: PaymentChannelInfo in channels:
		var pack := c.getMinPackForPrice(_price) if c else null
		if pack:
			_addBtn(pack, index)
			index += 1
	if _btns.is_empty():
		_addBtn(null, 0)  # no shop data: the price, opens the shop
	if _discount > 0:
		setDiscount(_discount)
	if _btnsFile != "":
		loadBtnsPayFile(_btnsFile)
	_doLayout(0)


func setIgnoreChannels(channels: Array) -> void:
	_ignoreChannels = channels if channels else []


func setChannel(channel: int) -> void:
	_channel = channel
	_syncData()


func setPrice(price: float) -> void:
	_price = price
	_syncData()


func getPrice() -> float:
	return _price


func setShopType(shopType: int) -> void:
	_shopType = shopType
	var sm := ShopModule.getInstance()
	_shopModuleData = sm.shopDataDiamond if shopType == ShopConstant.SHOP_TYPE.SHOP_DIAMOND else sm.shopDataGold
	_syncData()


func _addBtn(pack: PaymentPackageInfo, index: int) -> void:
	var btn := ButtonPay.create()
	btn.setIndex(index)
	btn.setShopType(_shopType)
	if pack:
		btn.setData(pack)
	else:
		btn.setFallbackPrice(_price)
	btn.setLogCallback(_logCallback)
	btn.setParentNode(_parentNode)
	_btns.append(btn)
	_node.add_child(btn)


## the selected channel's button (else the first) in the middle; tells the pack
func _adjust(selectedChannel: int) -> void:
	if _btns.size() < 1:
		return
	var button = _btns[0]
	if selectedChannel:
		var b = getBtnByChannel(selectedChannel)
		if b:
			button = b
	_node.position.x += -EventUiUtils.getPos(button).x
	_index = button.getIndex()
	_updateBtnState()
	EventBus.dispatchCustomEvent(EVENT_UPDATE_PACK, {"pack": button.getPackData()})


## the payment pack of the shown button (PaymentPackageInfo), null without shop data
func getCurrentPack() -> PaymentPackageInfo:
	var button = getCurrentButton()
	return button.getPackData() if button else null


func getCurrentButton():
	return _btns[_index] if _index >= 0 and _index < _btns.size() else null


func _onSwitchButton() -> void:
	var button = getCurrentButton()
	if button:
		EventBus.dispatchCustomEvent(EVENT_UPDATE_PACK, {"pack": button.getPackData()})


func getBtnByChannel(channel: int):
	for btn in _btns:
		if is_instance_valid(btn) and btn.getChannel() == channel:
			return btn
	return null


## discount in percent (0..100): the price lowered, the old one struck out
func setDiscount(discount: int) -> void:
	_discount = discount
	for btn in _btns:
		if is_instance_valid(btn):
			btn.setDiscount(discount)


func loadBtnsPayFile(file: String) -> void:
	_btnsFile = file
	for btn in _btns:
		if is_instance_valid(btn):
			btn.loadBtnPayFile(file)


func setParentNode(node: Node) -> void:
	_parentNode = node
	for btn in _btns:
		if is_instance_valid(btn):
			btn.setParentNode(node)


func buyCurrentPack() -> void:
	var btn = getCurrentButton()
	if btn:
		btn.onPay()


func setLogCallback(cb: Callable) -> void:
	_logCallback = cb
	for btn in _btns:
		if is_instance_valid(btn):
			btn.setLogCallback(cb)


func getCurrentChannel() -> int:
	var pack := getCurrentPack()
	return pack.getChannel() if pack else -100


func getParentForPopup() -> Node:
	return _parentNode if _parentNode else OfferManager.getInstance().getPopup()


# ──────────────────────── OfferButtonPay ────────────────────────

## one channel's button: its logo + the pack price (old price + red line on a discount); zero-size, origin = centre
class ButtonPay extends BaseNode:
	var _btnPay: TextureButton
	var _txtPrice: Label
	var _imgChannel: TextureRect
	var _txtOldPrice: Label
	var _imgRedline: Control
	var _channel := 0
	var _price := 0.0
	var _index := 0
	var _discount := 0
	var _pack: PaymentPackageInfo = null
	var _parentNode: Node = null
	var _logCallback: Callable = Callable()
	var _shopType: int = ShopConstant.SHOP_TYPE.SHOP_GOLD

	static func create() -> ButtonPay:
		var b := ButtonPay.new()
		b.syncAllChild(Res.offer_button_pay)
		b.size = Vector2.ZERO
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(b._rootNode)
		b._btnPay = b.ui("_btnPay")
		b._txtPrice = b.ui("_txtPrice")
		b._imgChannel = b.ui("_imgChannel")
		b._txtOldPrice = b.ui("_txtOldPrice")
		b._imgRedline = b.ui("_imgRedline")
		b._txtOldPrice.visible = false
		b._txtOldPrice.add_theme_color_override(&"font_color", Color.WHITE)
		return b

	func onTouchEndEvent(sender: Control) -> void:
		if sender == _btnPay:
			_onClicked()

	## OfferNodePay.buyCurrentPack: as a tap (+ the payment click log, not ported)
	func onPay() -> void:
		_onClicked()

	func getParentForPopup() -> Node:
		return _parentNode if _parentNode else OfferManager.getInstance().getPopup()

	func _onClicked() -> void:
		if _pack == null:  # no shop data: the shop at the price
			if _logCallback.is_valid():
				_logCallback.call()
			ShopModule.getInstance().openShop(_shopType, 0, _price)
			return
		var callback := func():
			if _logCallback.is_valid():
				_logCallback.call()
			PaymentQuickPayAPI.onPay(getParentForPopup(), _pack, _channel)
		if _channel != ShopConstant.CHANNEL.ZALOPAY:
			callback.call()
			return
		var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", _txtPrice.text) \
			.replace(" @currency@", "").replace("@shopType@", "")
		var shopType := _pack.shopType if _pack.shopType != 0 else ShopModule.getInstance().getShopType()
		ShopModule.getInstance().showPopupConfirmZLP(message, ShopConstant.getPackIconByType(shopType, 5), callback, _price)

	static func _symbol() -> String:
		return str(GC.MARKET.get("currencySymbol", Offer.getCurrencyCode()))

	func _setPriceText(price: float) -> void:
		_txtPrice.text = MeowUtils.formatNumber(price, 9, true) + " " + _symbol()
		LabelStyle.setFontSize(_txtPrice, 35)
		TextUtils.fitTextWidth(_txtPrice, 180)
		_fitLabel(_txtPrice)

	func _updateView() -> void:
		_setPriceText(_price)
		Utility.reloadImageTexture(_imgChannel, ShopConstant.channelToLogo(_channel))
		_adjust()

	## a Cocos text is as wide as its string: the label takes its text's width (centre kept)
	static func _fitLabel(l: Label) -> void:
		var s := Utility._settings(l)
		var font: Font = s.font if s.font else l.get_theme_font(&"font")
		var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x + s.outline_size
		UIUtils.setCocosWidth(l, w)

	## channel logo + price centred on the button, 15 apart
	func _adjust() -> void:
		var dx := 15.0
		var uis: Array = [_txtPrice] if not _imgChannel.visible else [_imgChannel, _txtPrice]
		var width := 0.0
		for u: Control in uis:
			width += u.size.x * u.scale.x
		width += (uis.size() - 1) * dx
		var bx := _btnPay.size.x * 0.5 - width * 0.5
		for u: Control in uis:
			var x := bx + u.size.x * 0.5 * u.scale.x
			UIUtils.setCocosX(u, x)
			bx = x + u.size.x * 0.5 * u.scale.x + dx
		UIUtils.setCocosX(_txtOldPrice, UIUtils.getCocosX(_txtPrice))

	func setIndex(index: int) -> void: _index = index
	func getIndex() -> int: return _index
	func getModeId() -> int: return _channel
	func getChannel() -> int: return _channel
	func getPrice() -> float: return _price
	func getPackData() -> PaymentPackageInfo: return _pack
	func setParentNode(node: Node) -> void: _parentNode = node
	func setLogCallback(cb: Callable) -> void: _logCallback = cb
	func setShopType(t: int) -> void: _shopType = t

	func setData(pack: PaymentPackageInfo) -> void:
		_pack = pack
		_channel = pack.channel
		_price = pack.price
		_updateView()

	## no pack: the asked price without a channel logo ("pay now" under 1: the cheapest pack)
	func setFallbackPrice(price: float) -> void:
		_pack = null
		_channel = 0
		_price = price
		_imgChannel.visible = false
		if price >= 1:
			_setPriceText(price)
		else:
			_txtPrice.text = Localization.text("shop_title_pay_now")
			LabelStyle.setFontSize(_txtPrice, 35)
			TextUtils.fitTextWidth(_txtPrice, 180)
			_fitLabel(_txtPrice)
		_adjust()

	## discount in percent (0..100)
	func setDiscount(discount: int) -> void:
		_discount = discount
		_txtOldPrice.visible = discount > 0
		if discount <= 0:
			return
		_setPriceText(ceilf(_price * (1 - discount * 0.01)))
		_adjust()
		LabelStyle.setFontSize(_txtOldPrice, 26)
		_txtOldPrice.text = MeowUtils.formatNumber(_price, 9, true) + " " + _symbol()
		_fitLabel(_txtOldPrice)
		UIUtils.setCocosX(_txtOldPrice, UIUtils.getCocosX(_txtPrice))
		_imgRedline.size.x = _txtOldPrice.size.x
		_imgRedline.pivot_offset.x = _imgRedline.size.x * 0.5
		_imgRedline.position.x = 0

	func loadBtnPayFile(file: String) -> void:
		UIUtils.loadButtonTextures(_btnPay, file, file, file)
		_adjust()
