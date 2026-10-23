## NocIndexOfferPopup — ported from src/game/mini-game/menu/nocindex/view/offer/NocIndexOfferPopup.js
## (layout Ccs.NocIndexOfferPopup, deck slide 12) The NocIndex offer: the candle cell of the picked pack in the middle
## (tap = its hint), the bonus badge (+x %, hidden at 0), the repay "promos left today x/y" line (built at run time
## between the pay channels and the timer: the gift row / pay node / channels move up to make room), the countdown.
## The server gives the offer gift and pushes the new offer list -> OfferUpdated: the offer gone / changed closes it.
## JS NocIndexOfferPopup.show -> showOffer.
## The payment part as NocIndexFundingTab: the channel rail (NocIndexPaymentChannel), the pack carousel of the tiers the
## offer takes (NocIndexNodePay filtered by offer.isPackEligible; NocIndexButtonPay pays on the offer's shop type), the
## gift row (NocIndexGiftRow: the offer gifts merged, the candles of the pack + the offer's in the layout cell).
class_name NocIndexOfferPopup
extends PopupBehavior

const NAME := "NocIndexOfferPopup"
const FROM_ICON := "icon"
const FROM_AUTO := "auto"
const Z_ORDER := 1002  # under NocIndexConfirmPopup (1003): the "session ends soon" warning stays on top
const CHANNEL_SCALE := 0.79
const MAIN_AMOUNT_MAX_CHAR := 5
const PROMO_FONT_SIZE := 26
const PROMO_COUNT_COLOR := "#FFF600"
const PROMO_OUTLINE := Color8(60, 30, 90)
const PROMO_ROW_SHIFT := 28.0  # px the gift row / pay node / channels move up when the promo line shows
const HINT_AUTO_HIDE := -1  # NocIndexGiftRowBehavior.HINT_AUTO_HIDE (no auto hide)
const HINT_OFFSET_Y := 30  # NocIndexGiftRowBehavior.HINT_OFFSET_Y

var _offerId := 0
var _fromFlow := ""
var _txtPromo: HtmlText = null
var _hintDelegate: ItemHintDelegate = null
var _baseY := {}  # node -> its layout y (the promo shift)
var _secTimer := 0.0
var _nodePay: NocIndexNodePay = null
var _channelPanel: NocIndexPaymentChannel = null
var _giftRow: NocIndexGiftRow = null


static func create(offer: NocIndexOfferData, fromFlow: String) -> NocIndexOfferPopup:
	if offer == null:
		return null
	var p := NocIndexOfferPopup.new()
	p.syncAllChild(Ccs.NocIndexOfferPopup)
	NocIndexUi.preferOwnNodes(p)
	p._initPopup(180)
	p._hintDelegate = ItemHintDelegate.new(p)
	p._offerId = offer.getOfferId()
	p._fromFlow = fromFlow
	p._initPayment()
	p._initContent(offer)
	return p


## the pack carousel (only the tiers the offer takes) + the gift row; the channels load once in the tree
func _initPayment() -> void:
	if hasUi("_nodePay"):
		_nodePay = NocIndexNodePay.adoptFrom(ui("_nodePay"))
		_nodes["_nodePay"] = _nodePay
		_nodePay.setPackFilter(func(tier):
			var current := NocIndexManager.getInstance().getOffer()
			return current != null and current.isPackEligible(tier))
	if hasUi("_layoutGiftsHint"):
		_giftRow = NocIndexGiftRow.new(ui("_layoutGiftsHint"), _nodePay, _hintDelegate, _rootNode)
		_giftRow.refreshMainGift = _refreshMainGift


## the popup on NocIndexScene; nothing without an offer / during the tutorial / when it is open already
static func showOffer(fromFlow: String) -> NocIndexOfferPopup:
	var offer := NocIndexManager.getInstance().getOffer()
	var parent := NocIndexManager.getInstance().getScene()
	if offer == null or not is_instance_valid(parent) or NocIndexData.getInstance().isTutorialActive():
		return null
	if parent.get_node_or_null(NAME):
		return null
	var popup := create(offer, fromFlow)
	popup.name = NAME
	popup.z_index = Z_ORDER
	parent.add_child(popup)
	popup.show_popup()
	return popup


func getOfferId() -> int: return _offerId
func getFromFlow() -> String: return _fromFlow


func _initContent(offer: NocIndexOfferData) -> void:
	if hasUi("_imgMainIcon"):
		var icon: Control = ui("_imgMainIcon")
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_hintDelegate.showItemHintAtNode(NocIndexConstants.CandleItemId, HINT_AUTO_HIDE, icon, HINT_OFFSET_Y))
	var bonus := offer.getBonusPercent()
	if hasUi("_imgBonus"):
		(ui("_imgBonus") as Control).visible = bonus > 0
	if hasUi("_txtBonus") and bonus > 0:
		(ui("_txtBonus") as Label).text = "+" + str(bonus) + "%"
	_refreshMainGift(null)
	_initPromoText()
	_refreshPromoText(offer)


## "Số khuyến mãi còn lại hôm nay: x/y" (repay): no node in the layout, built under the panel
func _initPromoText() -> void:
	if not hasUi("_imgPanel") or not hasUi("_layoutChannel"):
		return
	_txtPromo = HtmlText.create(PROMO_FONT_SIZE, HtmlText.Align.CENTER, HtmlText.Align.CENTER)
	_txtPromo.setDefaultOutline(PROMO_OUTLINE, 2)
	(ui("_imgPanel") as Control).add_child(_txtPromo)


