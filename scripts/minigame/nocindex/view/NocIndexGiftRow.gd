## NocIndexGiftRow — ported from src/game/mini-game/menu/nocindex/view/funding/NocIndexGiftRowBehavior.js (a mixin
## in the JS; a helper the host holds here). The gifts of the picked funding pack: the main gift (the candles) + the
## row of bonus gifts (mRP, the event tokens, the Gold / Gem selector of the pack). Shared by NocIndexFundingTab and
## NocIndexOfferPopup. While the NocIndex offer runs, its gifts for the pack's price tier (getRewardsForPack) are merged
## in (the same item adds up), those amounts in the offer colour.
## Host hooks (Callables, optional): splitGiftItems(pack, paymentPackage) -> {main, items} (the funding tab moves the
## offer candles to its offer icon), refreshMainGift(item) (the offer popup has a layout cell), mainGiftParent (the
## node the main gift cell stands on; null = none).
## The Gold / Gem selector (ExchangeItemBehavior / ItemCellExchange): an ItemCell + change arrow, the choice board is
## Event33Views.ChangeRewardPopup on the CCChangeRewardPopup layout (as ProphecyOfferPopup); a pick sends
## NocIndex SelectPaymentReward and syncs the offer's pick (syncOfferPaymentReward).
class_name NocIndexGiftRow
extends RefCounted

const MAIN_GIFT_CELL_SIZE := Vector2(150, 150)
const MAIN_GIFT_ICON := "icons/icon_token_big.png"
const MAIN_GIFT_OFFSET_Y := 45.0
const MAIN_GIFT_FONT_SIZE := 45
const GIFT_CELL_SIZE := Vector2(76, 76)
const GIFT_CELL_FEW := 3
const GIFT_CELL_GAP := 92.0
const GIFT_CELL_GAP_DENSE := 74.0
const GIFT_HINT_HEIGHT := 90.0
const GIFT_HINT_PADDING := 40.0
const GIFT_HINT_MAX_WIDTH := 620.0
const HINT_AUTO_HIDE := -1
const HINT_OFFSET_Y := 30
const AMOUNT_COLOR := Color("#FFF700")
const AMOUNT_OUTLINE := Color("#A11300")
## the amounts with the offer gift added (mockup "x9.7K" green), until the art fixes the colour
const OFFER_AMOUNT_COLOR := Color("#7CFF3A")
const OFFER_AMOUNT_OUTLINE := Color("#1F5C12")

var _layoutGiftsHint: Control = null
var _nodePay: NocIndexNodePay = null
var _hintDelegate: ItemHintDelegate = null
var _popupParent: Control = null
var mainGiftParent: Control = null
var splitGiftItems: Callable = Callable()
var refreshMainGift: Callable = Callable()

var _giftCells: Array = []  # ItemCell[]
var _paymentRewardCell: ItemCell = null
var _mainGiftCell: ItemCell = null
var _exchangeOptions: Array = []  # Event33Data.RewardOption[]
var _exchangeSelectedId := 0
var _changeRewardPopup: Event33Views.ChangeRewardPopup = null


## popupParent: where the Gold / Gem choice board goes (above the row)
func _init(layoutGiftsHint: Control, nodePay: NocIndexNodePay, hintDelegate: ItemHintDelegate, popupParent: Control) -> void:
	_layoutGiftsHint = layoutGiftsHint
	_nodePay = nodePay
	_hintDelegate = hintDelegate
	_popupParent = popupParent


func getGiftCells() -> Array: return _giftCells
func getMainGiftCell() -> ItemCell: return _mainGiftCell if is_instance_valid(_mainGiftCell) else null
func getExchangeIcon() -> ItemCell: return _paymentRewardCell if is_instance_valid(_paymentRewardCell) else null
func getExchangeOptions() -> Array: return _exchangeOptions


## the row of the picked pack (the selected button of the host's NocIndexNodePay)
func refreshSelectedPack() -> void:
	var btn := _nodePay.getSelectedButton() if is_instance_valid(_nodePay) else null
	refresh(btn.getPack() if btn else null, btn.getNocIndexPack() if btn else null)


