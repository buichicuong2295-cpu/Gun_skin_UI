## NocIndexNodePay — ported from src/game/mini-game/menu/nocindex/view/funding/NocIndexNodePay.js (+ NodePayBehavior;
## layout Ccs.NocIndexNodePay, nested as _nodePay in NocIndexFundingTab / NocIndexOfferPopup). The "Mua gói" carousel
## of a channel: one NocIndexButtonPay per NocIndex price tier (NocIndexData.getPaymentPackages) resolved to the
## channel's cheapest Gold-shop pack at or above the tier price (one button per resolved price). An optional tier
## filter (the offer popup: offer.isPackEligible). A channel switch keeps the tier picked (not the resolved price:
## an IAP price can sit between tiers). The picked button changed -> EVENT_PACK_CHANGED {source, pack, nocIndexPack,
## channel} (the funding tab and the offer popup both have one: the listeners filter by `source`).
class_name NocIndexNodePay
extends NodePayBehavior

const LOG_TAG := "[NocIndexNodePay]"
const EVENT_PACK_CHANGED := "NocIndexFundingPackChanged"
const BUTTON_WIDTH := 290.0
const DISABLED_OPACITY := 0.6

var _channel := 0
var _isSliding := false
var _packFilter: Callable = Callable()  # func(tier) -> bool


static func adoptFrom(placeholder: Control) -> NocIndexNodePay:
	var n := NocIndexNodePay.new()
	EventUiUtils.adopt(n, placeholder)
	LayoutUtils.freezeAnchors(n._rootNode)
	n._bindNodePay()
	return n


func _getButtonWidth() -> float:
	return _layout.size.x


## a tap during the slide would add up the moves (the button off the middle)
func _onBtnNextClicked(isAuto: bool = false) -> void:
	if _isSliding or not _checkCanSwitchBtn():
		return
	_isSliding = true
	super(isAuto)


func _onBtnPrevClicked(isAuto: bool = false) -> void:
	if _isSliding or not _checkCanSwitchBtn():
		return
	_isSliding = true
	super(isAuto)


## the arrows dim when disabled; only the button in the middle pays (none while sliding)
func _updateBtnState() -> void:
	super()
	_btnPrev.modulate.a = DISABLED_OPACITY if _btnPrev.disabled else 1.0
	_btnNext.modulate.a = DISABLED_OPACITY if _btnNext.disabled else 1.0
	for i in _btns.size():
		var btn = _btns[i]
		if is_instance_valid(btn):
			btn.setPayTouchEnabled(not _isSliding and i == _index)


func setChannel(channel: int) -> void:
	var keepTierPrice := _getSelectedTierPrice()
	_channel = channel
	_isSliding = false
	_clearBtns()
	_loadButtons(channel)
	if _btns.is_empty():
		_updateBtnState()
		return
	selectIndex(_indexOfTierPrice(keepTierPrice, _index))
	_onSwitchButton()


func _getSelectedTierPrice() -> float:
	var btn = getSelectedButton()
	var tier = btn.getNocIndexPack() if btn else null
	return float(tier.price) if tier else 0.0


func _indexOfTierPrice(tierPrice: float, fallbackIndex: int) -> int:
	if tierPrice > 0:
		for i in _btns.size():
			var tier = _btns[i].getNocIndexPack()
			if tier and float(tier.price) >= tierPrice:
				return i
	return maxi(fallbackIndex, 0)


func getChannel() -> int: return _channel


## only the tiers the filter takes (call before setChannel)
func setPackFilter(filter: Callable) -> void:
	_packFilter = filter


func _loadButtons(channel: int) -> void:
	var shopData = NocIndexManager.getInstance().getPaymentShopData()
	if shopData == null:
		print(LOG_TAG, " getPaymentShopData null: the shop is not loaded")
		return
	var channelInfo: PaymentChannelInfo = shopData.getChannelInfo(channel)
	if channelInfo == null:
		return
	var tiers := NocIndexData.getInstance().getPaymentPackages()
	var usedPrices := {}
	for i in range(tiers.size() - 1, -1, -1):
		var tier = tiers[i]
		if _packFilter.is_valid() and not _packFilter.call(tier):
			continue
		var paymentPack := channelInfo.getMinPackForPrice(float(tier.price)) if tier else null
		if paymentPack == null or usedPrices.has(paymentPack.price):
			continue
		usedPrices[paymentPack.price] = true
		var btn := NocIndexButtonPay.create()
		btn.setPack(paymentPack)
		btn.setNocIndexPack(tier)
		_btns.append(btn)
		_node.add_child(btn)
	_btns.reverse()
	for j in _btns.size():
		_btns[j].setIndex(j)
	_doLayout(0)


func _onSwitchButton() -> void:
	_isSliding = false
	_updateBtnState()
	var btn = getSelectedButton()
	if btn == null:
		return
	EventBus.dispatchCustomEvent(EVENT_PACK_CHANGED, {source = self, pack = btn.getPack(),
		nocIndexPack = btn.getNocIndexPack(), channel = _channel})


func getSelectedButton() -> NocIndexButtonPay:
	return _btns[_index] if _index >= 0 and _index < _btns.size() and is_instance_valid(_btns[_index]) else null


func getButtons() -> Array: return _btns
