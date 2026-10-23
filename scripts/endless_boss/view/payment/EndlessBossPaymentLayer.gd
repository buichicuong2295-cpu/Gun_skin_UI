## EndlessBossPaymentLayer — ported from src/game/endless-boss/view/payment/EndlessBossPaymentLayer.js (+ the
## EndlessBossPaymentRewardGlow class of the same file as the inner class RewardGlow; ItemHintDelegate,
## EndlessBossPaymentPaymentChannelDelegate, ExchangeItemBehavior, EndlessBossTab). The "Rèn" (forge) tab of
## EndlessBossLayer:
## - the pay channels (EndlessBossPaymentPaymentChannel, SHOP_ENDLESS_BOSS shop) and the pack carousel
##   (EndlessBossPaymentNodePay): a money pack (PaymentQuickPayAPI.onPay) or a gem pack (PURCHASE_BUY_GEM);
## - the gifts of the selected pack: the chosen gear type (tap = the chest rate popup, where it is chosen), the forge
##   chests (EndlessBossGearChestNew, tap = chest rate popup), the random gear pools (EndlessBossGearChest, tap = the
##   gacha hint), the other gifts (glow behind), the event tokens of the price, the Gold / Gem choice of the price
##   (exchange icon -> ENDLESS_BOSS_PURCHASE_CHANGE_SHOP); the gifts board skin follows the pack index;
## - a bought pack (ENDLESS_BOSS_PURCHASE_BUY) waits as a roll: the forge button (count) -> ENDLESS_BOSS_PURCHASE_USE
##   -> the anvil animation (EndlessBossPaymentStickBoxWidget, skip button) -> the chest open popup -> the result popup
##   (EndlessBossPaymentResultPopup), its claim flies the gears to the equipment tab / the items to the bag;
## - the daily count ("rolls today N/limit"), max = comeback tomorrow.
## The payment of the boss offer (EndlessBossManager.beginOfferPayment) is another flow (EndlessBossOfferPopup).
## (The JS PopupBehavior / ProfileRenderer mixins do nothing for this tab: no back button, no currency labels.)
class_name EndlessBossPaymentLayer
extends EndlessBossTab

const LOG_TAG := "[EndlessBossPaymentLayer]"
## the token grid of _layoutRewards: columns per row, row height, item scale
const REWARDS_GRID_COLUMNS := 5
const REWARDS_ROW_HEIGHT := 110.0
const REWARDS_ITEM_SCALE := 1.0

var _manager: EndlessBossManager = null
var _data: EndlessBossPaymentData = null
var _inventory: EndlessBossInventoryData = null
## endless_boss.ResponsePurchaseUse of the roll running
var _rollResult = null
var _selectedPriceId := 0
## endless_boss.PurchasePack (+ "index") shown
var _selectedRollPack = null
var _btnRollEnabled := true
var _isMax := false
var _rollCost := 0
var _tokens: Array = []  # ItemCell[] in _layoutRewards
var _chests: Array = []  # ItemCell[] in _nodeChests
var _currencyIcon: ItemCell = null
var _exchangeOptions: Array = []  # Event33Data.RewardOption[]
var _exchangeSelectedId := 0
var _hintDelegate: ItemHintDelegate = null
var _changeRewardPopup: Event33Views.ChangeRewardPopup = null
var _enteredOnce := false

var _stickBoxWidget: EndlessBossPaymentStickBoxWidget = null
var _nodePay: EndlessBossPaymentNodePay = null
var _layoutChannel: EndlessBossPaymentPaymentChannel = null
var _gachaBoxHint: EndlessBossPaymentGachaHintWidget = null
var _resultPopup: EndlessBossPaymentResultPopup = null
var _chosenGear: EndlessBossGearItem = null


static func create() -> EndlessBossPaymentLayer:
	var l := EndlessBossPaymentLayer.new()
	l._build()
	return l


