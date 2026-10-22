## Event15Popup — ported from src/game/event/event15/view/Event15Popup.js (+ Event15PopupTouchBehavior, ItemHintDelegate;
## layout Res.EVENT15_POPUP_CCS). The piggy bank: the piggy filling up (the selected gift's value or FULL), the bonus %
## of the fill, the gift carousel (swipe / tap), the event tokens a break also gives, the bank milestones, the
## voucher of the pack, the pack carousel with the "break now" buttons. Hiding sends the selected pack / gift.
## The pay channels panel (Event15ChannelPanel) under the popup; the event tokens use the channel's token rate.
class_name Event15Popup
extends PopupBehavior

var _trackingFromFlow = null
var _tokens: Array = []
var _bonusPercent := 0.0
var _isIdle := false
var _isNerf := false
var _cachePackId := 0
var _endTime := 0.0
var _ticking := false
var _tickAcc := 0.0
var _touchBeganX = null
var _hintDelegate: ItemHintDelegate = null
var _nodePay: Event15Views.NodePay
var _nodeChosingReward: Event15Views.NodeGift
var _grandPrize: Event15Views.GrandPrize
var _txtCurrentReward: TextWithIcon
var _progressBar: TextureProgressBar
var _tip: GuiCallOut
var _voucher: GiftVoucherWidget
var _voucherToolTip: VoucherToolTip3
var _bonusTween: Tween = null
var _stageTween: Tween = null

var _imgPopup: Control
var _imgTitle: Control
var _btnInfo: BaseButton
var _txtTime: Label
var _imgBg: Control
var _imgStage: Control
var _imgFishyBank: Control
var _imgFx: Control
var _imgGlow: Control
var _imgFrameReward: Control
var _imgBonus: Control
var _txtBonus: Label
var _txtChannelRate: Label
var _txtPercentBonus: Label
var _txtNote: Label
var _imgFrameToken: Control
var _nodeGrandPrize: Control
var _pnlNodeGift: Control
var _nodeVoucher: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.EVENT15_POPUP_CCS)
	_imgPopup = ui("_imgPopup")
	_imgTitle = ui("_imgTitle")
	_btnClose = ui("_btnClose")
	_btnInfo = ui("_btnInfo")
	_txtTime = ui("_txtTime")
	_imgBg = ui("_imgBg")
	_imgStage = ui("_imgStage")
	_imgFishyBank = ui("_imgFishyBank")
	_imgFx = ui("_imgFx")
	_imgGlow = ui("_imgGlow")
	_imgFrameReward = ui("_imgFrameReward")
	_imgBonus = ui("_imgBonus")
	_txtBonus = ui("_txtBonus")
	_txtChannelRate = ui("_txtChannelRate")
	_txtPercentBonus = ui("_txtPercentBonus")
	_txtNote = ui("_txtNote")
	_imgFrameToken = ui("_imgFrameToken")
	_nodeGrandPrize = ui("_nodeGrandPrize")
	_pnlNodeGift = ui("_pnlNodeGift")
	_nodeVoucher = ui("_nodeVoucher")
	EventUiUtils.setLocalZOrder(_imgFx, -2)
	EventUiUtils.setLocalZOrder(_imgGlow, -2)
	_initPopup(180)
	_hintDelegate = ItemHintDelegate.new(self)
	_btnInfo.pressed.connect(_onBtnInfoClicked)
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgPopup.gui_input.connect(_onPopupInput)
	_txtBonus.text = Localization.text("txt_bonus")
	Utility.reloadImageTexture(_imgTitle, "event_15_sub_title.png")


## the parts need the layout in the tree (onEnter)
func _ready() -> void:
	super()
	_initComponents()
	_isIdle = Event15Manager.getInstance().getShowPopupCnt() == 0
	var pack := Event15Data.getInstance().getSelectedRewardPack()
	_cachePackId = pack.id if pack else 0
	Event15Manager.getInstance().setPopup(self)
	_syncTheme()
	_syncData()
	EventBus.addListenerToNode(self, CustomEvent.GIFT_VOUCHER_UPDATE, func(_d = null): updateVoucher())
	Event15Manager.getInstance().checkAndReqClaimReward.call_deferred()  # onEnterTransitionDidFinish


func _exit_tree() -> void:
	var mgr := Event15Manager.getInstance()
	if mgr.getPopup() == self:
		mgr.setPopup(null)
	mgr.clearPopupFromFeature()


