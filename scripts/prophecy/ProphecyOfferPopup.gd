## ProphecyOfferPopup — ported from src/game/prophecy/view/ProphecyOfferPopup.js (+ PopupBehavior, ItemHintDelegate,
## ExchangeItemBehavior; layout Ccs.ProphecyOfferPopup). The Xin Xam offer: every
## value comes from the PersonalizedOfferList offer (the reward, its price, the time left). Also the 2 panels of
## every payment UI: the "fish of the boss caught" row (_updateBossHint) and the event tokens a payment gives
## (_updateGiftsHint, Event15Utils.getListTokenEvent) + the Gold / Gem payment reward the user picks (an exchange icon:
## the ChangeRewardPopup is Event33Views.ChangeRewardPopup on the CCChangeRewardPopup layout; the JS one
## (reward-item/ChangeRewardPopup, Evt03ChangeRewardPopup) is not ported). A pay button: the reward choice is sent
## first (force), the offer payment begins (ProphecyManager.beginOfferPayment), then PaymentQuickPayAPI.onPay on
## SHOP_OFFER (ZaloPay asks first); the claim waits for the server payment callback (onOfferPaymentSuccess).
class_name ProphecyOfferPopup
extends PopupBehavior

const POPUP_NAME := "ProphecyOfferPopup"

var _offer: Dictionary = {}
var _remainSeconds := 0
var _tokens: Array = []  # ItemCell[]
var _paymentRewardIcon: ItemCell = null
## the exchange icon's options (Event33Data.RewardOption[]) / selected item
var _exchangeOptions: Array = []
var _exchangeSelectedId := 0
var _fromFlow := ""
var _hintDelegate: ItemHintDelegate = null
var _changeRewardPopup: Event33Views.ChangeRewardPopup = null
var _nodePay: ProphecyOfferNodePay = null
var _timer: Timer = null
var _imgTitleIcon: Control
var _imgTitleText: Control
var _imgItemIcon: Control
var _txtItemQty: Label
var _txtItemLabel: Label
var _txtItemDesc: Node
var _layoutBossHint: Control
var _layoutGiftsHint: Control
var _imgGiftsHintBg: Control
var _txtTimer: Label


## null when the offer can't be shown (no price / expiry / reward: the JS
## popup closes itself)
static func create(offer: Dictionary, fromFlow = null) -> ProphecyOfferPopup:
	if not isValidOffer(offer):
		return null
	var popup := ProphecyOfferPopup.new()
	popup._build(Ccs.ProphecyOfferPopup, offer, fromFlow)
	return popup


## price: the key of the pack per channel, converted by the server for the user (0: not buyable)
static func isValidOffer(offer) -> bool:
	if not (offer is Dictionary):
		return false
	var price := float(offer.get("price", 0))
	var rewards: Array = offer.get("rewards", [])
	var reward = rewards[0] if not rewards.is_empty() else null
	return price > 0 and offer.has("expiresAtMillis") and reward is Dictionary and int(reward.get("itemId", 0)) != 0 \
		and float(reward.get("amount", 0)) > 0


func _build(path: String, offer: Dictionary, fromFlow) -> void:
	_offer = offer
	_fromFlow = fromFlow if fromFlow is String and fromFlow != "" else ProphecyManager.FROM_FLOW.MANUAL
	name = POPUP_NAME
	syncAllChild(path)
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initPopup(180)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_imgTitleIcon = ui("_imgTitleIcon")
	_imgTitleText = ui("_imgTitleText")
	_imgItemIcon = ui("_imgItemIcon")
	_txtItemQty = ui("_txtItemQty")
	_txtItemLabel = ui("_txtItemLabel")
	_txtItemDesc = ui("_txtItemDesc")
	_layoutBossHint = ui("_layoutBossHint")
	_layoutGiftsHint = ui("_layoutGiftsHint")
	_imgGiftsHintBg = ui("_imgGiftsHintBg")
	_txtTimer = ui("_txtTimer")
	_nodePay = ProphecyOfferNodePay.adoptFrom(ui("_nodePay"))
	_hintDelegate = ItemHintDelegate.new(self)
	_tokens = []
	_initChangeRewardPopup()