func _build() -> void:
	name = "EndlessBossPaymentLayer"
	syncAllChild(Ccs.EndlessBossPaymentLayer)
	EndlessBossUi.preferOwnNodes(self)
	_stickBoxWidget = EndlessBossPaymentStickBoxWidget.adoptFrom(ui("_stickBoxWidget"))
	_nodePay = EndlessBossPaymentNodePay.adoptFrom(ui("_nodePay"))
	_layoutChannel = EndlessBossPaymentPaymentChannel.new()
	_layoutChannel.adoptLayout(ui("_layoutChannel"))
	_gachaBoxHint = EndlessBossPaymentGachaHintWidget.adoptFrom(ui("_gachaBoxHint"))
	_resultPopup = EndlessBossPaymentResultPopup.adoptFrom(ui("_resultPopup"))
	_chosenGear = EndlessBossGearItem.adoptFrom(ui("_chosenGear"))
	# the adopted widgets are now the ones the name finds
	for w in [_stickBoxWidget, _nodePay, _layoutChannel, _gachaBoxHint, _resultPopup, _chosenGear]:
		_nodes[String(w.name)] = w
	_hintDelegate = ItemHintDelegate.new(self)
	_manager = EndlessBossManager.getInstance()
	_inventory = _manager.getData().getInventory()
	initUI()
	setData(_manager.getPaymentData())
	_manager.setPaymentLayer(self)


func initUI() -> void:
	_initEvents()
	_initNodePayment()
	_initChangeRewardPopup()
	_resultPopup.setItemHintDelegate(_hintDelegate)
	_resultPopup.visible = false
	_resultPopup.setHideCallback(_onClaimRewards)
	(ui("_layoutSkipShaking") as Control).visible = false
	(ui("_imgInventory") as CanvasItem).modulate.a = 0
	_gachaBoxHint.visible = false
	_tokens = []
	_chests = []
	_stickBoxWidget.setPopup(self)
	CCZOrder.setLocalZOrder(_chosenGear, 1)
	_chosenGear.setInShopPaymentState(true)


## Utility.adjustExpansionBackground: the background covers the tab, its aspect kept; the listeners
func _ready() -> void:
	var bg: Control = ui("_imgBackground")
	if bg is TextureRect:
		(bg as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_d = null): onProfileUpdated())
	EventBus.addListenerToNode(self, CustomEvent.PROFILE_UPDATED, func(_d = null): onProfileUpdated())
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_PAYMENT_PURCHASE_USE, onPurchaseUseResponse)
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_PAYMENT_PURCHASE_BUY, onPurchaseBuyResponse)
	_onEnterTransitionDidFinish.call_deferred()


## after the channel panel chose its default channel (its own deferred load runs first)
func _onEnterTransitionDidFinish() -> void:
	if not is_inside_tree():
		return
	_enteredOnce = true
	onSelectChannel(_nodePay.getChannel())
	syncRollBtnState()
	syncStickBoxWidgetState()
	syncChosenGear()


func _exit_tree() -> void:
	if _manager and _manager.getPaymentLayer() == self:
		_manager.setPaymentLayer(null)
	var layer = _endlessBossLayer
	if layer and is_instance_valid(layer) and layer.is_inside_tree() and not layer.is_queued_for_deletion():
		layer.onPaymentLayerExit()


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_layoutBtnRoll"), _requestRoll)
	GameUtils.initPressableWidget(ui("_btnSkip"), _skipAnim)


func _initNodePayment() -> void:
	_layoutChannel.setDelegate(self)
	_layoutChannel.loadChannels()


func _onGachaBoxClicked(target: Node) -> void:
	_gachaBoxHint.showAtTarget(target, EndlessBossPaymentGachaHintWidget.Type.Item)


func _onChestClicked(itemId: int) -> void:
	EndlessBossChestRatePopup.showPopupWithoutBuy(self, itemId)


func setManager(manager: EndlessBossManager) -> void:
	_manager = manager


func setData(data: EndlessBossPaymentData) -> void:
	_data = data
	_rollResult = null
	syncRollBtnState()
	syncStickBoxWidgetState()


func resetUI() -> void:
	_stickBoxWidget.reset()
	showUIElements()


func syncRollBtnState() -> void:
	if not _data:
		return
	_setRollState(_data.getTodayCnt(), _data.getLimitPerDay(), _data.getPaidPackIdMap())
	_setRollCountToday(_data.getTodayCnt(), _data.getLimitPerDay())


