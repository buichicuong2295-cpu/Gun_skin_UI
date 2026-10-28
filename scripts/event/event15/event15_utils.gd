## Event15Utils — ported from src/game/event/event15/Event15Utils.js (getListTokenEvent + the gift bundles of the
## payment UIs). PaymentBonusItemInfo is a plain {id, amount[, icon, extraId, overlayIcon]} dict in the port.
## A gift bundle (the first pay gifts of the channel, the next Event25 pay milestone) shows one token (a marker id);
## a tap on it shows the breakdown (getGiftBundleHint -> ItemHint), like "the voucher's extra gifts".
## (The theme helpers of Event15Utils live in Event15Data; getPaymentPack in Event15Manager.)
class_name Event15Utils
extends RefCounted

const GIFT_BUNDLE_MARKER_ID := {OFFER_1ST = -9001, EVENT25_MILESTONE = -9002}
## the plate of the OFFER_1ST token in every payment UI, the channel logo on top (attachBundleOverlayIcon)
const OFFER_1ST_BADGE_ICON := "icon_1stPayBadge.png"
## ItemCell scales twice: the cell (outer) and its _imgItem (inner). A real item has an inner scale of 1, so a bundle
## icon (setIcon(file, scale)) passes 1 to get the same size
const GIFT_BUNDLE_ICON_INNER_SCALE := 1.0

## markerId -> {title, items: [{id, amount[, isCouponBoosted]}]}
static var _giftBundleHints: Dictionary = {}


## the token of every running event a payment of `price` gives ({id, amount}).
## channel: the payment channel — adds the first pay gift of that channel + the next Event25 pay milestone (0 = the
## event tokens only). options.excludeFirstPayGift: the Offer 1st popup itself (no own gift again); Event25 still shows.
## (Event14 is not ported; the membership token needs MemberShipData.)
static func getListTokenEvent(price: float, channel: int = 0, options: Dictionary = {}) -> Array:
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
	var e37 := Event37Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_37_TOKEN, e37, e37.getTokenPrice(), e37.isRanking())
	var e35 := Event35Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_35_TOKEN, e35, e35.getUnitPrice())
	var e30 := Event30Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_30_TOKEN, e30, e30.getUnitPrice(), e30.isRanking())
	var e33 := Event33Manager.getInstance().getData()
	add.call(ItemConstants.ITEM_ID.EVENT_33_TOKEN, e33, e33.getUnitPrice())
	var e36 = EventManager.getInstance().getEventDataById(EventConstant.EVENT_ID.EVENT_36)  # null until Event36 is ported
	if e36:
		add.call(ItemConstants.ITEM_ID.EVENT_36_TOKEN, e36, e36.getUnitPrice())
	if channel > 0:
		if not options.get("excludeFirstPayGift", false):
			tokens.append_array(_getFirstPayGiftTokens(channel))
		tokens.append_array(_getEvent25MilestoneTokens(price))
	return tokens


## the piggy token of this price (Event15Utils.getTokenWithPrice)
static func getTokenWithPrice(price: float) -> Dictionary:
	var minPrice := Event15Data.getInstance().getMinPrice()
	return {"id": ItemConstants.ITEM_ID.EVENT15_PIGGY_TOKEN, "amount": floorf(price / minPrice) if minPrice > 0 else 0.0}


static func isGiftBundleMarker(id: int) -> bool:
	return id == GIFT_BUNDLE_MARKER_ID.OFFER_1ST or id == GIFT_BUNDLE_MARKER_ID.EVENT25_MILESTONE


## read back by ItemHint.show() — not an API for the UIs. {title, items: [{id, amount}]} or null
static func getGiftBundleHint(itemID: int):
	return _giftBundleHints.get(itemID, null)


static func _registerGiftBundleHint(markerId: int, title: String, items: Array) -> void:
	_giftBundleHints[markerId] = {"title": title, "items": items}


## GiftData (getItemID / amount) or RewardItemData (getID / getAmount) -> [{id, amount}]
static func _toBundleItemList(items: Array) -> Array:
	var out := []
	for item in items:
		if item == null:
			continue
		if item is Dictionary:
			out.append({"id": int(item.get("id", 0)), "amount": float(item.get("amount", 0))})
		elif item.has_method("getItemID"):
			out.append({"id": int(item.getItemID()), "amount": float(item.get("amount"))})
		else:
			out.append({"id": int(item.getID()), "amount": float(item.getAmount())})
	return out


## OfferFistPayData.getGiftForChannel(channel): the first pay gifts of exactly that channel (PaymentChannelInfo)
static func _getFirstPayGiftChannel(channel: int):
	for c in OfferFistPayData.getInstance().getChannels():
		if c and c.getChannel() == channel:
			return c
	return null


## OfferManager.applyCouponToGiftAmount (the magic wand bonus on gold / gems of an offer gift), when ported
static func _applyCouponToGiftAmount(itemId: int, amount: float) -> float:
	var om = OfferManager.getInstance()
	if om and om.has_method(&"applyCouponToGiftAmount"):
		return float(om.call(&"applyCouponToGiftAmount", itemId, amount))
	return amount


