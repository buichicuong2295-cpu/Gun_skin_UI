## VipManager — ported from src/game/vip/VipManager.js
## Opens the VIP popup (after VIP_BUY_PACK enter), the unlock popup after a purchase, the VIP shop; closes the
## screens that stand in the way (quest, streak, profile); the lobby red dot (first join); near-expiry queries.
## VipManager.getInstance().showPopup(type) / showPopupUnlock(type, gifts) / openShopVip().
class_name VipManager
extends RefCounted

const POPUP_NAME := "VipPopup"

static var _instance: VipManager = null

var _popup = null
var _pendingPaymentTrackingFromFlow = null


static func getInstance() -> VipManager:
	if _instance == null:
		_instance = VipManager.new()
	return _instance


func clearOnLogin() -> void:
	_pendingPaymentTrackingFromFlow = null
	_popup = null


## the VIP popup on the tab of type (closeCallback when it closes, or at once when it cannot open). As the JS it asks
## the VIP shop info first (ShopModule.cmdSendShopInfo(SHOP_VIP)) and opens the popup on its answer: the pay buttons
## take the VIP shop's packs (shop type SHOP_VIP), so the payment requests carry SHOP_VIP and the server grants the
## VIP pack (the gold shop's packs bought a plain gold top-up). The popup comes later: use getPopup().
## TODO(GĐ3): popup tracking
func showPopup(type: int = VipConstants.TYPE_NONE, closeCallback := Callable(), fromFlow = null) -> void:
	var completed := [false]
	var complete := func():
		if completed[0]:
			return
		completed[0] = true
		if closeCallback.is_valid():
			closeCallback.call()
	if not VipData.getInstance().isAvailable():
		PopupManager.inform(Localization.text("coming_soon_text"), "emo_7.png")  # showPopupFeatureComingSoon
		complete.call()
		return
	var showFunc := func():
		if completed[0]:
			return
		var parent := PopupManager.getParentForPopup()
		if parent == null or parent.get_node_or_null(POPUP_NAME):
			complete.call()
			return
		var popup := VipPopup.create()
		popup.setTrackingFromFlow(fromFlow)
		popup.setCloseCallback(complete)
		PopupManager.showLayer(popup, POPUP_NAME, parent)
		popup.activeTab(type)
		_popup = popup
		hideRelateUIs()
		VipNetworkHandler.getInstance().sendVipEnterRequest()
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_VIP, showFunc)


func hidePopup() -> void:
	var parent := PopupManager.getParentForPopup()
	var popup = parent.get_node_or_null(POPUP_NAME) if parent else null
	if popup == null and _popup != null and is_instance_valid(_popup):
		popup = _popup
	if popup and popup.has_method(&"hide_popup"):
		popup.hide_popup()


func setPopup(popup) -> void: _popup = popup
func getPopup(): return _popup if _popup != null and is_instance_valid(_popup) else null


## the popup after a purchase: the pack's gifts
func showPopupUnlock(type: int, gifts: Array) -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	hidePopup()
	hideRelateUIs()
	var popupName := "VipUnlockPopup%d" % type
	var popup := parent.get_node_or_null(popupName)
	if popup == null:
		popup = VipUnlockPopup.create()
		popup.setVipType(type)
		popup.setGifts(gifts)
		PopupManager.showLayer(popup, popupName, parent)
	return popup


## the VIP shop (coming soon without VIP, maintenance while its shop is closed)
func openShopVip() -> void:
	if not VipData.getInstance().isAvailable():
		PopupManager.inform(Localization.text("coming_soon_text"), "emo_7.png")  # showPopupFeatureComingSoon
		return
	if not VipData.getInstance().isOpenShop():
		PopupManager.inform(Localization.text("txt_feature_is_in_maintaining"), Emoticon.random(Emoticon.GROUP_NEGATIVE))  # maintain
		return
	hideRelateUIs()
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_VIP)


## closes the quest layer, the streak popup and the profile layer (daily / shop are not ported)
func hideRelateUIs() -> void:
	var quest = QuestModule.getInstance().getQuestLayer()
	if quest and is_instance_valid(quest):
		quest.queue_free()
	StreakManager.getInstance().hideView()
	var parent := PopupManager.getParentForPopup()
	var profile = parent.get_node_or_null("ProfileLayer") if parent else null
	if profile:
		profile.queue_free()


## red dot until the VIP popup was opened once
func checkReddot() -> bool:
	return not UserData.getBoolFromKey(_firstJoinKey(), false)


func markFirstJoin() -> void:
	UserData.setBoolFromKey(_firstJoinKey(), true)


static func _firstJoinKey() -> String:
	return "VIP_FIRST_JOIN_" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


func getNearExpiredVips(maxRemainSec: float) -> Array:
	return VipData.getInstance().getNearExpiredVips(maxRemainSec)


## TODO(GĐ3): LogUtils.sendAutoPopupTracking
func sendAutoPopupTracking(_popupAction, _revenue: float = 0, _fromFlow = null) -> void:
	pass


func markPaymentTracking(fromFlow) -> void:
	_pendingPaymentTrackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null


func consumePaymentTrackingFromFlow():
	var f = _pendingPaymentTrackingFromFlow
	_pendingPaymentTrackingFromFlow = null
	return f