## a bought pack waits to be forged
func canRoll() -> bool:
	return _data != null and _data.getPaidPackIdMap().size() > 0


## can roll: the anvil table shown at full size; else the buy state, smaller and higher
func syncStickBoxWidgetState() -> void:
	if canRoll():
		_stickBoxWidget.setStateCanUse()
		_stickBoxWidget.scale = Vector2.ONE
		EventUiUtils.setY(_stickBoxWidget, 0)
	else:
		_stickBoxWidget.setStateBuy()
		_stickBoxWidget.scale = Vector2.ONE * 0.8
		EventUiUtils.setY(_stickBoxWidget, 252)


## max today: the forge button grayed; a bought pack: the forge button (+ the count); else the packs
func _setRollState(todayCnt: int, limitCnt: int, paidPackIdMap: Dictionary) -> void:
	var nodePayment: Control = ui("_nodePayment")
	var layoutBtnRoll: Control = ui("_layoutBtnRoll")
	var layoutRollAmount: Control = ui("_layoutRollAmount")
	var layoutGiftsHint: Control = ui("_layoutGiftsHint")
	_isMax = todayCnt >= limitCnt
	if _isMax:
		_setRollCost(0)
		disableBtnRoll()
		nodePayment.visible = false
		layoutBtnRoll.visible = true
		layoutRollAmount.visible = false
		layoutGiftsHint.visible = true
		return
	var paidPackIds := []
	for key in paidPackIdMap:
		paidPackIds.append(int(key))
	var rollCnt := paidPackIds.size()
	var nodePayVisible := rollCnt == 0
	nodePayment.visible = nodePayVisible
	layoutBtnRoll.visible = not nodePayVisible
	layoutGiftsHint.visible = nodePayVisible
	layoutRollAmount.visible = rollCnt > 0
	if rollCnt > 0:
		var pack = _data.getPurchasePack(paidPackIds[0])
		if pack:
			onSelectPricePack(pack)
		_setRollCost(0)
		highlightBtnRoll()
		(ui("_txtRollAmount") as Label).text = str(rollCnt)
	else:
		onSelectPriceId(_nodePay.getSelectedPriceId(), _nodePay.getPrice())


func _setRollCost(cost: int) -> void:
	_rollCost = cost
	var layoutBtnRoll: Control = ui("_layoutBtnRoll")
	if cost == 0:
		(ui("_layoutCost") as Control).visible = false
		EventUiUtils.setY(ui("_txtRoll"), layoutBtnRoll.size.y * 0.6)
	else:
		EndlessBossUi.stopTouchMe(layoutBtnRoll)
		EventUiUtils.setY(ui("_txtRoll"), layoutBtnRoll.size.y * 0.75)
		(ui("_layoutCost") as Control).visible = true
		(ui("_txtGemCost") as Label).text = str(cost)
		EndlessBossUi.alignCenterNodes((ui("_layoutCost") as Control).get_children(), 10)
		_updateTextCostColor()


## ProfileRenderer.syncGem: no currency label on this tab (the cost colour follows the gems)
func onProfileUpdated() -> void:
	if _rollCost > 0:
		_updateTextCostColor()


func _updateTextCostColor() -> void:
	var isEnough := EndlessBossUi.myGem() >= _rollCost
	LabelStyle.setTextColor(ui("_txtGemCost"), Color("#ffffff") if isEnough else Color("#ff7777"))


func highlightBtnRoll() -> void:
	var btn: Control = ui("_layoutBtnRoll")
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	EndlessBossUi.setAllChildGrayScaleEnabled(btn, false)
	EndlessBossUi.touchMe(btn)


func disableBtnRoll() -> void:
	var btn: Control = ui("_layoutBtnRoll")
	EndlessBossUi.setAllChildGrayScaleEnabled(btn, true)
	EndlessBossUi.stopTouchMe(btn)


