## OfferNodePay — src/offer/view/root/OfferNodePay.js (+ OfferButtonPay): the pay button of an offer / event pack.
## The JS pages through one button per payment channel that has a pack for the price (ShopModule data) and pays with
## PaymentQuickPayAPI.onPay(parent, pack, channel). Payment is not ported yet: one button with the price, a tap logs
## (setLogCallback) and says the feature is unavailable. API kept for the callers (Event25, offers):
## setPrice / setShopType / setIgnoreChannels / setDiscount / setParentNode / setLogCallback / buyCurrentPack /
## getCurrentPack (null until ShopModule) / getCurrentChannel.
## TODO(GĐ3): channels + packs (ShopModule / ShopModuleData), PaymentQuickPayAPI, ZaloPay confirm, page buttons.
class_name OfferNodePay
extends BaseNode

const EVENT_UPDATE_PACK := "OfferNodePay.EVENT_UPDATE_PACK"

var _btn: BaseNode
var _btnPay: TextureButton
var _txtPrice: Label
var _price := 0.0
var _shopType := 0
var _discount := 0
var _ignoreChannels: Array = []
var _parentNode: Node = null
var _logCallback: Callable = Callable()


## OfferNodePay.create(shopType): zero-size node, origin = the button centre
static func create(shopType: int = 0) -> OfferNodePay:
	var n := OfferNodePay.new()
	n._shopType = shopType
	return n


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "_nodePay"
	_btn = BaseNode.new()
	_btn.syncAllChild(Res.offer_button_pay)
	add_child(_btn)
	_btnPay = _btn.ui("_btnPay")
	_txtPrice = _btn.ui("_txtPrice")
	(_btn.ui("_txtOldPrice") as Control).visible = false
	(_btn.ui("_imgChannel") as Control).visible = false  # no channel yet
	_btnPay.pressed.connect(onPay)


func onPay() -> void:
	if _logCallback.is_valid():
		_logCallback.call()
	PopupManager.showPopupUnavailable()  # PaymentQuickPayAPI.onPay(getParentForPopup(), pack, channel)


func getParentForPopup() -> Node:
	return _parentNode if _parentNode else OfferManager.getInstance().getPopup()


func setPrice(price: float) -> void:
	_price = price
	_updateView()


func getPrice() -> float:
	return _price


func setShopType(shopType: int) -> void:
	_shopType = shopType


func setIgnoreChannels(channels: Array) -> void:
	_ignoreChannels = channels if channels else []


func setDiscount(discount: int) -> void:
	_discount = discount


func setParentNode(node: Node) -> void:
	_parentNode = node


func setLogCallback(cb: Callable) -> void:
	_logCallback = cb


func buyCurrentPack() -> void:
	onPay()


## the payment pack of the shown channel (PaymentPackageInfo) — none until ShopModule
func getCurrentPack():
	return null


func getCurrentChannel() -> int:
	return 0


## "<price> <currency symbol>", fitted in 180. A price under 1 only asks the cheapest pack (Event25: 0.1): with no
## shop data yet, "pay now" instead of the raw number
func _updateView() -> void:
	var symbol := str(GC.MARKET.get("currencySymbol", Offer.getCurrencyCode()))
	_txtPrice.text = MeowUtils.formatNumber(_price, 9, true) + " " + symbol if _price >= 1 		else Localization.text("shop_title_pay_now")
	LabelStyle.setFontSize(_txtPrice, 35)
	TextUtils.fitTextWidth(_txtPrice, 180)
