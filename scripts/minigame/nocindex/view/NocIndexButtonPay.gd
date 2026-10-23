## NocIndexButtonPay — ported from src/game/mini-game/menu/nocindex/view/funding/NocIndexButtonPay.js (layout
## Ccs.NocIndexButtonPay) "Mua gói {vnd}" for one pack of the NocIndexNodePay carousel: the channel logo + the price
## of the real payment pack, the NocIndex tier it stands for. A tap: the session ends in <= 2 min -> asks first;
## ZaloPay asks too; then the reward choice is synced (the offer's Gold / Gem when the pack is offer-eligible, the
## session reward type) and PaymentQuickPayAPI.onPay runs on the offer's shop type (eligible) or SHOP_NOC_INDEX.
## Zero-size node, origin = the button centre.
class_name NocIndexButtonPay
extends BaseNode

const PRICE_TEXT_WIDTH := 161.0
const ZLP_CONFIRM_ICON := "icons/icon_tokennen.png"

var _index := -1
var _pack: PaymentPackageInfo = null
var _nocIndexPack = null  # {price, priceVnd, candleAmount, goldAmount, gemAmount}
var _selectingReward := false
var _btnPay: BaseButton
var _txtPrice: Label
var _imgChannelIcon: TextureRect


static func create() -> NocIndexButtonPay:
	var b := NocIndexButtonPay.new()
	ProphecyWidgets._build(b, Ccs.NocIndexButtonPay)
	NocIndexUi.preferOwnNodes(b)
	b._btnPay = b.ui("_btnPay")
	b._txtPrice = b.ui("_txtPrice")
	b._imgChannelIcon = b.ui("_imgChannelIcon")
	b._btnPay.pressed.connect(b._onClicked)
	return b


func setIndex(index: int) -> void: _index = index
func getIndex() -> int: return _index
func getModeId() -> int: return _index


## only the button in the middle of the clipped carousel pays
func setPayTouchEnabled(enabled: bool) -> void:
	_btnPay.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


func setPack(pack: PaymentPackageInfo) -> void:
	_pack = pack
	if pack == null:
		return
	_txtPrice.text = pack.getPriceText()
	TextUtils.fitTextWidth(_txtPrice, PRICE_TEXT_WIDTH)
	var logo := ShopConstant.channelToLogo(pack.getChannel())
	if logo != "":
		var sz := _imgChannelIcon.size
		Utility.reloadImageTexture(_imgChannelIcon, logo)
		_imgChannelIcon.size = sz  # reloadImageTextureWithOldSize


func getPack() -> PaymentPackageInfo: return _pack
func setNocIndexPack(pack) -> void: _nocIndexPack = pack
func getNocIndexPack(): return _nocIndexPack
func getPrice() -> float: return _pack.getPrice() if _pack else 0.0
func getChannel() -> int: return _pack.getChannel() if _pack else 0


func _onClicked() -> void:
	if _pack == null:
		return
	if NocIndexData.getInstance().isSessionEndingSoon():
		NocIndexConfirmPopup.showRemainTimeConfirm("txt_noc_index_tab_funding", _doPay)
		return
	_doPay()


## ZaloPay asks first ("pay the @shopType@ pack of @price@ with ZaloPay?"); the other channels pay straight away
func _doPay() -> void:
	var pack := _pack
	if pack == null or _selectingReward:
		return
	if pack.getChannel() != ShopConstant.CHANNEL.ZLP:
		_payWithSelectedReward()
		return
	var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", pack.getPriceText())
	message = message.replace(" @currency@", "").replace("@shopType@", Localization.text("txt_noc_index_title"))
	ShopModule.getInstance().showPopupConfirmZLP(message, ZLP_CONFIRM_ICON, _payWithSelectedReward, pack.getPrice())


## the reward choices first (same connection: they reach the server before the payment), then the payment
func _payWithSelectedReward() -> void:
	var pack := _pack
	if pack == null or _selectingReward:
		return
	var view = NocIndexManager.getInstance().getScene()
	var offer := NocIndexManager.getInstance().getOffer()
	var tier = _nocIndexPack if _nocIndexPack else NocIndexData.getInstance().getPaymentPackageForPack(pack)
	var offerEligible := offer != null and offer.isPackEligible(tier)
	# the pack data comes from the Gold cache, but this purchase credits NocIndex candles
	var shopType := offer.getShopType() if offerEligible and offer.getShopType() else ShopConstant.SHOP_TYPE.SHOP_NOC_INDEX
	var pay := func(): PaymentQuickPayAPI.onPay(view, pack, -1, shopType)
	if offerEligible:
		NocIndexGiftRow.syncOfferPaymentReward(NocIndexGiftRow.getSelectedPaymentRewardItemId())
	var rewardItemId := NocIndexData.getInstance().getSelectedRewardItemId()
	if not rewardItemId:
		pay.call()
		return
	_selectingReward = true
	NocIndexNetworkHandler.getInstance().sendSelectRewardType(rewardItemId, func(ok):
		_selectingReward = false
		if ok:
			pay.call())
