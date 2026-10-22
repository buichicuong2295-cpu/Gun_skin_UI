## EndlessBossOfferPopup — ported from src/game/endless-boss/view/home/EndlessBossOfferPopup.js (+ PopupBehavior,
## ItemHintDelegate, ExchangeItemBehavior; layout Ccs.EndlessBossOfferPopup) The boss offer ("Ưu đãi nâng cấp"),
## opened from EndlessBossOfferIcon or auto shown once after a lose / time out. It only renders the offer data:
## - the main frame: the gear of offer.rewards (EndlessBossGearItem, "Lv.X" = offer.gear.level), its name with the
##   rarity, the description + stats at the offer level (txt_stat_desc, the stats = the GearPreview max buffs);
## - "gifts": the other rewards (Pearl...), the event tokens of the payment (Event15Utils.getListTokenEvent), the
##   Gold / Gem payment reward (one of 2, the amount of the normal Gold / Gem pack; an exchange icon, the
##   ChangeRewardPopup is Event33Views.ChangeRewardPopup as in ProphecyOfferPopup);
## - a fixed price: no price arrows, only the pay channel panel (EndlessBossOfferPaymentChannel).
## Pay: the Gold / Gem choice sent again + the offer payment begun (EndlessBossManager.beginOfferPayment), then
## PaymentQuickPayAPI.onPay on SHOP_OFFER (ZaloPay asks first). Paid (OFFER_PAID_EVENT): the gear + Pearl claim popup
## (EndlessBossShopBuyResultPopup), they fly on "Claim", then the popup closes.
## (A tap on the black layer closes it, no back key: the JS PopupBehavior binds the black layer instead.)
class_name EndlessBossOfferPopup
extends PopupBehavior

const LOG_TAG := "[EndlessBossOfferPopup]"
const POPUP_NAME := "EndlessBossOfferPopup"
const Z_ORDER := 1000
const GIFT_SCALE := 0.9

var _offer: Dictionary = {}
var _price := 0.0
var _remainSeconds := 0
var _pack: PaymentPackageInfo = null
var _channel := -1
var _gifts: Array = []  # ItemCell[]
var _paymentRewardIcon: ItemCell = null
## the exchange icon options (Event33Data.RewardOption[]) / the selected item
var _exchangeOptions: Array = []
var _exchangeSelectedId := 0
var _gridViewStats: GridView = null
## paid: the popup waits for "Claim" on the result popup, then closes
var _isPaid := false
var _gearItem: EndlessBossGearItem = null
var _layoutChannel: EndlessBossOfferPaymentChannel = null
var _hintDelegate: ItemHintDelegate = null
var _changeRewardPopup: Event33Views.ChangeRewardPopup = null
var _timer: Timer = null
var _claimPopup: EndlessBossShopBuyResultPopup = null


static func create(offer: Dictionary) -> EndlessBossOfferPopup:
	var p := EndlessBossOfferPopup.new()
	p._build(offer)
	return p


## on the boss layer (else the popup parent); none if already open
static func showPopup(offer) -> EndlessBossOfferPopup:
	if not (offer is Dictionary):
		return null
	var parent = EndlessBossManager.getInstance().getLayer()
	if parent == null or not is_instance_valid(parent):
		parent = PopupManager.getParentForPopup()
	if parent == null or not is_instance_valid(parent):
		return null
	var old = parent.get_node_or_null(NodePath(POPUP_NAME))
	if old and is_instance_valid(old) and not old.is_queued_for_deletion():
		return null
	var popup := create(offer)
	PopupManager.showLayer(popup, POPUP_NAME, parent)
	return popup