## (the offer data once in the tree: the anchored layouts have their sizes)
func _ready() -> void:
	super()
	_initOfferData()
	_initEvents()


func _initOfferData() -> void:
	Utility.reloadImageTexture(_imgTitleIcon, ProphecyThemeUtils.getOfferIcon())
	Utility.reloadImageTexture(_imgTitleText, ProphecyThemeUtils.getOfferTitleText())
	var price := float(_offer.get("price", 0))
	var reward: Dictionary = _offer.get("rewards", [])[0]
	var rewardId := int(reward.get("itemId", 0))
	ProphecyManager.getInstance().sendOfferPopupTracking(ProphecyManager.POPUP_ACTION.PopupView, 0, _fromFlow)
	_nodePay.setPayCallback(_onBtnPayClicked)
	_nodePay.setChannelChangeCallback(_onChannelChanged)
	_nodePay.setPrice(price)
	_remainSeconds = ProphecyOfferIcon.remainSecondsOf(_offer)
	_updateTimerText()
	_updateBossHint(rewardId)
	Utility.reloadImageTexture(_imgItemIcon, ItemUtils.getItemImage(rewardId))
	EventUiUtils.fitMin(_imgItemIcon, 120, 120)
	_txtItemQty.text = "x" + str(int(float(reward.get("amount", 0))))
	var itemConfig := ItemsManager.getInstance().getItemConfig(rewardId)
	_txtItemLabel.text = itemConfig.getName() if itemConfig else ""
	# the highlight (yellow) has no outline by default; on this light board it gets the brown of the normal text
	var desc := getItemHtmlDescription(rewardId).replace("outline=none", "outline=#693913,2")
	if _txtItemDesc.has_method(&"setString"):
		_txtItemDesc.call(&"setString", desc)
	elif _txtItemDesc is Label:
		(_txtItemDesc as Label).text = desc
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tickCountdown)
	_timer.autostart = true
	add_child(_timer)


## ItemBuffData.getHtmlDescription ("{percent}" = the server's effect1, <a> = the yellow highlight); other items:
## ItemHint's description
static func getItemHtmlDescription(itemId: int) -> String:
	var cfg := ItemsManager.getInstance().getItemConfig(itemId)
	if cfg == null:
		return ""
	var server: Dictionary = LobbyModule.getInstance().getBuffItemMap().get(itemId, {})
	if server.is_empty():
		return ItemHint._getHtmlDescription(cfg)
	var desc := cfg.getDescription().replace("{percent}", str(server.get("effect1", 0)) + "%")
	return desc.replace("<a>", "<font color=#FFF407 outline=none> ").replace("</a>", "</font>")


## ItemsManager.getFishIdsOfBuff(buffId): the fish of the buff (effect2New of the server's buff items)
static func getFishIdsOfBuff(buffId: int) -> Array:
	var im := ItemsManager.getInstance()
	if im.has_method(&"getFishIdsOfBuff"):
		var r = im.call(&"getFishIdsOfBuff", buffId)
		return r if r is Array else []
	var server: Dictionary = LobbyModule.getInstance().getBuffItemMap().get(buffId, {})
	var fishIds: Array = server.get("effect2New", [])
	return [] if fishIds.is_empty() or not fishIds[0] else fishIds


## the fish / boss icons of the offered buff under _txtItemDesc (as BossItemGuiSummary.addFishSprite: the fish of
## the buff, not the buff statue; a buff may have several, e.g. the 5 elemental dragons), centred in the row
func _updateBossHint(offeredBuffId: int) -> void:
	for c in _layoutBossHint.get_children():
		c.queue_free()
	var items := []
	for fishId in getFishIdsOfBuff(offeredBuffId):
		var icon := ProphecyPopups.createImageView(ItemUtils.getIconLuckyStar(int(fishId)))
		icon.scale = Vector2(0.55, 0.55)
		_layoutBossHint.add_child(icon)
		items.append(icon)
	EventUiUtils.layoutHorizontal(items, _layoutBossHint.size * 0.5, 60)