func _initComponents() -> void:
	# the pack carousel at the bottom
	_nodePay = Event15Views.NodePay.create()
	_imgPopup.add_child(_nodePay)
	EventUiUtils.setPos(_nodePay, Vector2(_imgPopup.size.x * 0.5, _imgPopup.size.y * 0.005))
	# the current reward on the piggy
	_txtCurrentReward = TextWithIcon.create("", Utility.getDefaultFont(), 30, ItemUtils.getItemImage(ItemConstants.ITEM_ID.EVENT15_TOKEN))
	_txtCurrentReward.setColor(Color("#6a200f"))
	_imgFrameReward.add_child(_txtCurrentReward)
	_txtCurrentReward.position = Vector2(_imgFrameReward.size.x * 0.5, _imgFrameReward.size.y * 0.4)
	# the gift carousel
	_nodeChosingReward = Event15Views.NodeGift.create()
	_pnlNodeGift.add_child(_nodeChosingReward)
	_nodeChosingReward.position = _pnlNodeGift.size * 0.5
	# the coloured piggy filling the gray one
	_progressBar = Event15Views.createVerticalProgress(_imgFishyBank, Event15Data.getIconBig()["normal"])
	_progressBar.value = 77
	EventUiUtils.setLocalZOrder(_imgFrameReward, 1)
	# the bank milestones
	_grandPrize = Event15Views.GrandPrize.create()
	_nodeGrandPrize.add_child(_grandPrize)
	_grandPrize.position = Vector2(10, 0)
	_initTip()
	_initVoucher()
	_initPaymentChannel()


## the pay channels under the popup
func _initPaymentChannel() -> void:
	var panel := Event15ChannelPanel.create()
	_imgPopup.add_child(panel)
	EventUiUtils.setPos(panel, Vector2(_imgPopup.size.x * 0.5, -_imgPopup.size.y * 0.1))


## "choose your gift" over the gift carousel, 3 s after a second
func _initTip() -> void:
	var g := _pnlNodeGift.get_global_transform() * (_pnlNodeGift.size * 0.5)
	_tip = GuiCallOut.create(Localization.text("txt_e04_choose_gift_paris"), GuiCallOut.TYPE_TOP_RIGHT)
	_tip.setFontSize(20)
	_tip.setFrameOpacity(255)
	_tip.visible = false
	add_child(_tip)
	_tip.position = get_global_transform().affine_inverse() * g + Vector2(-5, -_pnlNodeGift.size.y * 0.35)
	var t := create_tween()
	t.tween_interval(1)
	t.tween_callback(func(): _tip.show_callout(3))


func _initVoucher() -> void:
	_voucher = GiftVoucherWidget.create()
	_voucher.setCallback(func(): _voucherToolTip.toggle(0))
	_nodeVoucher.add_child(_voucher)
	_voucherToolTip = VoucherToolTip3.create()
	_nodeVoucher.add_child(_voucherToolTip.node)
	EventUiUtils.setPos(_voucherToolTip.node, Vector2(-78, -65))
	_voucherToolTip.node.scale = Vector2(1.2, 1.2)
	_voucherToolTip.show_(0.2)
	_voucherToolTip.setDelegate(self)
	EventUiUtils.setX(_imgStage, _imgBg.size.x * (0.65 if GiftVoucherManager.getInstance().hasVoucher() else 0.5))


func _syncTheme() -> void:
	var config := Event15Data.getIconBig()
	Utility.reloadImageTexture(_imgFishyBank, config["gray"])
	if _progressBar:
		_progressBar.position = _imgFishyBank.size * 0.5 - _progressBar.size * 0.5


func _syncData() -> void:
	var evtData := Event15Data.getInstance()
	_setEndTime(evtData.getEXP())
	_syncCurrentReward(evtData)
	_syncTokens()
	updateReddot()
	updateVoucher()


