## ProphecyOfferButtonPay — ported from src/game/prophecy/view/ProphecyOfferButtonPay.js (layout
## Ccs.ProphecyOfferButtonPay). A pay button of the offer popup: the real pack of
## one channel for the PersonalizedOfferList price (channel logo + price). Zero-size node, origin = the button centre.
class_name ProphecyOfferButtonPay
extends BaseNode

var _index := 0
var _channel = null  # int or null
var _pack: PaymentPackageInfo = null
var _payCallback: Callable = Callable()
var _btnPay: BaseButton
var _txtPrice: Label
var _imgChannel: Control


static func create() -> ProphecyOfferButtonPay:
	var b := ProphecyOfferButtonPay.new()
	ProphecyWidgets._build(b, Ccs.ProphecyOfferButtonPay)
	b._btnPay = b.ui("_btnPay")
	b._txtPrice = b.ui("_txtPrice")
	b._imgChannel = b.ui("_imgChannel")
	b._btnPay.pressed.connect(b._onClicked)
	return b


func setIndex(index: int) -> void: _index = index
func getIndex() -> int: return _index
func getModeId() -> int: return _index
func getChannel(): return _channel


func setPack(pack: PaymentPackageInfo) -> void:
	_pack = pack
	_channel = pack.getChannel() if pack else null
	_updateView()


func getPack() -> PaymentPackageInfo:
	return _pack


func setPayCallback(callback: Callable) -> void:
	_payCallback = callback


func _updateView() -> void:
	_txtPrice.text = _pack.getPriceText() if _pack else ""
	TextUtils.fitTextWidth(_txtPrice, _txtPrice.size.x)
	_imgChannel.visible = _channel != null
	if _channel != null:
		Utility.reloadImageTexture(_imgChannel, ShopConstant.channelToLogo(int(_channel)))
	_adjust()


## _imgChannel + _txtPrice centred on the button by their widths (as OfferButtonPay._adjust)
func _adjust() -> void:
	var dx := 8.0
	var uis: Array = [_imgChannel, _txtPrice] if _imgChannel.visible else [_txtPrice]
	var width := 0.0
	for u: Control in uis:
		width += u.size.x * u.scale.x
	width += (uis.size() - 1) * dx
	var bx := _btnPay.size.x * 0.5 - width * 0.5
	for u: Control in uis:
		var x := bx + u.size.x * 0.5 * u.scale.x
		EventUiUtils.setX(u, x)
		bx = x + u.size.x * 0.5 * u.scale.x + dx


func _onClicked() -> void:
	if _payCallback.is_valid():
		_payCallback.call(self)