func _setRollCountToday(todayCnt: int, limitPerDay: int) -> void:
	var s := Localization.text("txt_endless_boss_payment_roll_count_today") \
		.replace("{number}", "<font color=#ffff00 size=24> " + str(todayCnt) + "/" + str(limitPerDay) + "</font>")
	EndlessBossUi._setText(ui("_txtRollTodayCount"), s)


func _requestRoll() -> void:
	if _isMax:
		PopupManager.showPopupInform("txt_endless_boss_payment_comeback_tomorrow", "emo_2.png", true)
		return
	if _rollCost > 0 and _rollCost > EndlessBossUi.myGem():
		PopupManager.showPopupOutOfGem()
		return
	if not _btnRollEnabled:
		return
	if _selectedRollPack:
		_manager.getNetwork().sendPaymentPurchaseUseRequest(int(_selectedRollPack.packID))


func _skipAnim() -> void:
	_stickBoxWidget.skipAnim()
	(ui("_layoutSkipShaking") as Control).visible = false
	ProphecyManager.clientLog("EndlessBossPaymentSkipAnim")


func hideSkipBtn() -> void:
	(ui("_layoutSkipShaking") as Control).visible = false


func hideUIElements() -> void:
	EndlessBossUi.fadeOutThenHide(ui("_layoutElements"))


func showUIElements() -> void:
	EndlessBossUi.visibleThenFadeIn(ui("_layoutElements"))


## endless_boss.ResponsePurchaseBuy: a pack bought (money or gems) -> the forge button, the anvil pops
func onPurchaseBuyResponse(_response = null) -> void:
	syncRollBtnState()
	if canRoll():
		_stickBoxWidget.playCanUse()
		_stickBoxWidget.scale = Vector2.ONE
		EventUiUtils.setY(_stickBoxWidget, 0)


## endless_boss.ResponsePurchaseUse: the forge animation
func onPurchaseUseResponse(response) -> void:
	if not response:
		return
	_rollResult = response
	playRollAnim(response)
	_btnRollEnabled = false


func playRollAnim(response) -> void:
	_stickBoxWidget.playAnimRoll(response, _onRollDone)
	EndlessBossUi.visibleThenFadeIn(ui("_layoutSkipShaking"))
	hideUIElements()


func _onRollDone() -> void:
	EndlessBossUi.fadeOutThenHide(ui("_layoutSkipShaking"))
	syncRollBtnState()
	syncStickBoxWidgetState()
	showUIElements()
	showResultPopup()
	onSelectChannel(_nodePay.getChannel())


## the result popup claimed: the gears fly to the equipment tab, the items to the HUD / the bag
func _onClaimRewards() -> void:
	var gearItems := []
	var normalItems := []
	for widget in _resultPopup.getRewardWidgets():
		var itemID: int = widget.getID()
		var itemAmount: float = widget.getAmount()
		if EndlessBossUtils.isGearID(itemID) and widget.has_meta(&"gearData"):
			for i in int(itemAmount):
				gearItems.append(widget.get_meta(&"gearData"))
		else:
			normalItems.append(ItemGiftData.create(itemID, itemAmount))
	if _endlessBossLayer and is_instance_valid(_endlessBossLayer):
		_endlessBossLayer.animCollectItems(gearItems, normalItems, ui("_imgInventory"), self)
	_resultPopup.hide_popup()
	_btnRollEnabled = true
	showUIElements()
	syncRollBtnState()
	syncStickBoxWidgetState()


func showResultPopup() -> void:
	if not _rollResult:
		return
	_resultPopup.visible = true
	_resultPopup.setData(_rollResult)
	_resultPopup.setPriceId(int(_selectedRollPack.packID) if _selectedRollPack else 0)
	_resultPopup.show_popup()
	Sound.playSoundEffect(SoundEffects.prophecy_reward)


func canClose() -> bool:
	return true


# ──────────────────────── EndlessBossPaymentPaymentChannelDelegate ────────────────────────

func onSelectChannel(channel: int) -> void:
	_nodePay.setChannel(channel)


## the channel panel with 2+ channels
func updateChannelPanelVisible() -> void:
	if _layoutChannel.getChannelCnt() > 1:
		EventUiUtils.playTimeline(self, "ShowChannels")
	else:
		EventUiUtils.playTimeline(self, "HideChannels")


