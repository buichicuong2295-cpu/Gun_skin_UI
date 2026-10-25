## OfferManager — src/offer/OfferManager.js: shows an offer's popup (one per offer, by its theme), makes its icon,
## keeps the shown popup. The JS asks the shop info first (ShopModule.cmdSendShopInfo) — the popup opens at once here.
## The popup opens once the shop info arrived (its pay buttons need the packs; after SHOP_INFO_WAIT at most).
## Payment tracking: the pending click (offer / first pay offer) is matched with the purchase result.
## Offer coupons (magic wands, OfferCouponData from ResponseInventoryList.offerCoupons): the running one's percent is
## added to the gold / gems of an offer gift (applyCouponToGiftAmount, as the server does). A coupon received (quest /
## guild quest reward: onReceiveOfferCoupon) waits for the inventory, then the offer icons get their badge and the
## receive popup shows once per user (else the wands fly to the icons); a purchase refreshes the badges.
## TODO(GĐ3): LogUtils.sendAutoPopupTracking (not ported: the tracking keeps its pending state, nothing is sent).
class_name OfferManager
extends RefCounted

const POPUP_OFFER := "POPUP_OFFER"  # CONSTANTS.NODE_NAME.POPUP_OFFER + id
## LOG_CONSTANTS.PAYMENT_FEATURE_ID / PopupAction / AUTO_POPUP_FROM_FLOW
const FEATURE := {OFFER = "Offer", OFFER_1ST = "Offer_1st"}
const POPUP_ACTION := {PopupShow = "PopupShow", PopupView = "PopupView", PopupViewClick = "PopupViewClick",
	PopupClickPay = "PopupClickPay", PopupPaySuccess = "PopupPaySuccess"}
const FROM_FLOW := {LOBBY = "1st_lobby", BANKRUPT = "bankrupt", MANUAL = "manual", MAILBOX = "mailbox",
	FREEMODE_END = "freemode_end"}
const SHOP_INFO_WAIT := 3.0  # s: no SHOP_INFO answer -> the popup opens with the cached shop data

static var _inst: OfferManager = null

var _popup: Node = null
var _pendingOfferPaymentTracking = null  # {popupName, offerId, channelId, isAuto, fromFlow, minPrice}
var _pendingOfferFirstPayTracking = null  # {channelId, isAuto, fromFlow}
var _waitingCheckCouponType = null  # OfferConstant.OFFER_COUPON.WAITING_TYPE
var _offerCoupons: Array = []  # OfferCouponData
var _isCouponTrailAnimated := false
var _offerIcons: Array = []  # OfferIcon on screen (addOfferIcon / removeOfferIcon)


static func getInstance() -> OfferManager:
	if _inst == null:
		_inst = OfferManager.new()
	return _inst


func clearOnLogin() -> void:
	_popup = null
	_pendingOfferPaymentTracking = null
	_pendingOfferFirstPayTracking = null
	_waitingCheckCouponType = null
	_offerCoupons = []
	_isCouponTrailAnimated = false


func setPopup(popup: Node) -> void:
	_popup = popup


func getPopup() -> Node:
	return _popup if is_instance_valid(_popup) else null


func showFirstOfferByType(type: int = OfferConstant.TYPE.MAIN_MENU) -> bool:
	var offer := OfferData.getInstance().getFirstOfferByType(type)
	if offer:
		showOffer(offer.getID())
		return true
	return false


## showOffer(id, parent, closeCallback, isAuto, fromFlow): the offer's popup on `parent` (the running popup parent by
## default), once, after the shop info; closeCallback runs when it closes (or at once when nothing opens).
## Returns the layer when it opened at once (no shop info to wait for), else null.
func showOffer(id: int, parent: Node = null, closeCallback: Callable = Callable(), isAuto: bool = true, fromFlow = null) -> Node:
	var done := [false]  # JS isCompleted: the layer's close and hide both report, the callback runs once
	var complete := func():
		if done[0]:
			return
		done[0] = true
		if closeCallback.is_valid():
			closeCallback.call()
	if parent == null or not is_instance_valid(parent):
		parent = PopupManager.getParentForPopup()
	if parent == null or id < 0:
		complete.call()
		return null
	var nodeName := POPUP_OFFER + str(id)
	if parent.get_node_or_null(nodeName):
		complete.call()
		return null
	var offer := OfferData.getInstance().getOffer(id)
	if offer == null:
		complete.call()
		return null
	var opened: Array = [null]
	requestShopInfo(ShopModuleData.getInstance().getDefaultShopType(), func():
		if done[0]:
			return
		if not is_instance_valid(parent) or parent.get_node_or_null(nodeName):
			complete.call()
			return
		var layer := OfferLayer.create(offer.getTheme())
		if layer == null:
			complete.call()
			return
		layer.name = nodeName
		layer.setIsAuto(isAuto)
		if layer.has_method(&"setTrackingFromFlow"):
			layer.call(&"setTrackingFromFlow", fromFlow)
		parent.add_child(layer)
		layer.setData(offer)  # in the tree: the anchored layout has its real rects
		layer.setCloseCallback(complete)
		layer.setHideCallback(complete)
		layer.show_popup()
		opened[0] = layer
		sendAutoPopupTracking(FEATURE.OFFER, POPUP_ACTION.PopupView, str(id), 0, isAuto, 0, fromFlow))
	return opened[0]