## the first pay gift of the paying channel (OfferFistPayData, filtered by the server): ONE token, the breakdown in
## the tooltip (_registerGiftBundleHint)
static func _getFirstPayGiftTokens(channel: int) -> Array:
	if not OfferFistPayData.getInstance().hasOffer():
		return []
	var giftChannel = _getFirstPayGiftChannel(channel)
	var gifts: Array = giftChannel.getListGifts() if giftChannel else []
	if gifts.is_empty():
		return []
	var markerId: int = GIFT_BUNDLE_MARKER_ID.OFFER_1ST
	# "{channel}" placeholder: the word order differs per language (txt_first_pay_reward_channel may be missing)
	var title := Localization.text("txt_first_pay_reward_channel").replace("{channel}",
		Localization.text(ShopConstant.getChannelNameKey(channel)))
	# an offer gift: the server adds the magic wand bonus to gold / gems -- the hint shows the real amount
	var bundleItems := []
	for item in _toBundleItemList(gifts):
		var amount := _applyCouponToGiftAmount(item["id"], item["amount"])
		bundleItems.append({"id": item["id"], "amount": amount, "isCouponBoosted": amount > item["amount"]})
	_registerGiftBundleHint(markerId, title, bundleItems)
	# amount 1 -> "x1"; the plate + the channel logo on top (attachBundleOverlayIcon in each UI)
	return [{"id": markerId, "amount": 1, "extraId": markerId, "icon": OFFER_1ST_BADGE_ICON,
		"overlayIcon": ShopConstant.channelToLogo(channel)}]


## the next Event25 (continuous pay) milestone gift, only when this pack really unlocks it: not the free milestone,
## not once paid today, not when the price is under the milestone's pay value. ONE token like _getFirstPayGiftTokens.
static func _getEvent25MilestoneTokens(price: float) -> Array:
	var event25Data := Event25Data.getInstance()
	if not event25Data.isTransactionReady():
		return []
	var milestone = event25Data.getNextPayMilestone()
	if milestone == null:
		return []
	var payValue: float = milestone.getPayValue()
	if payValue > 0 and price < payValue:
		return []
	var gifts: Array = milestone.getGifts()
	if gifts.is_empty():
		return []
	var markerId: int = GIFT_BUNDLE_MARKER_ID.EVENT25_MILESTONE
	_registerGiftBundleHint(markerId, Localization.text("txt_event25_bundle_title"), _toBundleItemList(gifts))
	# the lobby icon of Event25 (in the always-loaded icon atlas)
	return [{"id": markerId, "amount": 1, "extraId": markerId, "icon": "Icon_NapLientucNew.png"}]


## the channel logo (token overlayIcon, only the OFFER_1ST token) over the cell's plate: 46% of its width, centre at
## 34% of its height from the top. No-op for the other tokens. tokenOrIcon: the token dict or the frame name
static func attachBundleOverlayIcon(cell: ItemCell, tokenOrIcon) -> void:
	if cell == null or tokenOrIcon == null:
		return
	var overlayFile := ""
	if tokenOrIcon is String:
		overlayFile = tokenOrIcon
	elif tokenOrIcon is Dictionary:
		overlayFile = str(tokenOrIcon.get("overlayIcon", ""))
	if overlayFile == "":
		return
	var imgItem := cell.getImgItem()
	var tex := ResMgr.getFrame(overlayFile)
	if imgItem == null or tex == null:  # the channel atlas may not be loaded in this UI
		return
	var overlay := imgItem.get_node_or_null("_bundleOverlayIcon") as TextureRect
	if overlay == null:
		overlay = TextureRect.new()
		overlay.name = "_bundleOverlayIcon"
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.z_index = 10
		imgItem.add_child(overlay)
	overlay.texture = tex
	overlay.size = tex.get_size()
	overlay.pivot_offset = overlay.size * 0.5
	var plate := imgItem.size
	overlay.scale = Vector2.ONE * (plate.x * 0.46 / overlay.size.x) if overlay.size.x > 0 else Vector2.ONE
	overlay.position = Vector2(plate.x * 0.5, plate.y * 0.34) - overlay.size * 0.5


## fit + centre a custom icon (no real item image: a bundle marker) in an ItemCell of `size` (Cocos: image at 65% of
## the height, the amount at 35%)
static func fitGiftBundleIcon(cell: ItemCell, icon: String, size: Vector2) -> void:
	var img := cell.getImgItem() if cell else null
	if img == null:
		return
	img.scale = Vector2.ONE
	Utility.reloadImageTexture(img, icon)
	var box := size * 0.87
	if img.size.x > 0 and img.size.y > 0:
		var k := minf(box.x / img.size.x, box.y / img.size.y)
		img.size = img.size * k
	img.pivot_offset = img.size * 0.5
	img.position = Vector2(size.x * 0.5, size.y * (1 - 0.65)) - img.size * 0.5
	var txt = cell.getTxtAmount() if cell.has_method("getTxtAmount") else null
	if txt is Label:
		TextUtils.fitTextWidth(txt, size.x * 0.87)
		txt.size = txt.get_minimum_size()
		txt.position = Vector2(size.x * 0.5, size.y * (1 - 0.35)) - txt.size * 0.5