func _initEvents() -> void:
	EventBus.addListenerToNode(self, ProphecyManager.OFFER_CLAIMED_EVENT, func(_d = null): _close())
	EventBus.addListenerToNode(self, ProphecyManager.OFFER_PAYMENT_REWARD_REJECTED_EVENT,
		func(_d = null): _onPaymentRewardRejected())


## the server rejected the optimistic choice: the icon back to _offer.selectedPaymentRewardItemId
func _onPaymentRewardRejected() -> void:
	if _paymentRewardIcon == null or not is_instance_valid(_paymentRewardIcon):
		return
	var itemId := int(_offer.get("selectedPaymentRewardItemId", 0))
	var match_ = null
	for o in _exchangeOptions:
		if o.getID() == itemId:
			match_ = o
	if match_ == null:
		return
	_paymentRewardIcon.setID(itemId)
	_paymentRewardIcon.setAmount(floorf(match_.getAmount()))
	_paymentRewardIcon.setAlignVerticalCenter()
	_exchangeSelectedId = itemId


## as ProphecyLayer.onSelectPricePack: the node pay calls back on each channel change to refresh the tokens (no
## channel: getListTokenEvent skips the "Offer 1st" / "Nap Lien Tuc" tokens)
func _onChannelChanged(channel: int) -> void:
	_updateGiftsHint(_nodePay.getPrice(), channel)


## the tokens a payment gives (ProphecyLayer.updateBonusToken without the gacha gift / point cells)
func _updateGiftsHint(price: float, channel: int) -> void:
	for ui_ in _tokens:
		if is_instance_valid(ui_):
			ui_.queue_free()
	_tokens = []
	_paymentRewardIcon = null
	var rate := ShopModuleData.getInstance().getTokenRate(channel)
	var tokens := ProphecyLayer.getListTokenEvent(price, channel)
	var ignoreNerfToken := ProphecyLayer.getIgnoreNerfTokenIds()
	for token in tokens:
		var item := ItemCell.create()
		var itemId: int = int(token["id"]) if int(token["id"]) > 0 else int(token.get("extraId", 0))
		var amount: float = token["amount"] if ignoreNerfToken.has(itemId) else floorf(token["amount"] * rate)
		var iconScale := ProphecyLayer.giftBundleIconInnerScale() if ProphecyLayer.isGiftBundleMarker(itemId) else 0.6
		if token.has("icon"):
			item.setIcon(token["icon"], iconScale, itemId)
		else:
			item.setID(itemId)
		ProphecyLayer.attachBundleOverlayIcon(item, token)
		item.setAmount(floorf(amount))
		item.setAlignVerticalCenter()
		# a tap shows the ItemHint (a bundle marker too: the hint shows its breakdown)
		item.setItemTouchCallback(true, func(sender: Control, _type: int):
			_hintDelegate.showItemHintAtNode(itemId, 0, sender, 20))
		_tokens.append(item)
		_layoutGiftsHint.add_child(item)
	_addPaymentRewardIcon(price, channel)
	_layoutGiftsHint.visible = _tokens.size() > 0
	if _tokens.is_empty():
		return
	_relayoutGiftsHint()