## pack: PaymentPackageInfo; paymentPackage: its NocIndex tier (looked up when null)
func refresh(pack: PaymentPackageInfo, paymentPackage = null) -> void:
	if not is_instance_valid(_layoutGiftsHint):
		return
	for c in _giftCells:
		if is_instance_valid(c):
			c.queue_free()
	_giftCells = []
	_paymentRewardCell = null
	if pack == null:
		_refreshMainGift(null)
		return
	if paymentPackage == null:
		paymentPackage = NocIndexData.getInstance().getPaymentPackageForPack(pack)
	var split: Dictionary = splitGiftItems.call(pack, paymentPackage) if splitGiftItems.is_valid() \
		else defaultSplitGiftItems(pack, paymentPackage)
	_refreshMainGift(split.get("main"))
	for item in split.get("items", []):
		var cell := ItemCell.create()
		var itemId := int(item.id)
		if item.has("icon"):
			cell.setIcon(item.icon, 0.6, itemId)
			cell._id = itemId
			Event15Utils.attachBundleOverlayIcon(cell, item.get("overlayIcon", ""))
		else:
			cell.setID(itemId)
		cell.setAmount(item.amount)
		cell.setItemSize(GIFT_CELL_SIZE)
		if item.has("icon"):
			_applyIconOverride(cell, item.icon, GIFT_CELL_SIZE)
		_bindGiftHint(cell, itemId)
		_applyGiftAmountStyle(cell, item.get("fromOffer", false))
		_layoutGiftsHint.add_child(cell)
		_giftCells.append(cell)
	var options := _getPaymentRewardOptions(pack, paymentPackage)
	if not options.is_empty():
		var selectedId := getSelectedPaymentRewardItemId()
		var selected = options[0]
		for o in options:
			if o.getID() == selectedId:
				selected = o
		var selector := _createBtnItemExchange(options, selected.getID())
		selector.setID(selected.getID())
		selector.setAmount(selected.getAmount())
		selector.setItemSize(GIFT_CELL_SIZE)
		# Cocos keeps the arrow at its distance from the panel's bottom-left through the resize; here it kept the
		# top-left one (it fell over the amount): placed again on the new size
		var arrow := selector._pnlBackground.get_node_or_null("_exchangeBtn") as Control
		if arrow:
			EventUiUtils.setPos(arrow, GIFT_CELL_SIZE * 0.7)
		_applyGiftAmountStyle(selector)
		_paymentRewardCell = selector
		_layoutGiftsHint.add_child(selector)
		_giftCells.append(selector)
	_syncGiftAmountFontSize()
	_relayoutGiftCells()


## the funding pack's gifts + the offer's (when the pack is eligible), the candles split off as the main gift
static func defaultSplitGiftItems(pack: PaymentPackageInfo, paymentPackage) -> Dictionary:
	var items := buildBonusItems(pack, paymentPackage, NocIndexManager.getInstance().getOffer())
	return splitMain(items)


## {main: the candle item or null, items: the others}
static func splitMain(items: Array) -> Dictionary:
	var main = null
	var others := []
	for item in items:
		if int(item.id) == NocIndexConstants.CandleItemId:
			main = item
		else:
			others.append(item)
	return {main = main, items = others}


func _refreshMainGift(item) -> void:
	if refreshMainGift.is_valid():
		refreshMainGift.call(item)
		return
	if not is_instance_valid(mainGiftParent):
		return
	if is_instance_valid(_mainGiftCell):
		_mainGiftCell.queue_free()
	_mainGiftCell = null
	if item == null or not (float(item.amount) > 0):
		return
	var cell := ItemCell.create()
	cell.setID(int(item.id))
	cell.setAmount(item.amount)
	cell.setItemSize(MAIN_GIFT_CELL_SIZE)
	if int(item.id) == NocIndexConstants.CandleItemId:
		_applyIconOverride(cell, MAIN_GIFT_ICON, MAIN_GIFT_CELL_SIZE)
	_applyGiftAmountStyle(cell, item.get("fromOffer", false))
	_bindGiftHint(cell, int(item.id))
	# the default font of the row is reset by setItemSize: the main cell's is bigger, fitted again
	var txt := cell.getTxtAmount()
	if is_instance_valid(txt):
		LabelStyle.setFontSize(txt, MAIN_GIFT_FONT_SIZE)
		txt.set_meta(&"_defaultFontSize", MAIN_GIFT_FONT_SIZE)
		TextUtils.fitTextWidth(txt, MAIN_GIFT_CELL_SIZE.x * 0.95)
		cell._refitAmount()
	cell.position = Vector2(0, -MAIN_GIFT_OFFSET_Y)  # Cocos (0, +45) from the node
	mainGiftParent.add_child(cell)
	_mainGiftCell = cell