func onSelectPriceId(_priceId, _realPrice = 0) -> void:
	pass


## the pack shown: the anvil gem skin, the gear previews of its random pools, its gifts / tokens, the channels
func onSelectPricePack(pack) -> void:
	_selectedRollPack = pack
	if not pack:
		return
	_stickBoxWidget.onSelectPack(pack)
	if not _manager or not _data:
		return
	# (the JS also maps the chest pools but drops them: only the random pools of the gifts are previewed)
	var randomGiftIds := []
	for gift in pack.get("gifts", []):
		var id := int(gift.get("itemId", 0))
		if _data.isRandomItemID(id) and not randomGiftIds.has(id):
			randomGiftIds.append(id)
	_data.sendGearPreviewByRandomItemIDs(randomGiftIds)
	updateBonusToken()
	if float(pack.get("price", 0)):
		updateChannelPanelVisible()
	else:
		_layoutChannel.visible = false
	if int(pack.get("gemPrice", 0)):
		ProphecyManager.clientLog("EndlessBossPaymentViewGem")


## the gifts of the pack + the event tokens / the Gold-Gem choice of its price
func updateBonusToken() -> void:
	var price := _nodePay.getPrice()
	var pack = _selectedRollPack
	var packIndex := _nodePay.getIndex()
	var texturePath := "endless-boss-payment/token_slot_1.png"
	if packIndex >= 5:
		texturePath = "endless-boss-payment/token_slot_3.png"
	elif packIndex >= 3:
		texturePath = "endless-boss-payment/token_slot_2.png"
	# UIUtils.setImageTexture (the board keeps its size). The VN sheet has no token_slot_N frame (the JS keeps the
	# layout frame too)
	UIUtils.loadTexture(ui("_imgGiftsHintBg"), texturePath)
	for ui_ in _tokens + _chests:
		if is_instance_valid(ui_):
			ui_.queue_free()
	_tokens = []
	_chests = []
	_currencyIcon = null
	var layoutRewards: Control = ui("_layoutRewards")
	var nodeChests: Control = ui("_nodeChests")
	var gifts: Array = pack.get("gifts", []) if pack else []
	for gift in gifts:
		var itemId := int(gift.get("itemId", 0))
		var amount := float(gift.get("amount", 0))
		var isRandom := _data.isRandomItemID(itemId)
		var isChest := _data.isChestItemID(itemId)
		var cell := ItemCell.create()
		cell.setID(itemId)
		if isRandom:
			cell.getImgItem().visible = false
			var chest := EndlessBossGearChest.create()
			CCZOrder.addChild(cell, chest, -1)
			chest.position = Vector2(0, 10)  # Cocos (w / 2, h / 2 - 10): the cell origin is its centre
			chest.scale = Vector2.ONE * 0.3
			chest.setItemID(itemId)
			chest.playItemIdle()
		if isChest:
			cell.setItemSize(Vector2(217, 217))
			cell.getImgItem().visible = false
			var chestNew := EndlessBossGearChestNew.create()
			CCZOrder.addChild(cell, chestNew, -1)
			chestNew.position = Vector2.ZERO
			chestNew.scale = Vector2.ONE * 0.9
			chestNew.setItemID(itemId)
			_chosenGear.setPressedCallback(func(_it): _onChestClicked(itemId))
		cell.setAmount(floorf(amount))
		cell.scale = Vector2.ONE * REWARDS_ITEM_SCALE
		cell.setAlignVerticalCenter()
		GameUtils.initPressableWidget(cell._pnlBackground, func():
			if isRandom:
				_onGachaBoxClicked(cell)
			elif isChest:
				_onChestClicked(itemId)
				_chosenGear.setPressedCallback(func(_it): _onChestClicked(itemId))
			else:
				_showItemHint(itemId, cell))
		var txtAmount := cell.getTxtAmount()
		LabelStyle.setTextColor(txtAmount, Color("#FFFF00"))
		LabelStyle.enableOutline(txtAmount, Color("#000000"), 2)
		cell.setTxtAmountFontSize(50 if isChest else 30)
		if isChest:
			cell.setAmountY(cell.getContentSize().y * 0.1)
			if amount == 1:
				txtAmount.visible = false
		if not isRandom and not isChest:
			var glow := RewardGlow.create()
			glow.scale = Vector2(0.4, 0.4)
			CCZOrder.addChild(cell, glow, -1)
			glow.position = Vector2(0, 7)
			glow.playIdle()
		if isChest:
			_chests.append(cell)
			nodeChests.add_child(cell)
		else:
			_tokens.append(cell)
			layoutRewards.add_child(cell)
	if price:
		var channel := _nodePay.getChannel()
		var rate := ShopModuleData.getInstance().getTokenRate(channel)
		var M := Event15Utils.GIFT_BUNDLE_MARKER_ID
		var ignoreNerfToken := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN,
			-1, M.OFFER_1ST, M.EVENT25_MILESTONE]
		for token in Event15Utils.getListTokenEvent(price, channel):
			var item := ItemCell.create()
			var itemId: int = int(token["id"]) if int(token["id"]) > 0 else int(token.get("extraId", 0))
			var amount: float = token["amount"] if ignoreNerfToken.has(itemId) else floorf(token["amount"] * rate)
			var iconScale := Event15Utils.GIFT_BUNDLE_ICON_INNER_SCALE if Event15Utils.isGiftBundleMarker(itemId) else 0.6
			if token.has("icon"):
				item.setIcon(token["icon"], iconScale, itemId)
			else:
				item.setID(itemId)
			Event15Utils.attachBundleOverlayIcon(item, token)
			item.setAmount(floorf(amount))
			item.scale = Vector2.ONE * REWARDS_ITEM_SCALE
			item.setAlignVerticalCenter()
			GameUtils.initPressableWidget(item._pnlBackground, func(): _showItemHint(itemId, item))
			_tokens.append(item)
			layoutRewards.add_child(item)
	if _tokens.size() > 0 and price:
		addCurrencyIcon()
	_relayoutBonusItem(_tokens, _chests)