## the Gold / Gem amount of the normal shop at the price that will really be charged (the pack resolved again)
func _addPaymentRewardIcon(price: float, channel: int) -> void:
	var itemIds: Array = _offer.get("paymentRewardItemIds", [])
	if itemIds.is_empty():
		return
	var offerShopData := ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var offerChannel := offerShopData.getChannelInfo(channel) if offerShopData else null
	var offerPack := offerChannel.getMinPackForPrice(price) if offerChannel else null
	if offerPack == null:
		return
	var realPrice := offerPack.getPrice()
	var options := []
	for itemId in itemIds:
		var shopData := ShopModule.getInstance().getCacheShopData(int(itemId))
		var shopChannel := shopData.getChannelInfo(channel) if shopData else null
		var shopPack := shopChannel.getMinPackForPrice(realPrice) if shopChannel else null
		if shopPack:
			options.append(Event33Data.RewardOption.create3(int(itemId), shopPack.getValueAmount(), false))
	# a missing choice: no icon at all (no selector with one option)
	if options.size() != itemIds.size():
		return
	var selectedId := int(_offer.get("selectedPaymentRewardItemId", 0))
	var selected = options[0]
	for o in options:
		if o.getID() == selectedId:
			selected = o
	var icon := _createBtnItemExchange(options, selected.getID())
	icon.setID(selected.getID())
	icon.setAmount(floorf(selected.getAmount()))
	icon.setAlignVerticalCenter()
	_paymentRewardIcon = icon
	_tokens.append(icon)
	_layoutGiftsHint.add_child(icon)


func _relayoutGiftsHint() -> void:
	var dx := 75.0
	var width := dx * _tokens.size() + 50
	var cx := EventUiUtils.getPos(_layoutGiftsHint).x
	var oldPivotRatio := _layoutGiftsHint.pivot_offset.x / _layoutGiftsHint.size.x if _layoutGiftsHint.size.x else 0.5
	ProphecyWidgets.setWidth(_layoutGiftsHint, width)
	_layoutGiftsHint.pivot_offset.x = width * oldPivotRatio
	EventUiUtils.setX(_layoutGiftsHint, cx)
	ProphecyWidgets.setWidth(_imgGiftsHintBg, width)
	EventUiUtils.setX(_imgGiftsHintBg, width / 2)
	var centerPoint := _layoutGiftsHint.size * 0.5
	centerPoint.y += 15
	EventUiUtils.layoutHorizontal(_tokens, centerPoint, dx)


# ──────────────────────── ExchangeItemBehavior ────────────────────────

func getExchangeIcon() -> ItemCell:
	return _paymentRewardIcon if is_instance_valid(_paymentRewardIcon) else null


func _initChangeRewardPopup() -> void:
	var placeholder: Control = load(Ccs.CCChangeRewardPopup).instantiate()
	placeholder.name = "_changeRewardPopup"
	_rootNode.add_child(placeholder)
	_changeRewardPopup = Event33Views.ChangeRewardPopup.adoptFrom(placeholder)
	_changeRewardPopup.setOnDoneCallback(_onChangeReward)
	_changeRewardPopup.visible = false
	_changeRewardPopup.z_index = 100


## ItemCellExchange: the item + the change arrow (its options, the selected one)
func _createBtnItemExchange(options: Array, selectedId: int) -> ItemCell:
	var icon := ItemCell.create()
	icon.z_index = 1
	_exchangeOptions = []
	for o in options:
		_exchangeOptions.append(Event33Data.RewardOption.create3(o.getID(), o.getAmount(), o.getID() == selectedId))
	_exchangeSelectedId = selectedId
	var btn := TextureButton.new()
	btn.name = "_exchangeBtn"
	btn.texture_normal = ResMgr.getTexture("change_arrow.png")
	if btn.texture_normal:
		btn.size = btn.texture_normal.get_size()
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2(0.625, 0.625)
	icon._pnlBackground.add_child(btn)
	EventUiUtils.setPos(btn, icon._pnlBackground.size * 0.7)
	btn.visible = not _exchangeOptions.is_empty()
	btn.pressed.connect(func(): showPopupExchangeCurrency(icon))
	return icon