## Gold / Gem of the active channel's own Gold / Gem shop pack at the pack price (amount <= 0 dropped); one side
## missing -> the NocIndex tier's goldAmount / gemAmount when it has it, Gold first. None -> no selector
func _getPaymentRewardOptions(pack: PaymentPackageInfo, fallback) -> Array:
	var channel := _nodePay.getChannel() if is_instance_valid(_nodePay) else 0
	var byId := {}
	for itemId in [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM]:
		var shopData := ShopModule.getInstance().getCacheShopData(itemId)
		var shopChannel := shopData.getChannelInfo(channel) if shopData else null
		var shopPack := shopChannel.getMinPackForPrice(pack.price) if shopChannel else null
		var amount := shopPack.getValueAmount() if shopPack else 0.0
		if amount > 0:
			byId[itemId] = Event33Data.RewardOption.create3(itemId, amount, false)
	if byId.size() == 2 or fallback == null:
		return byId.values()
	var merged := []
	for entry in [[ItemConstants.ITEM_ID.GOLD, fallback.get("goldAmount", 0)], [ItemConstants.ITEM_ID.GEM, fallback.get("gemAmount", 0)]]:
		if byId.has(entry[0]):
			merged.append(byId[entry[0]])
		elif float(entry[1]) > 0:
			merged.append(Event33Data.RewardOption.create3(entry[0], float(entry[1]), false))
	return merged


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
	EventUiUtils.setPos(btn, GIFT_CELL_SIZE * 0.7)
	btn.visible = not _exchangeOptions.is_empty()
	btn.pressed.connect(func(): showPopupExchangeCurrency(icon))
	return icon


func _ensureChangeRewardPopup() -> void:
	if is_instance_valid(_changeRewardPopup) or not is_instance_valid(_popupParent):
		return
	var placeholder: Control = load(Ccs.CCChangeRewardPopup).instantiate()
	placeholder.name = "_changeRewardPopup"
	_popupParent.add_child(placeholder)
	_changeRewardPopup = Event33Views.ChangeRewardPopup.adoptFrom(placeholder)
	_changeRewardPopup.setOnDoneCallback(_onChangeReward)
	_changeRewardPopup.visible = false
	_changeRewardPopup.z_index = 100


## the "Chọn quà" board under the icon (kept inside the screen)
func showPopupExchangeCurrency(icon: ItemCell = null) -> void:
	if icon == null:
		icon = getExchangeIcon()
	_ensureChangeRewardPopup()
	if icon == null or not is_instance_valid(_changeRewardPopup):
		return
	for o in _exchangeOptions:
		o.setIsSelected(o.getID() == _exchangeSelectedId)
	var worldPos := GameUtils.getWorldPosition(icon)
	var popupSize := _changeRewardPopup.getPopupSize()
	var win := GameUtils.getWinSize(_popupParent)
	worldPos.x = clampf(worldPos.x, popupSize.x * 0.5, win.x - popupSize.x * 0.5)
	_changeRewardPopup.setGiftOptions(0, _exchangeOptions)
	EventUiUtils.setPos(_changeRewardPopup, GameUtils.toNodeSpace(_changeRewardPopup.get_parent(), worldPos))
	_changeRewardPopup.show_popup()


## the NocIndex payment pack variant (SelectPaymentReward) + the offer's pick kept the same
func _onChangeReward(_slotId: int, selectedItemId: int, optionWidget) -> void:
	if is_instance_valid(_changeRewardPopup):
		_changeRewardPopup.hide_popup()
	var itemId: int = optionWidget.getItemId()
	var rewardItemId := NocIndexConstants.RewardItemId.DIAMOND if itemId == ItemConstants.ITEM_ID.GEM \
		else NocIndexConstants.RewardItemId.GOLD
	if rewardItemId == NocIndexData.getInstance().getSelectedPaymentRewardItemId():
		return
	var icon := getExchangeIcon()
	if icon:
		icon.setID(itemId)
		icon.setAmount(ceilf(optionWidget.getItemAmount()))
		icon.setItemSize(GIFT_CELL_SIZE)
		_exchangeSelectedId = selectedItemId
		_applyGiftAmountStyle(icon)
		_syncGiftAmountFontSize()
	NocIndexNetworkHandler.getInstance().sendSelectPaymentReward(rewardItemId)
	syncOfferPaymentReward(itemId)