## (port) a Cocos layer added last is drawn and touched above every child of its parent (zOrder 0 among zOrder 0
## content); Godot draws by z_index first, so a screen whose content uses z_index (the mini-games' HUD / tutorial /
## interact menu) would cover the offer popup. keepOfferLayersAbove: the offer layers (OfferLayer, also the first pay
## OfferLayerPaymentChannel) added to `parent` get z_index `z` at least and keep the input above their later siblings.
static func keepOfferLayersAbove(parent: Node, z: int) -> void:
	parent.child_entered_tree.connect(func(child: Node):
		if child is OfferLayer:
			if (child as CanvasItem).z_index < z:
				(child as CanvasItem).z_index = z
			PopupManager.keepInputAbove(child as CanvasItem))


## ShopModule.cmdSendShopInfo(shopType, callback), then callback once: when SHOP_INFO comes, at once when not logged
## in / a shop request is pending, or after SHOP_INFO_WAIT (the answer lost: ShopModule keeps one callback)
func requestShopInfo(shopType: int, callback: Callable) -> void:
	var called := [false]
	var once := func():
		if called[0]:
			return
		called[0] = true
		callback.call()
	var sm := ShopModule.getInstance()
	if not Net.getIsLoggedIn() or not sm.canSendShopInfo:
		once.call()
		return
	sm.cmdSendShopInfo(shopType, once)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.create_timer(SHOP_INFO_WAIT).timeout.connect(once)
	else:
		once.call()


## buyOffer: without the offer, the gold shop (not ported)
func buyOffer(id: int) -> void:
	if OfferData.getInstance().getOffer(id) == null:
		ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)


## createIcon(id): the offer's icon (its icon theme), null when gone / over
func createIcon(id: int) -> OfferIcon:
	var offer := OfferData.getInstance().getOffer(id)
	if offer == null or offer.isExpired():
		return null
	var icon := OfferIcon.create(offer.getIconTheme())
	icon.setID(id)
	icon.setEXP(offer.getEXP())
	icon.setInfo(offer)
	return icon


## the icons of the offers of these types still running (one per group, like the room column), scaled
func createIcons(types: Array, onePerGroup: bool = false, iconScale: float = 1.0, layerParent: Node = null) -> Array:
	var icons := []
	var groups := []
	for offer: Offer in OfferData.getInstance().getOffersByTypes(types):
		if offer.isExpired():
			continue
		if onePerGroup:
			if groups.has(offer.getGroup()):
				continue
			groups.append(offer.getGroup())
		var icon := createIcon(offer.getID())
		if icon:
			icon.setBaseScale(iconScale)
			icon.setOfferLayerParent(layerParent)
			icons.append(icon)
	return icons


# ──────────────────────── Offer coupons ────────────────────────

func setOfferCoupons(coupons: Array) -> void:
	_offerCoupons = coupons
	onUpdateOfferCoupons()


## LobbyModule.cmdReceiveInventory: ResponseInventoryList.offerCoupons ({itemId, expiredSec: [s]}) -> setOfferCoupons
func setOfferCouponsFromProto(offerCoupons) -> void:
	var coupons := []
	for oc in (offerCoupons if offerCoupons is Array else []):
		if not (oc is Dictionary) or not (oc.get("expiredSec") is Array) or (oc["expiredSec"] as Array).is_empty():
			continue
		coupons.append(OfferCouponData.create(int(oc.get("itemId", 0)), oc["expiredSec"]))
	setOfferCoupons(coupons)