## the fill % (FULL with the glow), the bonus % and the breaks left today
func _syncCurrentReward(evtData: Event15Data) -> void:
	if not evtData:
		return
	var selectedGift := evtData.getSelectedGift()
	var openBankData := evtData.getOpenBankData()
	var percent := evtData.getPercentageAccumulate()
	var channelRate := evtData.getChannelRate(Event15Manager.getInstance().getCurrentPayChannel())
	if selectedGift:
		var text := ""
		if evtData.isFullAccumulate():
			text = Localization.text("txt_full").to_upper()
			_imgFx.visible = true
			_imgGlow.visible = true
		else:
			_imgFx.visible = false
			_imgGlow.visible = false
			text = str(int(percent * 100)) + "%"
		_txtCurrentReward.setString(text)
		_txtCurrentReward.setIconVisible(false)
		_txtCurrentReward.setIcon(ItemUtils.getItemImageSmall(selectedGift.id))
	_txtChannelRate.visible = false
	if channelRate < 1:
		_txtChannelRate.text = "-" + str((1 - channelRate) * 100) + "%"
		LabelStyle.setTextColor(_txtChannelRate, Color("#FF0000"))
		LabelStyle.enableOutline(_txtChannelRate, Color("#5A0000"), 2)
		if not _isNerf:
			playAnimBonusPercentDown()
	else:
		_txtChannelRate.text = "+" + str(channelRate * 100) + "%"
		LabelStyle.setTextColor(_txtChannelRate, Color("#12FF12"))
		LabelStyle.enableOutline(_txtChannelRate, Color("#004E00"), 2)
		if _isNerf:
			playAnimBonusPercentUp()
	setBonusPercent(ceilf(evtData.getBonusPercent() * channelRate))
	_progressBar.value = clampf(percent * 100, 0, 100)
	if openBankData:
		_txtNote.text = Localization.text("txt_event15_note_open_bank").replace("@num1@", str(openBankData.current)) \
			.replace("@num2@", str(openBankData.max))


## the bonus % counts to the new value in 12 steps
func setBonusPercent(percent: float) -> void:
	if _bonusTween and _bonusTween.is_valid():
		_bonusTween.kill()
	_txtPercentBonus.text = str(int(_bonusPercent)) + "%"
	if _bonusPercent == percent:
		return
	var steps := 12
	var sPercent := [_bonusPercent]
	var dI := 1 if percent > _bonusPercent else -1
	var delta := floorf(absf(_bonusPercent - percent) / steps)
	_bonusTween = _txtPercentBonus.create_tween()
	for i in steps:
		_bonusTween.tween_callback(func():
			sPercent[0] += delta * dI
			_txtPercentBonus.text = str(int(sPercent[0])) + "%")
		_bonusTween.tween_interval(0.03)
	_bonusTween.tween_callback(func(): _txtPercentBonus.text = str(int(_bonusPercent)) + "%")
	_bonusPercent = percent


func playAnimBonusPercentUp() -> void:
	_isNerf = false
	_playBonusArrow("icon_rank_up_1.png", 0, -1)


func playAnimBonusPercentDown() -> void:
	_isNerf = true
	_playBonusArrow("icon_rank_down_1.png", _imgBonus.size.y, 1)