func _build(offer: Dictionary) -> void:
	_offer = offer
	name = POPUP_NAME
	syncAllChild(Ccs.EndlessBossOfferPopup)
	EndlessBossUi.preferOwnNodes(self)
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initPopup(0)
	# the black layer of the layout closes it (the JS PopupBehavior binds it instead of the back key)
	if _bgr:
		_bgr.queue_free()
		_bgr = null
	var black: Control = ui("_layoutBlack")
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	black.gui_input.connect(_onTapRelease.bind(_onBtnCloseClicked))
	# _root covers the screen without taking touches: the popup frame takes them, else a tap on the popup body
	# falls on _layoutBlack and closes it
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_imgTitle") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_gearItem = EndlessBossGearItem.adoptFrom(ui("_gearItem"))
	var channelPlaceholder: Control = ui("_layoutChannel")
	_layoutChannel = EndlessBossOfferPaymentChannel.new()
	_layoutChannel.adoptLayout(channelPlaceholder)
	_hintDelegate = ItemHintDelegate.new(self)
	_initChangeRewardPopup()
	(ui("_txtRewardTitle") as Label).text = Localization.text("txt_endless_boss_offer_gifts")
	GameUtils.initPressableWidget(ui("_layoutPay"), _onPayClicked)
	_gridViewStats = GridView.create(1)
	_gridViewStats.setMargin(0)
	(ui("_layoutStats") as Control).add_child(_gridViewStats)
	EventBus.addListenerToNode(self, EndlessBossManager.OFFER_UPDATED_EVENT, func(_d = null): _onOfferUpdated())
	EventBus.addListenerToNode(self, EndlessBossManager.OFFER_PAID_EVENT, _onOfferPaid)


func ovr_rootNode() -> Control:
	return ui("_root")


## (no back key, see the header)
func _unhandled_input(_event: InputEvent) -> void:
	pass


## the offer data once in the tree (the anchored layouts have their sizes, the channels need the tree)
func _ready() -> void:
	super()
	_initOfferData()


## the offer changed (a new list, paid, the Gold / Gem choice refused, GearPreview came): another offer or none ->
## closed, the same -> the gear + gifts drawn again
func _onOfferUpdated() -> void:
	if _isPaid:
		return
	var offer = EndlessBossManager.getInstance().getOffer()
	if offer == null or int(offer.get("offerID", 0)) != int(_offer.get("offerID", 0)):
		_close()
		return
	_offer = offer
	_initGear()
	_updateGifts()


func _initOfferData() -> void:
	_price = float(_offer.get("price", 0))
	_initGear()
	_remainSeconds = ProphecyOfferIcon.remainSecondsOf(_offer)
	_updateTimerText()
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tickCountdown)
	_timer.autostart = true
	add_child(_timer)
	_layoutChannel.setPrice(_price)
	_layoutChannel.setSelectCallback(_onSelectChannel)
	_layoutChannel.loadChannels()
	_onSelectChannel(_layoutChannel.getSelectedChannel())


## the gear reward of the offer ({itemId, amount}) or null
func _getGearReward():
	for gift in _offer.get("rewards", []):
		if EndlessBossUtils.isGearID(int(gift.get("itemId", 0))):
			return gift
	return null


func _initGear() -> void:
	var gift = _getGearReward()
	var config = EndlessBossUtils.getGearAndRarityConfig(int(gift.itemId)) if gift else null
	(ui("_imgItemFrame") as Control).visible = config != null
	if not config:
		return
	var gear: Dictionary = _offer.get("gear", {})
	_gearItem.setData(config.gearConfig.type, {"rarity": config.rarityConfig.type, "level": int(gear.get("level", 1))})
	(ui("_txtGearTitle") as Label).text = EndlessBossUtils.getGearWithRarityName(int(gift.itemId))
	_initStats(EndlessBossManager.getInstance().offerGearBuffs(_offer))


