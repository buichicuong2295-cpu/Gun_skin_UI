## VipButtonPay — ported from src/game/vip/view/VipNodePay.js (VipButtonPay extends OfferButtonPay, layout
## Ccs.VipButtonPay): a pay button of the VIP popup — the channel logo + the pack price (centred as
## OfferButtonPay._adjust), the note under it (the pack's days, or "activated"), the price in gold on a coupon sale off
## (setSaleOff: the original price kept for the tokens) or a coupon bonus (setCouponBonusState: its bonus percent).
## A tap logs the VIP pay click (tracking from the popup's flow) and pays the pack on its channel
## (PaymentQuickPayAPI.onPay; ZLP asks ShopModule.showPopupConfirmZLP first with the VIP name / icon).
## Zero-size node, origin = the button centre. Same API as OfferNodePay.ButtonPay (getIndex / getChannel / getPackData).
## TODO(GĐ3): LogUtils.logPaymentAction(VIP, CLICK) (logging is not ported).
class_name VipButtonPay
extends BaseNode

const WIDTH := 420.0

## tests: replaces PaymentQuickPayAPI.onPay (parent, pack, channel)
static var payHook: Callable = Callable()

var _btnPay: BaseButton
var _txtPrice: Label
var _imgChannel: TextureRect
var _txtNote: Label
var _channel := 0
var _price := 0.0
var _index := 0
var _pack: PaymentPackageInfo = null
var _vipType := VipConstants.TYPE_NONE
var _duration := 0.0
var _originalPrice := 0.0
var _hasSaleOff := false
var _bonusCouponPercent := 0.0


static func create() -> VipButtonPay:
	var b := VipButtonPay.new()
	b.syncAllChild(Ccs.VipButtonPay)
	b.size = Vector2.ZERO
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(b._rootNode)
	b._btnPay = b.ui("_btnPay")
	b._txtPrice = b.ui("_txtPrice")
	b._imgChannel = b.ui("_imgChannel")
	b._txtNote = b.ui("_txtNote")
	return b


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnPay:
		_onClicked()


## OfferNodePay.buyCurrentPack
func onPay() -> void:
	_onClicked()


func setVipType(vipType: int) -> void:
	_vipType = vipType


func _onClicked() -> void:
	if _pack == null:
		return
	var callback := func():
		var manager := VipManager.getInstance()
		var popup = manager.getPopup()
		var fromFlow = popup.getTrackingFromFlow() if popup and popup.has_method(&"getTrackingFromFlow") else null
		manager.markPaymentTracking(fromFlow)
		manager.sendAutoPopupTracking("PopupClickPay", 0, fromFlow)
		if payHook.is_valid():
			payHook.call(popup, _pack, _channel)
		else:
			PaymentQuickPayAPI.onPay(popup, _pack, _channel)
	if _channel != ShopConstant.CHANNEL.ZLP:
		callback.call()
		return
	var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", _txtPrice.text) \
		.replace(" @currency@", "").replace("@shopType@", VipUtils.getVipName(_vipType))
	ShopModule.getInstance().showPopupConfirmZLP(message, VipUtils.getVipIcon(_vipType), callback, _price)


## the note: "activated" or the pack's days (fit in 160)
func setTextInfo(isActive: bool, duration: float) -> void:
	_duration = duration
	if isActive:
		_txtNote.text = Localization.text("txt_actived")
	else:
		_txtNote.text = str(int(floor(duration / 86400.0))) + " " + Localization.text("TXT_DAY").to_lower()
	TextUtils.fitTextWidth(_txtNote, 160)


func _setPriceText(price: float) -> void:
	_txtPrice.text = MeowUtils.formatNumber(price, 9, true) + " " + OfferNodePay.ButtonPay._symbol()
	LabelStyle.setFontSize(_txtPrice, 35)
	TextUtils.fitTextWidth(_txtPrice, 180)
	OfferNodePay.ButtonPay._fitLabel(_txtPrice)


func _updateView() -> void:
	_setPriceText(_price)
	Utility.reloadImageTexture(_imgChannel, ShopConstant.channelToLogo(_channel))
	_adjust()


## OfferButtonPay._adjust: channel logo + price centred on the button, 15 apart
func _adjust() -> void:
	var dx := 15.0
	var uis: Array = [_imgChannel, _txtPrice]
	var width := 0.0
	for u: Control in uis:
		width += u.size.x * u.scale.x
	width += (uis.size() - 1) * dx
	var bx := _btnPay.size.x * 0.5 - width * 0.5
	for u: Control in uis:
		var x := bx + u.size.x * 0.5 * u.scale.x
		UIUtils.setCocosX(u, x)
		bx = x + u.size.x * 0.5 * u.scale.x + dx


func setData(pack: PaymentPackageInfo) -> void:
	_pack = pack
	_channel = pack.channel
	_price = pack.price
	_updateView()


func _goldPrice() -> void:
	LabelStyle.setTextColor(_txtPrice, Color("#FCCE00"))
	LabelStyle.enableOutline(_txtPrice, Color("#562F1F"), 2)
	LabelStyle.enableShadow(_txtPrice, Color("#562F1F"), Vector2(0, -1))


## the coupon sale off: this pack is the cheaper one, originalPrice the pack of the VIP price
func setSaleOff(originalPrice: float) -> void:
	_hasSaleOff = true
	_originalPrice = originalPrice
	_goldPrice()


func hasSaleOff() -> bool: return _hasSaleOff
func getOriginalPrice() -> float: return _originalPrice


## the coupon bonus (the gold coupon when the gold tab has a running one)
func setCouponBonusState() -> void:
	_goldPrice()
	var couponId := ItemConstants.ITEM_ID.VIP_COUPON
	if _vipType == VipConstants.TYPE_GOLD:
		var gold := ItemVipCoupon.getInstance().getCouponById(ItemConstants.ITEM_ID.VIP_COUPON_GOLD)
		if gold and gold.getMinExpiredSec() > 0:
			couponId = ItemConstants.ITEM_ID.VIP_COUPON_GOLD
	_bonusCouponPercent = ItemVipCoupon.getInstance().getBonusPercent(couponId) / 100.0


func getCouponBonusPercentage() -> float: return _bonusCouponPercent
func setIndex(index: int) -> void: _index = index
func getIndex() -> int: return _index
func getModeId() -> int: return _channel
func getChannel() -> int: return _channel
func getPrice() -> float: return _price
func getPackData() -> PaymentPackageInfo: return _pack
# OfferNodePay calls these on every button
func setParentNode(_node: Node) -> void: pass
func setLogCallback(_cb: Callable) -> void: pass
func setDiscount(_discount: int) -> void: pass
func loadBtnPayFile(_file: String) -> void: pass