## an arrow by the bonus badge, fading while it moves (up / down) 0.8 of its height
func _playBonusArrow(frame: String, startY: float, dir: int) -> void:
	var old = _imgBonus.get_node_or_null("arrow")
	if old:
		old.queue_free()
	var arrow := TextureRect.new()
	arrow.name = "arrow"
	arrow.texture = ResMgr.getTexture(frame)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if arrow.texture:
		arrow.size = arrow.texture.get_size()
	arrow.pivot_offset = arrow.size * 0.5
	arrow.scale = Vector2(1.4, 1.4)
	_imgBonus.add_child(arrow)
	EventUiUtils.setPos(arrow, Vector2(_imgBonus.size.x + 10, startY))
	var t := arrow.create_tween()
	t.tween_property(arrow, "modulate:a", 0.0, 0.7)
	t.parallel().tween_property(arrow, "position:y", arrow.position.y + dir * _imgBonus.size.y * 0.8, 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## the event tokens a break of this price also gives (+ the piggy token)
func _syncTokens() -> void:
	for t in _tokens:
		if is_instance_valid(t):
			t.queue_free()
	_tokens = []
	var price := Event15Manager.getInstance().getCurrentPayPrice()
	var channelTokenRate := ShopModuleData.getInstance().getTokenRate(Event15Manager.getInstance().getCurrentPayChannel())
	var ignoreIds := [ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN, ItemConstants.ITEM_ID.EVENT15_PIGGY_TOKEN]
	var tokens := Event15Popup.getListTokenEvent(price)
	tokens.append(Event15Popup.getTokenWithPrice(price))
	for token in tokens:
		var item := ItemCell.create()
		if token.has("icon"):
			item.setIcon(token["icon"], 0.75, token.get("extraId", 0))
		else:
			item.setID(token["id"])
		var amount: float = token["amount"] if ignoreIds.has(token["id"]) else floorf(token["amount"] * channelTokenRate)
		item.setAmount(amount)
		item.setAlignVerticalCenter()
		item.setItemTouchCallback(true, _onTokenTouched)
		_tokens.append(item)
		_imgFrameToken.add_child(item)
	EventUiUtils.layoutHorizontal(_tokens, Vector2(_imgFrameToken.size.x * 0.5, _imgFrameToken.size.y * 0.6), 90)


## Event15Utils.getListTokenEvent(price): the token of every running event a payment of `price` gives
## {id, amount} (14 / 34 are not ported; the membership token needs MemberShipData)
static func getListTokenEvent(price: float) -> Array:
	var tokens := []
	var add := func(id: int, data, unitPrice: float, blocked: bool = false):
		if data and data.isAvailable() and unitPrice > 0 and not blocked:
			tokens.append({"id": id, "amount": floorf(price / unitPrice)})
	var e16 = EventManager.getInstance().getEventDataById(EventConstant.EVENT_ID.EVENT_16)
	if e16:
		add.call(ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET, e16, e16.getUnitPrice())
	var e31 := Event31Data.getInstance()
	add.call(ItemConstants.ITEM_ID.EVENT_31_TOKEN, e31, e31.getUnitPrice(), e31.isRanking())
	var e22 := Event22Data.getInstance()
	add.call(ItemConstants.ITEM_ID.EVENT_22_TOKEN, e22, e22.getUnitPrice(), e22.isRanking())
	var e24 := Event24Manager.getInstance().getData()
	if e24.isAvailable() and not e24.getIsUnlockedPass() and e24.has_method("isAvailableWithPrice") and e24.isAvailableWithPrice(price):
		tokens.append({"id": ItemConstants.ITEM_ID.EVENT_24_TICKET, "amount": 0})
	var e27 := Event27Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_27_TOKEN, e27, e27.getUnitPrice())
	var e28 := Event28Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_28_TOKEN, e28, e28.getTokenPrice(), e28.isRanking())
	var e35 := Event35Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_35_TOKEN, e35, e35.getUnitPrice())
	var e30 := Event30Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_30_TOKEN, e30, e30.getUnitPrice(), e30.isRanking())
	var e33 := Event33Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_33_TOKEN, e33, e33.getUnitPrice())
	return tokens


static func getTokenWithPrice(price: float) -> Dictionary:
	var minPrice := Event15Data.getInstance().getMinPrice()
	return {"id": ItemConstants.ITEM_ID.EVENT15_PIGGY_TOKEN, "amount": floorf(price / minPrice) if minPrice > 0 else 0.0}


func _onTokenTouched(sender: Control, _type: int) -> void:
	showItemHintAtNode(int(sender.get_meta(&"id", 0)), sender, 20)


func updatePack() -> void:
	if not is_inside_tree():
		return
	var evtData := Event15Data.getInstance()
	_syncCurrentReward(evtData)
	_syncTokens()
	if _nodeChosingReward:
		_nodeChosingReward.updatePack()
	updateVoucher()


func updateReddot() -> void:
	pass