func _showItemHint(itemId: int, node: CanvasItem) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 0, node)


## the Gold / Gem the price would give in the normal Gold / Gem shop of the channel, the chosen one shown
func addCurrencyIcon() -> void:
	var realPrice := _nodePay.getPrice()
	var currencyIds := _data.getCurrencyIds()
	var selectedCurrencyId := _data.getCurrencyId()
	if currencyIds.is_empty():
		return
	var options := []
	var selected = null
	for cid in currencyIds:
		var id := int(cid)
		var shopData := ShopModule.getInstance().getCacheShopData(id)
		var shopChannel := shopData.getChannelInfo(_nodePay.getChannel()) if shopData else null
		var shopPack := shopChannel.getMinPackForPrice(realPrice) if shopChannel else null
		if shopPack == null:
			continue
		var option := Event33Data.RewardOption.create3(id, shopPack.getValueAmount(), false)
		options.append(option)
		if id == selectedCurrencyId:
			selected = option
	if options.is_empty() or selected == null:
		return
	var icon := _createBtnItemExchange(options, selectedCurrencyId)
	icon.setID(selectedCurrencyId)
	icon.setAmount(selected.getAmount())
	icon.scale = Vector2.ONE * REWARDS_ITEM_SCALE
	icon.setAlignVerticalCenter()
	# the id read on the tap: the arrow changes Gold / Gem
	GameUtils.initPressableWidget(icon._pnlBackground, func(): _showItemHint(icon.getID(), icon))
	_currencyIcon = icon
	_tokens.append(icon)
	(ui("_layoutRewards") as Control).add_child(icon)


# ──────────────────────── ExchangeItemBehavior ────────────────────────

func getExchangeIcon() -> ItemCell:
	return _currencyIcon if is_instance_valid(_currencyIcon) else null