## as EndlessBossGearPopup: one stat line per buff + the stat names in txt_stat_desc. Only the offer level, no next
## level column
func _initStats(buffs: Array) -> void:
	var cells := []
	# a new line right after {stat1} (instead of the space; Thai has no space: \s*)
	var re := RegEx.create_from_string("\\{stat1\\}\\s*")
	var strDesc := re.sub(Localization.text("txt_stat_desc"), "{stat1}\n")
	for idx in buffs.size():
		var buff = buffs[idx]
		var config = EndlessBossConfig.EBStat.getConfig(int(buff.type))
		if config == null:
			continue
		var cell := EndlessBossStatItem.create(8)
		cell.setData(config, float(buff.value), 0, true)
		cells.append(cell)
		var strStatName: String = EndlessBossUtils.richImage(config.img, 0.7) + Localization.text("txt_" + config.name)
		strDesc = strDesc.replace("{stat%d}" % (idx + 1), " " + strStatName)
	EndlessBossUi.setGridCells(_gridViewStats, cells)
	_centerStats.call_deferred()
	EndlessBossUi._setText(ui("_txtGearDesc"), HtmlText.richTextStrToHtmlStr(strDesc))


func _centerStats() -> void:
	if not is_instance_valid(_gridViewStats):
		return
	var host: Control = ui("_layoutStats")
	_gridViewStats.position = (host.size - _gridViewStats.size) * 0.5


func _onSelectChannel(channel: int) -> void:
	_channel = channel
	var shopData := ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var channelInfo := shopData.getChannelInfo(_channel) if shopData and _channel >= 0 else null
	_pack = channelInfo.getMinPackForPrice(_price) if channelInfo else null
	_updatePayButton()
	_updateGifts()


func _updatePayButton() -> void:
	# price 0: the server says the user can't buy this offer (VN only for now)
	(ui("_layoutPay") as Control).visible = _price > 0
	(ui("_txtPrice") as Label).text = _pack.getPriceText() if _pack else MeowUtils.formatNumber(_price, 13)
	var bonusPercent := float(_offer.get("bonusPercent", 0))
	(ui("_imgBonus") as Control).visible = bonusPercent > 0
	(ui("_txtBonusPercent") as Label).text = "+" + _num(bonusPercent) + "%"


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)


## "gifts": the rewards other than the gear -> the event tokens -> the Gold / Gem choice last (as
## EndlessBossPaymentLayer.updateBonusToken)
func _updateGifts() -> void:
	for g in _gifts:
		if is_instance_valid(g):
			g.queue_free()
	_gifts = []
	_paymentRewardIcon = null
	var gearReward = _getGearReward()
	for gift in _offer.get("rewards", []):
		if gift == gearReward:
			continue
		var item := ItemCell.create()
		item.setID(int(gift.itemId))
		_addGift(item, int(gift.itemId), float(gift.amount))
	_addTokens()
	_addPaymentRewardIcon()
	(ui("_imgRewardFrame") as Control).visible = not _gifts.is_empty()
	var layout: Control = ui("_layoutRewards")
	EventUiUtils.layoutHorizontal(_gifts, layout.size * 0.5, 90 * GIFT_SCALE)


func _addGift(item: ItemCell, itemId: int, amount: float) -> void:
	item.setAmount(floorf(amount))
	item.setAlignVerticalCenter()
	item.scale = Vector2.ONE * GIFT_SCALE
	# the id read on the tap: the Gold / Gem icon changes with its arrow
	item.setItemTouchCallback(true, func(sender: Control, _type: int):
		var id := item.getID() if item.getID() else itemId
		_hintDelegate.showItemHintAtNode(id, 0, sender, 20))
	_gifts.append(item)
	(ui("_layoutRewards") as Control).add_child(item)


## the Gold / Gem amount of the normal Gold / Gem pack at the price really charged (as ProphecyOfferPopup)
func _addPaymentRewardIcon() -> void:
	var itemIds: Array = _offer.get("paymentRewardItemIds", [])
	if itemIds.is_empty() or _pack == null:
		return
	var realPrice := _pack.getPrice()
	var options := []
	for itemId in itemIds:
		var shopData := ShopModule.getInstance().getCacheShopData(int(itemId))
		var shopChannel := shopData.getChannelInfo(_channel) if shopData else null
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
	_paymentRewardIcon = icon
	_addGift(icon, selected.getID(), selected.getAmount())


