## ProphecyOfferNodePay — ported from src/game/prophecy/view/ProphecyOfferNodePay.js (+ NodePayBehavior; layout
## ProphecyOfferNodePay, nested in ProphecyOfferPopup as _nodePay). The pay buttons of the offer price: one per
## channel of the general gold shop (SHOP_GOLD, as OfferNodePay.setShopType; not the narrow SHOP_PROPHECY catalog)
## that has a pack for the price, each showing its channel's real pack. The price is the same on every channel,
## a channel switch only calls the channel change callback (the popup's token hint).
class_name ProphecyOfferNodePay
extends NodePayBehavior

const LOG_TAG := "[ProphecyOfferNodePay]"

var _price := 0.0
var _payCallback: Callable = Callable()
var _channelChangeCallback: Callable = Callable()


## the nested layout (placeholder) of the popup becomes this node
static func adoptFrom(placeholder: Control) -> ProphecyOfferNodePay:
	var n := ProphecyOfferNodePay.new()
	EventUiUtils.adopt(n, placeholder)
	LayoutUtils.freezeAnchors(n._rootNode)
	n.bindLayout()
	return n


func bindLayout() -> void:
	_bindNodePay()
	_index = -1


func createBtn() -> ProphecyOfferButtonPay:
	return ProphecyOfferButtonPay.create()


func _getButtonWidth() -> float:
	return _layout.size.x + 10


func setPayCallback(callback: Callable) -> void:
	_payCallback = callback


## callback(channel): on each channel change (init + each arrow)
func setChannelChangeCallback(callback: Callable) -> void:
	_channelChangeCallback = callback


## price: the target price of PersonalizedOffer.price (the key of the pack per channel); each button shows the
## real pack of its channel (_addBtn)
func setPrice(price: float) -> void:
	_price = price
	_clearBtns()
	var shopData := ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var channels: Array = shopData.getChannelsHasPrice(price) if shopData else []
	ShopModuleData.getInstance().sortChannels(channels)
	var index := 0
	for channelInfo: PaymentChannelInfo in channels:
		var pack := channelInfo.getMinPackForPrice(price) if channelInfo else null
		if pack and _addBtn(pack, index):
			index += 1
	_doLayout(0)
	if _btns.is_empty():
		_updateBtnState()
	else:
		selectIndex(0)
	_onSwitchButton()


func _addBtn(pack: PaymentPackageInfo, index: int) -> ProphecyOfferButtonPay:
	var btn := createBtn()
	if btn == null:
		return null
	btn.setIndex(index)
	btn.setPack(pack)
	btn.setPayCallback(_payCallback)
	_btns.append(btn)
	_node.add_child(btn)
	return btn


## (the price is the same on every channel, unlike ProphecyNodePay): the current button gets the latest pay
## callback (setPayCallback may come after setPrice)
func _onSwitchButton() -> void:
	var currBtn = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	if currBtn:
		currBtn.setPayCallback(_payCallback)
	if _channelChangeCallback.is_valid():
		_channelChangeCallback.call(getCurrentChannel())


func getCurrentChannel() -> int:
	var currBtn = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	return int(currBtn.getChannel()) if currBtn and currBtn.getChannel() != null else -1


func getPrice() -> float:
	return _price


func getButtons() -> Array:
	return _btns