func getOfferCoupons() -> Array:
	return _offerCoupons


## the inventory came: a coupon received -> badges + popup / trail; a purchase -> the badges
func onUpdateOfferCoupons() -> void:
	match _waitingCheckCouponType:
		OfferConstant.OFFER_COUPON.WAITING_TYPE.RECEIVE:
			_processWhenReceiveOfferCoupon()
		OfferConstant.OFFER_COUPON.WAITING_TYPE.USE:
			refreshOfferIconCoupon()


## a coupon reward (QuestModule / GuildManager): wait for the inventory when no coupon is known yet
func onReceiveOfferCoupon(_itemId: int = 0, _amount: float = 0) -> void:
	if _offerCoupons.is_empty():
		_waitingCheckCouponType = OfferConstant.OFFER_COUPON.WAITING_TYPE.RECEIVE
		return
	_processWhenReceiveOfferCoupon()


func _receivePopupKey() -> String:
	return "offer_coupon_receive_popup_shown" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


## the badges; the receive popup the first time (CacheUtils key per user), the wands to the icons after that
func _processWhenReceiveOfferCoupon() -> void:
	_waitingCheckCouponType = null
	refreshOfferIconCoupon()
	var key := _receivePopupKey()
	if UserData.getBoolFromKey(key, false):
		showAnimOfferCouponTrailToOfferIcons()
		return
	var latestCoupon := getMaxExpiringCoupon()
	if latestCoupon == null:
		return
	var amount := 1  # TODO (JS too): the real amount
	OfferCouponReceivePopup.showPopup(latestCoupon.getCouponId(), amount)
	UserData.setBoolFromKey(key, true)


## wands from the screen centre to every offer icon
func showAnimOfferCouponTrailToOfferIcons() -> void:
	var icons := getAllOfferIcons().filter(func(i): return i.has_method(&"refreshCoupon"))
	if icons.is_empty():
		return
	var parent: Node = PopupManager.getParentForPopup()
	if parent == null:
		return
	var center: Vector2 = (icons[0] as CanvasItem).get_viewport_rect().size * 0.5
	for icon: CanvasItem in icons:
		OfferCouponTrail.createAnimFromToPos(parent, center, OfferCouponTrail.anchorGlobal(icon))


## the icons whose badge changed pop (0.2 s to 1.15, back)
func refreshOfferIconCoupon() -> void:
	for icon in getAllOfferIcons():
		if not icon.has_method(&"refreshCoupon") or not icon.refreshCoupon():
			continue
		icon.popCoupon()


func formatCouponDuration(amount: float) -> String:
	return TimeUtil.formatDurationTime(amount * OfferConstant.OFFER_COUPON.SECONDS_PER_ITEM)


## the offer coupon among the rewards (DataGift {itemId, amount}) or null
func getCouponFromRewards(rewards: Array):
	for r in rewards:
		if r is Dictionary and ItemsManager.getInstance().getItemCategory(int(r.get("itemId", 0))) == ItemConstants.CATEGORY.OFFER_COUPON:
			return r
	return null


func getCouponListStr(couponId: int) -> String:
	for coupon: OfferCouponData in _offerCoupons:
		if coupon and coupon.getCouponId() == couponId:
			return coupon.getCouponListStr()
	return ""


# ──────────────────────── Offer icons ────────────────────────

func addOfferIcon(icon: Node) -> void:
	if not _offerIcons.has(icon):
		_offerIcons.append(icon)


func removeOfferIcon(icon: Node) -> void:
	_offerIcons.erase(icon)


func getAllOfferIcons() -> Array:
	_offerIcons = _offerIcons.filter(func(i): return is_instance_valid(i) and i.is_inside_tree())
	return _offerIcons.duplicate()


## the coupon that runs out first, still running
func getNextExpiringCoupon() -> OfferCouponData:
	var minSec := -1.0
	var minCoupon: OfferCouponData = null
	for coupon: OfferCouponData in _offerCoupons:
		if coupon == null:
			continue
		var sec := coupon.getMinExpiredSeconds()
		if sec > 0 and (minSec < 0 or sec < minSec) and not TimeUtil.isExpired(sec):
			minSec = sec
			minCoupon = coupon
	return minCoupon