## every amount of the row at one fitted font size (TextUtils.syncFontSizeToFit)
func _syncGiftAmountFontSize() -> void:
	var smallest := 1 << 20
	var texts := []
	for c in _giftCells:
		if is_instance_valid(c) and c.getTxtAmount():
			var t: Label = c.getTxtAmount()
			TextUtils.fitTextWidth(t, GIFT_CELL_SIZE.x * 0.87)
			smallest = mini(smallest, Utility._settings(t).font_size)
			texts.append(c)
	for c in texts:
		LabelStyle.setFontSize(c.getTxtAmount(), smallest)
		c._refitAmount()


## a tap shows the item hint; id <= 0 has none (except a gift bundle marker: its breakdown)
func _bindGiftHint(cell: ItemCell, itemId: int) -> void:
	if itemId <= 0 and Event15Utils.getGiftBundleHint(itemId) == null:
		cell.setItemTouched(false)
		return
	cell.setItemTouchCallback(true, func(sender: Control, _type: int):
		if _hintDelegate:
			_hintDelegate.showItemHintAtNode(itemId, HINT_AUTO_HIDE, sender, HINT_OFFSET_Y))


## the row is wide by the count (sparse when few, dense when many, squeezed to the max): the frame (_imgTokenBg,
## anchored to the layout) follows the layout's width
func _relayoutGiftCells() -> void:
	var cnt := _giftCells.size()
	if cnt <= 0:
		return
	var dx := GIFT_CELL_GAP if cnt <= GIFT_CELL_FEW else GIFT_CELL_GAP_DENSE
	var width := dx * cnt + GIFT_HINT_PADDING
	if width > GIFT_HINT_MAX_WIDTH:
		dx = floorf((GIFT_HINT_MAX_WIDTH - GIFT_HINT_PADDING) / cnt)
		width = GIFT_HINT_MAX_WIDTH
	var l := _layoutGiftsHint
	var c := l.position + l.size * 0.5
	l.size = Vector2(width, GIFT_HINT_HEIGHT)
	l.position = c - l.size * 0.5
	l.pivot_offset = l.size * 0.5
	_fitFrameCaps(l, width)
	EventUiUtils.layoutHorizontal(_giftCells, Vector2(width * 0.5, GIFT_HINT_HEIGHT * 0.41), dx)


## the frame (_imgTokenBg, a 9-slice): narrower than its left + right caps, a Cocos Scale9 squeezes the caps; a
## NinePatchRect would keep its minimum width (the caps): the caps shrink to the width
static func _fitFrameCaps(layout: Control, width: float) -> void:
	for c in layout.get_children():
		if not (c is NinePatchRect):
			continue
		var np := c as NinePatchRect
		if not np.has_meta(&"_capsLR"):
			np.set_meta(&"_capsLR", Vector2(np.patch_margin_left, np.patch_margin_right))
		var caps: Vector2 = np.get_meta(&"_capsLR")
		var k := minf(1.0, width / (caps.x + caps.y)) if caps.x + caps.y > 0 else 1.0
		np.patch_margin_left = floori(caps.x * k)
		np.patch_margin_right = floori(caps.y * k)
		np.size = layout.size


# ──────────────────────── statics ────────────────────────

## ItemConstants.ITEM_ID.GOLD / GEM picked for the NocIndex payment pack
static func getSelectedPaymentRewardItemId() -> int:
	return ItemConstants.ITEM_ID.GEM if NocIndexData.getInstance().getSelectedPaymentRewardItemId() \
		== NocIndexConstants.RewardItemId.DIAMOND else ItemConstants.ITEM_ID.GOLD


## the offer's Gold / Gem pick made the same item as NocIndex's (the server reads either)
static func syncOfferPaymentReward(itemId: int) -> void:
	var offer := NocIndexManager.getInstance().getOffer()
	if offer == null or offer.getSelectedPaymentRewardItemId() == itemId:
		return
	if not offer.getPaymentRewardItemIds().has(itemId):
		return
	NocIndexManager.getInstance().selectOfferPaymentReward(itemId)


## the gifts of the NocIndex tier with the real pack: candles, the top-up mRP, the event tokens (+ the offer's
## gifts of the tier, marked fromOffer). [{id, amount, icon?, overlayIcon?, fromOffer?}]
static func buildBonusItems(pack: PaymentPackageInfo, paymentPackage, offer: NocIndexOfferData) -> Array:
	var out := []
	var candle: float = float(paymentPackage.candleAmount) if paymentPackage else maxf(pack.amount, 0)
	if candle > 0:
		out.append({id = NocIndexConstants.CandleItemId, amount = candle})
	var mrp := buildTopupMrp(pack)
	if mrp > 0:
		out.append({id = ItemConstants.ITEM_ID.NOC_INDEX_MILESTONE, amount = mrp})
	out.append_array(buildEventTokens(pack))
	if offer:
		mergeOfferRewards(out, offer.getRewardsForPack(paymentPackage))
	return out


