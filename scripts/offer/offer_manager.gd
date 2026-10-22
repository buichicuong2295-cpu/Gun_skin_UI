## OfferManager — src/offer/OfferManager.js: shows an offer's popup (one per offer, by its theme), makes its icon,
## keeps the shown popup. The JS asks the shop info first (ShopModule.cmdSendShopInfo) — the popup opens at once here.
## The popup opens once the shop info arrived (its pay buttons need the packs; after SHOP_INFO_WAIT at most).
## Payment tracking: the pending click (offer / first pay offer) is matched with the purchase result.
## TODO(GĐ3): offer coupons (OfferCouponData, badges, trail); LogUtils.sendAutoPopupTracking (not ported: the
## tracking keeps its pending state, nothing is sent).
class_name OfferManager
extends RefCounted

const POPUP_OFFER := "POPUP_OFFER"  # CONSTANTS.NODE_NAME.POPUP_OFFER + id
## LOG_CONSTANTS.PAYMENT_FEATURE_ID / PopupAction / AUTO_POPUP_FROM_FLOW
const FEATURE := {OFFER = "Offer", OFFER_1ST = "Offer_1st"}
const POPUP_ACTION := {PopupShow = "PopupShow", PopupView = "PopupView", PopupViewClick = "PopupViewClick",
	PopupClickPay = "PopupClickPay", PopupPaySuccess = "PopupPaySuccess"}
const FROM_FLOW := {LOBBY = "1st_lobby", BANKRUPT = "bankrupt"}
const SHOP_INFO_WAIT := 3.0  # s: no SHOP_INFO answer -> the popup opens with the cached shop data

static var _inst: OfferManager = null

var _popup: Node = null
var _pendingOfferPaymentTracking = null  # {popupName, offerId, channelId, isAuto, fromFlow, minPrice}
var _pendingOfferFirstPayTracking = null  # {channelId, isAuto, fromFlow}
var _waitingCheckCouponType = null  # OfferConstant.OFFER_COUPON.WAITING_TYPE


static func getInstance() -> OfferManager:
	if _inst == null:
		_inst = OfferManager.new()
	return _inst


func clearOnLogin() -> void:
	_popup = null
	_pendingOfferPaymentTracking = null
	_pendingOfferFirstPayTracking = null
	_waitingCheckCouponType = null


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


# ──────────────────────── Purchase / tracking ────────────────────────

## a purchase went through: the coupons are checked when the inventory comes (coupons not ported)
func onShopBuySuccess() -> void:
	_waitingCheckCouponType = OfferConstant.OFFER_COUPON.WAITING_TYPE.USE


func markOfferFirstPayClickTracking(channelId: int, isAuto: bool, fromFlow) -> void:
	_pendingOfferPaymentTracking = null
	_pendingOfferFirstPayTracking = null
	if not (fromFlow is String) or fromFlow == "":
		return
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


## an offer pay click remembers the flow (matched by sendOfferPaySuccessTracking); popups from a flow are logged
func sendAutoPopupTracking(popupName: String, popupAction: String, offerId = "", channelId: int = 0,
		isAuto: bool = false, _revenue: float = 0, fromFlow = null) -> void:
	if popupName == FEATURE.OFFER and popupAction == POPUP_ACTION.PopupClickPay:
		var popup = getPopup()
		var minPrice: float = popup.getPackPrice() if popup and popup.has_method(&"getPackPrice") else 0.0
		_pendingOfferFirstPayTracking = null
		_pendingOfferPaymentTracking = null
		if fromFlow is String and fromFlow != "":
			_pendingOfferPaymentTracking = {"popupName": popupName, "offerId": str(offerId), "channelId": channelId,
				"isAuto": isAuto, "fromFlow": fromFlow, "minPrice": minPrice}
	if not (fromFlow is String) or fromFlow == "":
		return
	pass  # TODO(GĐ3): LogUtils.sendAutoPopupTracking(popupName, popupAction, offerId, isAuto, {channelId, revenue}, fromFlow)


## the pending trackings (tests)
func getPendingOfferPaymentTracking(): return _pendingOfferPaymentTracking
func getPendingOfferFirstPayTracking(): return _pendingOfferFirstPayTracking