func _addTokens() -> void:
	if _channel < 0:
		return
	var rate := ShopModuleData.getInstance().getTokenRate(_channel)
	var tokens := Event15Utils.getListTokenEvent(_price, _channel)
	var M := Event15Utils.GIFT_BUNDLE_MARKER_ID
	var ignoreNerfToken := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN,
		-1, M.OFFER_1ST, M.EVENT25_MILESTONE]
	for token in tokens:
		var item := ItemCell.create()
		var itemId: int = int(token["id"]) if int(token["id"]) > 0 else int(token.get("extraId", 0))
		var amount: float = token["amount"] if ignoreNerfToken.has(itemId) else floorf(token["amount"] * rate)
		var iconScale := Event15Utils.GIFT_BUNDLE_ICON_INNER_SCALE if Event15Utils.isGiftBundleMarker(itemId) else 0.6
		if token.has("icon"):
			item.setIcon(token["icon"], iconScale, itemId)
		else:
			item.setID(itemId)
		Event15Utils.attachBundleOverlayIcon(item, token)
		_addGift(item, itemId, amount)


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


## the Gold / Gem choice sent to the server (taken only while the contract is PENDING)
func _onChangeReward(_slotId: int, selectedItemId: int, optionWidget) -> void:
	_changeRewardPopup.hide_popup()
	var itemId: int = optionWidget.getItemId()
	var icon := getExchangeIcon()
	if icon == null or itemId == int(_offer.get("selectedPaymentRewardItemId", 0)):
		return
	icon.setID(itemId)
	icon.setAmount(ceilf(optionWidget.getItemAmount()))
	icon.setAlignVerticalCenter()
	_exchangeSelectedId = selectedItemId
	_offer["selectedPaymentRewardItemId"] = itemId
	EndlessBossManager.getInstance().selectOfferPaymentReward(itemId)


# ──────────────────────── pay ────────────────────────

## as ProphecyOfferPopup: the Gold / Gem choice, the ZLP confirm, then the SHOP_OFFER payment
func _onPayClicked() -> void:
	# fake offer: no server / IAP, the payment success played to test the claim popup + the flights
	if EndlessBossOfferFakeData.isEnabled():
		_onFakePaySuccess()
		return
	var pack := _pack
	var channel := _channel
	var offerID := int(_offer.get("offerID", 0))
	if _price <= 0 or pack == null or channel < 0:
		print(LOG_TAG, " no payment pack for offer ", offerID, " ", channel)
		return
	var callback := func():
		# beginOfferPayment sends the Gold / Gem choice again BEFORE the channel request: the server learns the next
		# IAP is the boss offer one (the IAP carries no offerID). Paid -> _onOfferPaid shows the gifts + flights
		if not EndlessBossManager.getInstance().beginOfferPayment(offerID, pack.getPrice()):
			_close()
			return
		PaymentQuickPayAPI.onPay(self, pack, channel, ShopConstant.SHOP_TYPE.SHOP_OFFER)
	if channel != ShopConstant.CHANNEL.ZLP:
		callback.call()
		return
	# every ZLP pay button asks first (as EndlessBossPaymentButtonPay)
	var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", pack.getPriceText())
	message = message.replace(" @currency@", "").replace("@shopType@", Localization.text("txt_endless_boss_payment"))
	ShopModule.getInstance().showPopupConfirmZLP(message, "icon_endless_boss_payment", callback, pack.getPrice())


## the offer paid (fired before OFFER_UPDATED_EVENT). The server sends only the Gold / Gem + event tokens + VIP bonus
## in cmd.gifts (ShopModule shows them); the gear and the Pearl go straight to the boss inventory, not in cmd.gifts:
## the claim popup here shows the gear + Pearl only. The 2 shared popups of ShopModule come on top later.
func _onOfferPaid(offer) -> void:
	if _isPaid or not (offer is Dictionary) or int(offer.get("offerID", 0)) != int(_offer.get("offerID", 0)):
		return
	_isPaid = true
	if _timer:
		_timer.stop()
	_showClaimPopup()