## the coupon that runs out last
func getMaxExpiringCoupon() -> OfferCouponData:
	var maxSec := -1.0
	var maxCoupon: OfferCouponData = null
	for coupon: OfferCouponData in _offerCoupons:
		if coupon == null:
			continue
		var sec := coupon.getMaxExpiredSeconds()
		if sec > 0 and (maxSec < 0 or sec > maxSec) and not TimeUtil.isExpired(sec):
			maxSec = sec
			maxCoupon = coupon
	return maxCoupon


## % bonus of the running magic wand (0 without one)
func getActiveCouponPercent() -> float:
	var coupon := getNextExpiringCoupon()
	if coupon == null or coupon.isExpired():
		return 0.0
	return maxf(0.0, coupon.getPercentValue())


## the amount of an offer gift (e.g. the Offer 1st gift) with the magic wand bonus: the server adds
## floor(amount * percent / 100) to the gold / gems of an offer gift (DBUserInbox.appendOffer)
func applyCouponToGiftAmount(itemId: int, amount: float) -> float:
	if not OfferConstant.OFFER_COUPON.AFFECTED_ITEM_IDS.has(itemId):
		return amount
	return amount + floorf(amount * getActiveCouponPercent() / 100.0)


## the coupon trail flies once a session (offer popup / shop gift panel share the flag)
func isCouponTrailAnimated() -> bool: return _isCouponTrailAnimated
func setCouponTrailAnimated(v: bool) -> void: _isCouponTrailAnimated = v


# ──────────────────────── Purchase / tracking ────────────────────────

## a purchase went through: the badges are refreshed when the inventory comes (the coupon may be used)
func onShopBuySuccess() -> void:
	_waitingCheckCouponType = OfferConstant.OFFER_COUPON.WAITING_TYPE.USE


func markOfferFirstPayClickTracking(channelId: int, isAuto: bool, fromFlow) -> void:
	_pendingOfferPaymentTracking = null
	_pendingOfferFirstPayTracking = null
	# Offer 1st is manual-only now: a missing fromFlow is MANUAL (else its PaySuccess / revenue is never logged)
	if not (fromFlow is String) or fromFlow == "":
		fromFlow = FROM_FLOW.MANUAL
	_pendingOfferFirstPayTracking = {"channelId": channelId, "isAuto": isAuto, "fromFlow": fromFlow}


func sendOfferFirstPayPaySuccessTracking(channelId: int, revenue: float) -> bool:
	var pending = _pendingOfferFirstPayTracking
	if pending == null:
		return false
	_pendingOfferFirstPayTracking = null
	if channelId != int(pending["channelId"]):
		return false
	sendAutoPopupTracking(FEATURE.OFFER_1ST, POPUP_ACTION.PopupPaySuccess, "0", channelId, pending["isAuto"], revenue,
		pending["fromFlow"])
	return true


func sendOfferPaySuccessTracking(channelId: int, revenue: float) -> bool:
	var pending = _pendingOfferPaymentTracking
	_pendingOfferPaymentTracking = null
	if pending == null or channelId != int(pending["channelId"]) or revenue < float(pending["minPrice"]):
		return false
	sendAutoPopupTracking(pending["popupName"], POPUP_ACTION.PopupPaySuccess, pending["offerId"], channelId,
		pending["isAuto"], revenue, pending["fromFlow"])
	return true


## an offer pay click remembers the flow (matched by sendOfferPaySuccessTracking); every popup is logged, a missing
## fromFlow (opened by hand) as MANUAL
func sendAutoPopupTracking(popupName: String, popupAction: String, offerId = "", channelId: int = 0,
		isAuto: bool = false, _revenue: float = 0, fromFlow = null) -> void:
	if not (fromFlow is String) or fromFlow == "":
		fromFlow = FROM_FLOW.MANUAL
	if popupName == FEATURE.OFFER and popupAction == POPUP_ACTION.PopupClickPay:
		var popup = getPopup()
		var minPrice: float = popup.getPackPrice() if popup and popup.has_method(&"getPackPrice") else 0.0
		_pendingOfferFirstPayTracking = null
		_pendingOfferPaymentTracking = {"popupName": popupName, "offerId": str(offerId), "channelId": channelId,
			"isAuto": isAuto, "fromFlow": fromFlow, "minPrice": minPrice}
	pass  # TODO(GĐ3): LogUtils.sendAutoPopupTracking(popupName, popupAction, offerId, isAuto, {channelId, revenue}, fromFlow)


## the pending trackings (tests)
func getPendingOfferPaymentTracking(): return _pendingOfferPaymentTracking
func getPendingOfferFirstPayTracking(): return _pendingOfferFirstPayTracking