func _initChangeRewardPopup() -> void:
	var placeholder: Control = load(Ccs.CCChangeRewardPopup).instantiate()
	placeholder.name = "_changeRewardPopup"
	_rootNode.add_child(placeholder)
	_changeRewardPopup = Event33Views.ChangeRewardPopup.adoptFrom(placeholder)
	_changeRewardPopup.setOnDoneCallback(_onChangeReward)
	_changeRewardPopup.visible = false
	CCZOrder.setLocalZOrder(_changeRewardPopup, 100)


## ItemCellExchange: the item + the change arrow (its options, the selected one)
func _createBtnItemExchange(options: Array, selectedId: int) -> ItemCell:
	var icon := ItemCell.create()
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


## the Gold / Gem choice sent to the server (ENDLESS_BOSS_PURCHASE_CHANGE_SHOP)
func _onChangeReward(_slotId: int, selectedItemId: int, optionWidget) -> void:
	var icon := getExchangeIcon()
	var itemId: int = optionWidget.getItemId()
	if icon:
		icon.setID(itemId)
		icon.setAmount(ceilf(optionWidget.getItemAmount()))
		icon.setAlignVerticalCenter()
	_exchangeSelectedId = selectedItemId
	_changeRewardPopup.hide_popup()
	_data.setCurrencyId(itemId)
	_manager.getNetwork().sendPaymentPurchaseChangeShopRequest(itemId)


## the chests in a row under the board; the tokens in a grid in _layoutRewards; the chosen gear left of them
## (centred without tokens)
func _relayoutBonusItem(tokens: Array, chests: Array) -> void:
	var chestDx := 220.0 if chests.size() <= 2 else 200.0
	EventUiUtils.layoutHorizontal(chests, Vector2.ZERO, chestDx)
	_layoutTokensGrid(tokens)
	(ui("_imgPlus") as Control).visible = tokens.size() > 0
	(ui("_layoutRewards") as Control).visible = tokens.size() > 0
	var parentW := (_chosenGear.get_parent() as Control).size.x
	EventUiUtils.setX(_chosenGear, parentW * (0.165 if tokens.size() > 0 else 0.5))


## rows of up to REWARDS_GRID_COLUMNS tokens, centred in _layoutRewards
func _layoutTokensGrid(tokens: Array) -> void:
	if tokens.is_empty():
		return
	var layoutRewards: Control = ui("_layoutRewards")
	var dx := layoutRewards.size.x / REWARDS_GRID_COLUMNS
	EventUiUtils.layoutGrid(tokens, layoutRewards.size * 0.5, dx, REWARDS_ROW_HEIGHT, REWARDS_GRID_COLUMNS)


## the gear type the forge chests give (Rarity01 preview)
func syncChosenGear() -> void:
	var chosenGearType := _manager.getPaymentData().getChosenGear()
	var gearData := _inventory.createPreviewGearData(chosenGearType, ProtoEnum.endless_boss.Rarity.Rarity01)
	_chosenGear.setData(chosenGearType, gearData)


# ──────────────────────── tests ────────────────────────

func getNodePay() -> EndlessBossPaymentNodePay: return _nodePay
func getChannelPanel() -> EndlessBossPaymentPaymentChannel: return _layoutChannel
func getStickBoxWidget() -> EndlessBossPaymentStickBoxWidget: return _stickBoxWidget
func getGachaBoxHint() -> EndlessBossPaymentGachaHintWidget: return _gachaBoxHint
func getResultPopup() -> EndlessBossPaymentResultPopup: return _resultPopup
func getChosenGear() -> EndlessBossGearItem: return _chosenGear
func getTokens() -> Array: return _tokens
func getChests() -> Array: return _chests
func getSelectedRollPack(): return _selectedRollPack
func isMax() -> bool: return _isMax
func getImgInventory() -> Control: return ui("_imgInventory")


# ──────────────────────── EndlessBossPaymentRewardGlow ────────────────────────

## the glow behind a gift of the board (its Idle timeline forever)
class RewardGlow extends BaseNode:
	static func create() -> RewardGlow:
		var g := RewardGlow.new()
		g.syncAllChild(Ccs.EndlessBossPaymentRewardGlow)
		g.size = Vector2.ZERO
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(g._rootNode)
		return g

	func playIdle() -> void:
		EventUiUtils.playTimeline(self, "Idle", 0)