## the repay offer gives its gift a limited number of times a day (VN): "left / max"; 1st-pay (max 0) hides it.
## None left: the server stops listing the offer -> OfferUpdated closes the popup
func _refreshPromoText(offer: NocIndexOfferData) -> void:
	if _txtPromo == null:
		return
	var mx := offer.getPromoMaxPerDay()
	var show := offer.isRepay() and mx > 0
	_txtPromo.visible = show
	_layoutPromoRow(show)
	if not show:
		return
	var count := "<font color=%s>%d/%d</font>" % [PROMO_COUNT_COLOR, offer.getPromoRemainingToday(), mx]
	_txtPromo.setString(Localization.text("txt_noc_index_offer_promo_remain").replace("{1}", count))
	_placePromoText()


## no room at the bottom for the promo line: with it the gift row + pay node + channels move up PROMO_ROW_SHIFT, the
## line sits between the channels and the timer (the timer keeps its place); without it back to the layout
func _layoutPromoRow(promoShown: bool) -> void:
	var shift := PROMO_ROW_SHIFT if promoShown else 0.0
	for n in ["_layoutGiftsHint", "_nodePay", "_layoutChannel"]:
		if not hasUi(n):
			continue
		var node: Control = ui(n)
		if not _baseY.has(node):
			_baseY[node] = node.position.y
		node.position.y = _baseY[node] - shift  # Cocos y up -> Godot y down


func _placePromoText() -> void:
	if _txtPromo == null or not hasUi("_layoutChannel"):
		return
	var channel: Control = ui("_layoutChannel")
	var panel: Control = ui("_imgPanel")
	var channelBottom := panel.get_global_transform().affine_inverse() * (channel.get_global_transform() * Vector2(channel.size.x * 0.5, channel.size.y))
	var timerTop := channelBottom.y + PROMO_ROW_SHIFT
	if hasUi("_imgTimer"):
		var t: Control = ui("_imgTimer")
		timerTop = (panel.get_global_transform().affine_inverse() * (t.get_global_transform() * Vector2(0, 0))).y
	var sz := _txtPromo.get_combined_minimum_size()
	_txtPromo.size = sz
	_txtPromo.position = Vector2(channelBottom.x, (channelBottom.y + timerTop) * 0.5) - sz * 0.5


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, NocIndexConstants.Event.OfferUpdated, func(_d): _onOfferUpdated())
	EventBus.addListenerToNode(self, NocIndexNodePay.EVENT_PACK_CHANGED, func(d):
		if d is Dictionary and d.get("source") == _nodePay and _giftRow:
			_giftRow.refresh(d.get("pack"), d.get("nocIndexPack")))
	EventBus.addListenerToNode(self, NocIndexConstants.Event.PaymentRewardUpdated, func(_d): _refreshSelectedPackGifts())
	_initChannelPanel()
	_refreshTimer()
	await get_tree().process_frame
	if is_inside_tree():
		_placePromoText()


func _process(dt: float) -> void:
	_secTimer += dt
	if _secTimer >= 1.0:
		_secTimer = 0
		_refreshTimer()


func _onOfferUpdated() -> void:
	var offer := NocIndexManager.getInstance().getOffer()
	if offer == null or offer.getOfferId() != _offerId:
		_closeNow()
		return
	_refreshPromoText(offer)
	_refreshSelectedPackGifts()


func _initChannelPanel() -> void:
	if not hasUi("_layoutChannel") or _nodePay == null:
		return
	var holder: Control = ui("_layoutChannel")
	_channelPanel = NocIndexPaymentChannel.createPanel()
	_channelPanel.setDelegate(self)
	_channelPanel.scale = Vector2.ONE * CHANNEL_SCALE
	_channelPanel.position = holder.size * 0.5
	holder.add_child(_channelPanel)
	_channelPanel.loadChannels()


func _refreshSelectedPackGifts() -> void:
	if _giftRow:
		_giftRow.refreshSelectedPack()


# ──────────────────────── NocIndexPaymentChannelDelegate ────────────────────────

func onSelectChannel(channel: int) -> void:
	if _nodePay == null:
		return
	_nodePay.setChannel(channel)
	_refreshSelectedPackGifts()


func updateChannelPanelVisible() -> void:
	if _channelPanel and hasUi("_layoutChannel"):
		(ui("_layoutChannel") as Control).visible = _channelPanel.getChannelCnt() > 0


func getNodePay() -> NocIndexNodePay: return _nodePay
func getGiftRow() -> NocIndexGiftRow: return _giftRow


func _refreshTimer() -> void:
	var offer := NocIndexManager.getInstance().getOffer()
	if offer == null or offer.getOfferId() != _offerId:
		_closeNow()
		return
	if hasUi("_txtTimer"):
		(ui("_txtTimer") as Label).text = TimeUtil.formatCountdownTime(ceilf(offer.getRemainMs() / 1000.0))


## the offer gone / changed: closed even during the show animation (hide_popup does nothing then)
func _closeNow() -> void:
	set_process(false)
	if _isShowing or _isHiding:
		queue_free()
		return
	_close()


## NocIndexGiftRowBehavior._refreshMainGift override: the layout has the candle cell, only its number ({id, amount})
func _refreshMainGift(item) -> void:
	if not hasUi("_txtMainAmount"):
		return
	var amount: float = float(item.get("amount", 0)) if item is Dictionary else 0.0
	var txt: Label = ui("_txtMainAmount")
	txt.visible = amount > 0
	if amount > 0:
		txt.text = GameUtils.formatTextAmountItem(int(item.get("id", NocIndexConstants.CandleItemId)), amount, MAIN_AMOUNT_MAX_CHAR)