## the same item adds up, another one is a new cell; both marked fromOffer
static func mergeOfferRewards(out: Array, rewards: Array) -> void:
	for r in rewards:
		var amount := float(r.get("amount", 0))
		if not (amount > 0):
			continue
		var itemId := int(r.get("itemId", 0))
		var same = null
		for item in out:
			if int(item.id) == itemId and not item.has("icon"):
				same = item
				break
		if same:
			same.amount = float(same.amount) + amount
			same.fromOffer = true
		else:
			out.append({id = itemId, amount = amount, fromOffer = true})


## the top-up mRP: NOCINDEX_INFO gives a rate per 1 000 VND, the client counts it on the pack price
static func buildTopupMrp(pack: PaymentPackageInfo) -> float:
	var price := pack.price if pack else 0.0
	if price <= 0:
		return 0.0
	var rate := NocIndexData.getInstance().getTopupMrpPerThousandVnd()
	if rate <= 0:
		return 0.0
	return floorf(price / 1000.0 * rate)


## the tokens of the running events a payment of the pack gives (Event15Utils.getListTokenEvent on the channel), the
## channel's token rate applied except the ignore-nerf ids; a "pass" token (id <= 0) takes its extraId
static func buildEventTokens(pack: PaymentPackageInfo) -> Array:
	var out := []
	var price := pack.price if pack else 0.0
	if price <= 0:
		return out
	var rate := ShopModuleData.getInstance().getTokenRate(pack.channel)
	var ignoreNerf := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN, -1,
		Event15Utils.GIFT_BUNDLE_MARKER_ID.OFFER_1ST, Event15Utils.GIFT_BUNDLE_MARKER_ID.EVENT25_MILESTONE]
	for token in Event15Utils.getListTokenEvent(price, pack.channel):
		var itemId: int = int(token["id"]) if int(token["id"]) > 0 else int(token.get("extraId", 0))
		var amount: float = float(token["amount"]) if ignoreNerf.has(itemId) else floorf(float(token["amount"]) * rate)
		var item := {id = itemId, amount = floorf(amount)}
		if token.has("icon"):
			item["icon"] = token["icon"]
		if token.has("overlayIcon"):
			item["overlayIcon"] = token["overlayIcon"]
		out.append(item)
	return out


## an icon frame instead of the item's picture, fitted to 87 % of the cell, the amount under it (as setItemSize)
static func _applyIconOverride(cell: ItemCell, icon: String, sz: Vector2) -> void:
	var img := cell.getImgItem()
	var tex := ResMgr.getFrame(icon)
	if tex == null:
		tex = ResMgr.getTexture(icon)
	if tex == null:
		return
	img.texture = tex
	img.scale = Vector2.ONE
	var ts := tex.get_size()
	var k: float = min(sz.x * 0.87 / ts.x, sz.y * 0.87 / ts.y)
	UIUtils.setCocosWidth(img, ts.x * k)
	UIUtils.setCocosHeight(img, ts.y * k)
	UIUtils.setCocosX(img, sz.x * 0.5)
	UIUtils.setCocosY(img, sz.y * 0.65)
	var txt := cell.getTxtAmount()
	LabelStyle.setAnchorPoint(txt, 0.5, 0.5)
	TextUtils.fitTextWidth(txt, sz.x * 0.87)
	cell._centerAmount(sz.x * 0.5, sz.y * 0.35)


## the amounts of the pack gifts: yellow #FFF700, red-brown outline 2; with the offer gift added: the offer colour
static func _applyGiftAmountStyle(cell: ItemCell, fromOffer: bool = false) -> void:
	if not is_instance_valid(cell) or not cell.getTxtAmount():
		return
	LabelStyle.setTextColor(cell.getTxtAmount(), OFFER_AMOUNT_COLOR if fromOffer else AMOUNT_COLOR)
	LabelStyle.enableOutline(cell.getTxtAmount(), OFFER_AMOUNT_OUTLINE if fromOffer else AMOUNT_OUTLINE, 2)