## the "Chọn quà" board under the icon (kept inside the screen)
func showPopupExchangeCurrency(icon: ItemCell = null) -> void:
	if icon == null:
		icon = getExchangeIcon()
	if icon == null:
		return
	for o in _exchangeOptions:
		o.setIsSelected(o.getID() == _exchangeSelectedId)
	var worldPos := GameUtils.getWorldPosition(icon)
	var popupSize := _changeRewardPopup.getPopupSize()
	var win := GameUtils.getWinSize(self)
	if worldPos.x - popupSize.x * 0.5 <= 0:
		worldPos.x = popupSize.x * 0.5
	elif worldPos.x + popupSize.x * 0.5 >= win.x:
		worldPos.x = win.x - popupSize.x * 0.5
	_changeRewardPopup.setGiftOptions(0, _exchangeOptions)
	EventUiUtils.setPos(_changeRewardPopup, GameUtils.toNodeSpace(_changeRewardPopup.get_parent(), worldPos))
	_changeRewardPopup.show_popup()


## (not the base one: that one is the ROLL currency of _data / _manager)
func _onChangeReward(_slotId: int, selectedItemId: int, optionWidget) -> void:
	_changeRewardPopup.hide_popup()
	var itemId: int = optionWidget.getItemId()
	if itemId == int(_offer.get("selectedPaymentRewardItemId", 0)):
		return
	var icon := getExchangeIcon()
	if icon:
		icon.setID(itemId)
		icon.setAmount(ceilf(optionWidget.getItemAmount()))
		icon.setAlignVerticalCenter()
		_exchangeSelectedId = selectedItemId
	_offer["selectedPaymentRewardItemId"] = itemId
	ProphecyManager.getInstance().requestSelectPaymentReward(int(_offer.get("offerID", 0)), itemId)


# ──────────────────────── pay ────────────────────────

## the real pack of the tapped button: its price (not the target) is what the claim matches
func _onBtnPayClicked(btn: ProphecyOfferButtonPay) -> void:
	var pack := btn.getPack()
	var offerID := int(_offer.get("offerID", 0))
	if pack == null or offerID == 0:
		print("[ProphecyOfferPopup] no payment pack for offer ", offerID, " ", btn.getChannel())
		return
	var price := pack.getPrice()
	var channel := int(btn.getChannel())
	var manager := ProphecyManager.getInstance()
	manager.sendOfferPopupTracking(ProphecyManager.POPUP_ACTION.PopupClickPay, 0, _fromFlow)
	var callback := func():
		# sent BEFORE the channel request (RequestPaymentDirectWebPay on dev_ios): the server needs the offerID
		# before onPay fires the channel request; force so the debounce does not swallow it
		manager.requestSelectPaymentReward(offerID, int(_offer.get("selectedPaymentRewardItemId", 0)), true)
		manager.beginOfferPayment(offerID, price, _fromFlow)
		# the claim is sent only after the server payment callback matches the offerID and the price
		PaymentQuickPayAPI.onPay(self, pack, channel, ShopConstant.SHOP_TYPE.SHOP_OFFER)
	if channel != ShopConstant.CHANNEL.ZLP:
		callback.call()
		return
	# as ProphecyButtonPay._onClicked: every ZLP pay button of Prophecy asks first
	var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", pack.getPriceText())
	message = message.replace(" @currency@", "").replace("@shopType@", ProphecyThemeUtils.getEventName())
	ShopModule.getInstance().showPopupConfirmZLP(message, ProphecyThemeUtils.getIcon(), callback, price)


func _tickCountdown() -> void:
	_remainSeconds = maxi(0, _remainSeconds - 1)
	_updateTimerText()
	if _remainSeconds <= 0 and _timer:
		_timer.stop()


func _updateTimerText() -> void:
	_txtTimer.text = TimeUtil.formatCountdownTime(_remainSeconds)


func _onHide() -> void:
	if _timer:
		_timer.stop()
	super()


# ──────────────────────── tests ────────────────────────

func getNodePay() -> ProphecyOfferNodePay: return _nodePay
func getTokens() -> Array: return _tokens
func getRemainSeconds() -> int: return _remainSeconds
func getExchangeOptions() -> Array: return _exchangeOptions