func _showClaimPopup() -> void:
	var gears := _buildClaimGears()
	var items := _buildClaimItems()
	var parent := get_parent()
	if parent == null:
		_close()
		return
	var popup := EndlessBossShopBuyResultPopup.create()
	PopupManager.showLayer(popup, "EndlessBossShopBuyResultPopup", parent)
	# same parent: after this popup in the tree (the JS z order Z_ORDER + 1)
	popup.setKeepOnHide(false)
	popup.hideShareButton()
	popup.setRewards(gears, items)
	# the hide callback runs when the popup starts hiding: the gifts fly right on "Claim"
	popup.setHideCallback(_onClaimRewards.bind(gears, items))
	_claimPopup = popup


## the offer gear(s), built from the offer.gear snapshot (the server returns no inventory id)
func _buildClaimGears() -> Array:
	var gift = _getGearReward()
	var config = EndlessBossUtils.getGearAndRarityConfig(int(gift.itemId)) if gift else null
	if not config:
		return []
	var manager := EndlessBossManager.getInstance()
	var inventory := manager.getData().getInventory()
	var gear: Dictionary = _offer.get("gear", {})
	var gears := []
	for i in maxi(1, int(gift.amount)):
		var gearData := inventory.createPreviewGearData(config.gearConfig.type, config.rarityConfig.type,
			manager.offerGearBuffs(_offer), int(gear.get("level", 1)))
		if gearData:
			gears.append(gearData)
	return gears


## the normal gifts: the other offer rewards (Pearl...) only, boss items only (the rest is in cmd.gifts: the shared
## ShopModule popup shows it)
func _buildClaimItems() -> Array:
	var gearReward = _getGearReward()
	var out := []
	for gift in _offer.get("rewards", []):
		if gift == gearReward or float(gift.amount) <= 0 or not EndlessBossUtils.isEndlessBossItem(int(gift.itemId)):
			continue
		out.append({"itemId": int(gift.itemId), "amount": floorf(float(gift.amount))})
	return out


func _onClaimRewards(gears: Array, items: Array) -> void:
	var layer = EndlessBossManager.getInstance().getLayer()
	if layer:
		# the normal gifts fly to the Home inventory bag like the milestone / shop gifts (none: no flight)
		var homeTab = layer.getHomeTab()
		var homeInventory = homeTab.getImgInventory() if homeTab else null
		var normalItems := []
		for it in items:
			normalItems.append(ItemGiftData.create(it.itemId, it.amount))
		layer.animCollectItems(gears, normalItems, homeInventory, homeTab if homeInventory else null)
	_close()


func _onFakePaySuccess() -> void:
	var manager := EndlessBossManager.getInstance()
	if not manager.beginOfferPayment(int(_offer.get("offerID", 0)), _price):
		_close()
		return
	manager.onOfferPaymentSuccess(_price)


func _tickCountdown() -> void:
	if _isPaid:
		return
	_remainSeconds = maxi(0, _remainSeconds - 1)
	_updateTimerText()
	if _remainSeconds > 0:
		return
	_timer.stop()
	_close()


func _updateTimerText() -> void:
	(ui("_txtTimer") as Label).text = TimeUtil.formatCountdownTime(_remainSeconds)


func _onHide() -> void:
	if _timer:
		_timer.stop()
	super()


# ──────────────────────── tests ────────────────────────

func getGifts() -> Array: return _gifts
func getPack() -> PaymentPackageInfo: return _pack
func getChannel() -> int: return _channel
func getGearItem() -> EndlessBossGearItem: return _gearItem
func getStatCells() -> Array: return _gridViewStats.getCells()
func getClaimPopup() -> EndlessBossShopBuyResultPopup: return _claimPopup
func isPaid() -> bool: return _isPaid
func getPaymentRewardIcon() -> ItemCell: return getExchangeIcon()