## the voucher of the selected pack (its value on the selected gift); the piggy moves right of it
func updateVoucher() -> void:
	var evtData := Event15Data.getInstance()
	var channelRate := evtData.getChannelRate(Event15Manager.getInstance().getCurrentPayChannel())
	var selectedPack := evtData.getSelectedRewardPack()
	var selectedGift := evtData.getSelectedGift()
	if not selectedPack or not selectedGift:
		return
	var giftAmount := ceilf(evtData.getAmountGiftRewardAccumulate(selectedPack.id, selectedGift.id) * channelRate)
	var voucher := GiftVoucherManager.getInstance().findVoucherWithFeaturePackId(ProtoEnum.common.ShopType.PiggyBank, selectedPack.id)
	if voucher and voucher.isAvailable():
		_voucher.setChosen()
		_voucher.visible = true
		_voucherToolTip.node.visible = true
		_voucher.setInfo(voucher)
		_voucherToolTip.setInfo(voucher, GiftVoucherToolTip.TYPE_VALUE, ItemGiftData.create(selectedGift.id, giftAmount))
	else:
		_voucher.visible = false
		_voucherToolTip.node.visible = false
	if _voucherToolTip.isOff():
		_voucherToolTip.show_(0)
	var x := _imgBg.size.x * (0.65 if _voucher.visible else 0.5)
	if _stageTween and _stageTween.is_valid():
		_stageTween.kill()
	var to := UIUtils.cocosToLocal(_imgBg, Vector2(x, 30)) - _imgStage.pivot_offset
	_stageTween = _imgStage.create_tween()
	_stageTween.tween_property(_imgStage, "position", to, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ──────────────────────── timer ────────────────────────

## the countdown shows the last day only
func _setEndTime(endTime: float) -> void:
	_endTime = endTime
	var remainTime := _endTime - TimeUtil.now()
	_setTextTime(remainTime)
	if remainTime <= 86400:
		_ticking = true


func _setTextTime(remainTime: float) -> void:
	_txtTime.text = TimeUtil.formatCountdownTime(remainTime)
	TextUtils.fitTextWidth(_txtTime, 85)


func _process(dt: float) -> void:
	if not _ticking:
		return
	_tickAcc += dt
	if _tickAcc < 0.5:
		return
	_tickAcc = 0
	var remainTime := _endTime - TimeUtil.now()
	if remainTime > 0:
		_setTextTime(remainTime)
	else:
		_ticking = false
		hide_popup()


# ──────────────────────── events ────────────────────────

func _onBtnInfoClicked() -> void:
	var tutorial = get_node_or_null("tutorial")
	if not tutorial:
		tutorial = Event15Popups.TutorialLayer.new()
		tutorial.name = "tutorial"
		add_child(tutorial)
	tutorial.visible = true
	tutorial.runActionShow()


## Event15PopupTouchBehavior: a horizontal swipe over 50 px on the board moves the gift carousel
func _onPopupInput(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if e.pressed:
		_touchBeganX = e.global_position.x
	elif _touchBeganX != null:
		var dx: float = e.global_position.x - _touchBeganX
		_touchBeganX = null
		if absf(dx) > 50 and _nodeChosingReward:
			if dx < 0:
				_nodeChosingReward.moveLeftOnce(0.1)
			else:
				_nodeChosingReward.moveRightOnce(0.1)


func isIdle() -> bool: return _isIdle
func setIsIdle(b: bool) -> void: _isIdle = b
func getFishyBankIcon() -> Control: return _imgFishyBank
func getGrandPrizeWidget() -> Event15Views.GrandPrize: return _grandPrize


func getNodeClaimGift(itemId: int) -> Control:
	if itemId == ItemConstants.ITEM_ID.EVENT15_PIGGY_TOKEN:
		return _grandPrize.getTokenWidget()
	return null


func isAnimating() -> bool:
	return _grandPrize != null and _grandPrize.isAnimating()


## hiding sends the selected pack / gift, then the queued voucher popup
func _onHide() -> void:
	super()
	var evtData := Event15Data.getInstance()
	var pack := evtData.getSelectedRewardPack()
	var gift := evtData.getSelectedGift()
	if pack and gift:
		Event15Manager.getInstance().getNetwork().sendEvent15SelectPackRequest(pack.id, gift.id)
	Event15Manager.getInstance().playFuncQueue()


func sendAutoPopupViewTracking() -> void:
	Event15Data.getInstance().sendAutoPopupTracking("PopupView", 0, _trackingFromFlow)


func setTrackingFromFlow(fromFlow) -> void:
	_trackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null


func getTrackingFromFlow():
	return _trackingFromFlow


func showItemHintAtNode(itemId: int, node: CanvasItem, offsetY: float = 20) -> void:
	_hintDelegate.showItemHintAtNode(itemId, -1, node, offsetY)


# ──────────────────────── GiftVoucherToolTip3 ────────────────────────

## the voucher tooltip of the piggy (layout Ccs.GiftVoucherToolTip3, description 2)
class VoucherToolTip3 extends GiftVoucherToolTip:
	var node: BaseNode

	static func create() -> VoucherToolTip3:
		var n := BaseNode.new()
		Event15Views._build(n, Ccs.GiftVoucherToolTip3)
		var t := VoucherToolTip3.new(n._rootNode)
		t.node = n
		return t

	func setDescription(_price: float) -> void:
		var desc := "<font size=20 color=#ffffff>" + Localization.text("txt_gift_voucher_description_2") + "</font>"
		var d = n("_txtDescription")
		if d is Label:
			d = HtmlText.createFromText(d, true)
		if d and d.has_method(&"setString"):
			d.setString(desc)

	func isOff() -> bool:
		var tip: Control = n("_toolTip")
		return tip == null or tip.modulate.a == 0

	func toggle(delay: float = 0, callback := Callable()) -> void:
		if _isAnim:
			return
		if _isHiding:
			show_(delay, callback)
		else:
			hide_(delay, callback)
