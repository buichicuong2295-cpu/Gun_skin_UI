## ProphecyManager — ported from src/game/prophecy/ProphecyManager.js (+ network/ProphecyNetworkHandler.js as the
## inner Network). The daily fortune sticks: info / pay gem / roll / change buff (protobuf prophecy.*), the layer,
## the lobby feature icon. The theme resources ship with the build (no ResourceDownloader / LoaderJS groups).
## The shop: its own SHOP_PROPHECY shop data (checkShopResponse), asked with the info and before the layer;
## ShopModule calls onPaySuccess(gross) after a purchase.
## The Xin Xam offer (PersonalizedOfferList, placement "prophecy"): asked with the info, its icon on the layer
## (ProphecyOfferIcon -> ProphecyOfferPopup), the auto popup in the lobby after a freemode session
## (notifyFreemodeSessionEnded -> hasSessionEndOfferReady / showSessionEndOfferPopup), the SHOP_OFFER payment
## (beginOfferPayment -> ShopModule: onOfferPaymentSuccess -> claim). The network also routes the offer packets of
## the other placements (EndlessBossManager / NocIndexManager, when they have the offer API).
## The icon's countdown end with a server next-cycle hint (nextCycleReadyAt): EventCycleHintRefreshManager asks the
## info again at that time (icon touch locked meanwhile), also on lobby enter (refreshCycleHintIfNeeded).
class_name ProphecyManager
extends RootEventManager

const LOG_TAG := "[ProphecyManager]"
const VIEW_NAME := "ProphecyLayer"
const OFFER_PLACEMENT := "prophecy"
const OFFER_CLAIMED_EVENT := "prophecy_offer_claimed"
const OFFER_PAYMENT_REWARD_REJECTED_EVENT := "prophecy_offer_payment_reward_rejected"
## LOG_CONSTANTS.PAYMENT_FEATURE_ID.PROPHECY / PopupAction / AUTO_POPUP_FROM_FLOW
const PAYMENT_FEATURE_ID := "Prophecy"
const POPUP_ACTION := {PopupShow = "PopupShow", PopupView = "PopupView", PopupViewClick = "PopupViewClick",
	PopupClickPay = "PopupClickPay", PopupPaySuccess = "PopupPaySuccess"}
const FROM_FLOW := {LOBBY = "1st_lobby", BANKRUPT = "bankrupt", MANUAL = "manual", MAILBOX = "mailbox",
	FREEMODE_END = "freemode_end"}

static var _instance: ProphecyManager = null

var _loadedTheme := 0
var _shopData := ShopModuleData.new()  # SHOP_PROPHECY channels / packs
## ica.proto.payment.PersonalizedOffer (the decoded dictionary) or null
var _offer = null
## {offerID, price, fromFlow} or null
var _pendingOfferPayment = null
var _pendingAutoPopupAfterSessionEnd := false
var _sessionEndOfferReady := false


static func getInstance() -> ProphecyManager:
	if _instance == null:
		_instance = ProphecyManager.new()
	return _instance


func _init() -> void:
	_data = ProphecyData.new()
	_network = Network.new()
	_network._manager = self
	_loadedTheme = getData().getTheme()


func getData() -> ProphecyData: return _data as ProphecyData
func getNetwork() -> Network: return _network
func getNetworkHandler() -> Network: return _network
func getView() -> Node: return getPopup()


func clearLogin() -> void:
	EventCycleHintRefreshManager.getInstance().reset(EventConstant.EVENT_ID.PROPHECY)
	getData().clearLogin()
	_loadedTheme = getData().getTheme()
	_offer = null
	_pendingOfferPayment = null
	_pendingAutoPopupAfterSessionEnd = false
	_sessionEndOfferReady = false


func createIcon() -> Node:
	var icon := ProphecyWidgets.Icon.new()
	_icon = icon
	return icon


## a theme change rebuilds the icon / layer (their layouts belong to the theme)
func onInfoResponse(response: Dictionary) -> void:
	var themeBefore := getData().getTheme()
	getData().updateFromResponse(response)
	var themeChanged := themeBefore != getData().getTheme()
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_PROPHECY)
	requestOffer()
	var icon = getIcon()
	if not themeChanged and icon:
		icon.refreshReddot()
	# a response of a next-cycle wait: the hint manager retries or refreshes the UI itself
	var hintRefreshManager := EventCycleHintRefreshManager.getInstance()
	if not hintRefreshManager.onInfoUpdated(EventConstant.EVENT_ID.PROPHECY, getData()):
		_refreshFeatureMenuForCurrentTheme()
	# (no unlock while the manager still retries a stale response)
	icon = getIcon()
	if not hintRefreshManager.isPending(EventConstant.EVENT_ID.PROPHECY) and icon and icon.has_method(&"unlockNextCycleWait"):
		icon.unlockNextCycleWait()


func _refreshFeatureMenuForCurrentTheme() -> void:
	if _loadedTheme != getData().getTheme():
		_loadedTheme = getData().getTheme()
		_removeLiveThemeObjects()
	EventManager.getInstance().refreshFeatureMenu()


func _removeLiveThemeObjects() -> void:
	var view = getView()
	if view:
		view.setCloseCallback(Callable())
		view.setHideCallback(Callable())
		view.queue_free()
	_popup = null
	var icon = getIcon()
	if icon:
		icon.queue_free()
	_icon = null


func onPayGemResponse(response: Dictionary) -> void:
	getData().setGemRollCount(int(response.get("gemRollCount", 0)))
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	for paid in response.get("paid", {}):
		getData().addPaid(int(paid))
	var view = getView()
	if view:
		view.onPaySuccess()
	var icon = getIcon()
	if icon:
		icon.refreshReddot()


## number: a random stick of the roll type (1 -> 100)
func onRollResponse(response: Dictionary) -> void:
	var result := int(response.get("result", 0))
	if result < 0:
		PopupManager.showPopupSomethingWentWrong(result)
		return
	var currentAccumulate := int(response.get("currentAccumulate", 0))
	getData().updateCurrentAccumulate(currentAccumulate)
	getData().updatePaid(response.get("paid", {}))
	getData().increaseTodayCnt()
	var itemRewards := RewardItemData.createFromProtoObjectArr(response.get("itemRewards", []))
	_addItemsToInventory(itemRewards)
	var milestoneRewards := RewardItemData.createFromProtoObjectArr(response.get("milestoneRewards", []))
	_addItemsToInventory(milestoneRewards)
	var view = getView()
	if view:
		var resultData := ProphecyData.RollResultData.new()
		resultData.currentAccumulate = currentAccumulate
		resultData.milestoneRewards = milestoneRewards
		resultData.itemRewards = itemRewards
		resultData.rollType = int(response.get("rollType", 0))
		resultData.number = randi_range(0, 33) * 3 + resultData.rollType  # 1 -> 102
		if resultData.number > 100:
			resultData.number -= 99
		view.onRollResult(resultData)
	var icon = getIcon()
	if icon:
		icon.refreshIcon()


## game.userData.addItemsToInventory (gold / gem / shell come back with the profile update)
static func _addItemsToInventory(rewards: Array) -> void:
	var IID := ItemConstants.ITEM_ID
	for r in rewards:
		if not [IID.GOLD, IID.GEM, IID.MEDAL].has(r.getID()):
			ItemsManager.getInstance().addItemInventoryAmount(r.getID(), r.getAmount())


func onChangeBuffResponse(response: Dictionary) -> void:
	var curBuffId := int(response.get("curBuffId", 0))
	getData().setCurrentBuffSelected(curBuffId)
	var view = getView()
	if view:
		view.onChangeBuff(curBuffId)


## the roll response carries the milestone rewards; kept for the layer API (ResponseProphecyMilestoneClaim)
func onMilestoneClaimResponse(response: Dictionary) -> void:
	var milestoneRewards := RewardItemData.createFromProtoObjectArr(response.get("milestoneRewards", []))
	_addItemsToInventory(milestoneRewards)
	var view = getView()
	if view:
		view.onMilestoneClaimResponse(milestoneRewards, int(response.get("currentAccumulate", 0)))


# ──────────────────────── the Xin Xam offer ────────────────────────

## response: ica.proto.payment.ResponsePersonalizedOfferList
func onOfferResponse(response: Dictionary) -> void:
	print(LOG_TAG, " onOfferResponse ", response)
	# price 0: not buyable in the user's channels -> no offer (the server should not have sent it)
	var offers: Array = response.get("offers", []).filter(func(offer):
		return str(offer.get("placement", "")) == OFFER_PLACEMENT and float(offer.get("price", 0)) > 0)
	_offer = offers[0] if not offers.is_empty() else null
	_refreshViewOffer()
	if _pendingAutoPopupAfterSessionEnd:
		_pendingAutoPopupAfterSessionEnd = false
		_sessionEndOfferReady = _offer != null


func _refreshViewOffer() -> void:
	var view = getView()
	if view and view.has_method(&"refreshOffer"):
		view.refreshOffer()


## after a freemode session ended (RoomModule)
func notifyFreemodeSessionEnded() -> void:
	_pendingAutoPopupAfterSessionEnd = true
	requestOffer()


## the offer asked by notifyFreemodeSessionEnded() came: the lobby shows it
func hasSessionEndOfferReady() -> bool:
	return _sessionEndOfferReady and _offer != null


## completeCallback: called when the popup closes (or right away when there is none)
func showSessionEndOfferPopup(parent: Node, completeCallback: Callable) -> void:
	_sessionEndOfferReady = false
	if _offer == null or not is_instance_valid(parent):
		completeCallback.call()
		return
	if parent.get_node_or_null(NodePath(ProphecyOfferPopup.POPUP_NAME)):
		completeCallback.call()
		return
	var popup := ProphecyOfferPopup.create(_offer, FROM_FLOW.FREEMODE_END)
	if popup == null:  # (an offer that can't be shown)
		completeCallback.call()
		return
	popup.setHideCallback(completeCallback)
	PopupManager.showLayer(popup, ProphecyOfferPopup.POPUP_NAME, parent)


## fromFlow: FROM_FLOW (empty: not logged). LogUtils.sendAutoPopupTracking when ported
func sendOfferPopupTracking(popupAction: String, revenue: float, fromFlow) -> void:
	if not (fromFlow is String) or fromFlow == "":
		return
	var logUtils = NotifyUtil.globalClass("LogUtils")
	if logUtils and logUtils.has_method(&"sendAutoPopupTracking"):
		logUtils.call(&"sendAutoPopupTracking", PAYMENT_FEATURE_ID, popupAction, 0, fromFlow != FROM_FLOW.MANUAL,
			{"revenue": revenue}, fromFlow)


func onOfferClaimResponse(response: Dictionary) -> void:
	print(LOG_TAG, " onOfferClaimResponse ", response)
	_offer = null
	EventBus.dispatchCustomEvent(OFFER_CLAIMED_EVENT)
	_refreshViewOffer()
	requestOffer()


## paymentRewardItemId: GOLD or GEM
func requestSelectPaymentReward(offerId: int, paymentRewardItemId: int, force: bool = false) -> void:
	if ProphecyOfferFakeData.isEnabled():
		return
	_network.sendSelectPaymentReward(offerId, paymentRewardItemId, force)


## response: ica.proto.payment.ResponsePersonalizedOfferSelectPaymentReward
func onSelectPaymentRewardResponse(response: Dictionary) -> void:
	print(LOG_TAG, " onSelectPaymentRewardResponse ", response)
	if _offer == null or int(_offer.get("offerID", 0)) != int(response.get("offerID", 0)):
		return
	_offer["selectedPaymentRewardItemId"] = int(response.get("paymentRewardItemId", 0))
	if int(response.get("resultCode", 0)) == 0:
		return
	_refreshViewOffer()
	EventBus.dispatchCustomEvent(OFFER_PAYMENT_REWARD_REJECTED_EVENT)


func getOffer():
	return _offer


func requestOffer() -> void:
	if ProphecyOfferFakeData.isEnabled():
		onOfferResponse(ProphecyOfferFakeData.createResponse())
		return
	_network.sendOfferRequest(OFFER_PLACEMENT)


func requestOfferClaim(offerId: int) -> void:
	_network.sendOfferClaim(offerId)


## ShopModule (SHOP_OFFER): the payment of the pending offer (same offer, same price) -> claim it
func onOfferPaymentSuccess(paymentGross: float) -> void:
	var pending = _pendingOfferPayment
	_pendingOfferPayment = null
	if pending and float(paymentGross) == float(pending["price"]) and _offer \
			and int(_offer.get("offerID", 0)) == int(pending["offerID"]):
		sendOfferPopupTracking(POPUP_ACTION.PopupPaySuccess, paymentGross, pending["fromFlow"])
		requestOfferClaim(int(pending["offerID"]))


## fromFlow: FROM_FLOW (or null)
func beginOfferPayment(offerID: int, price: float, fromFlow = null) -> void:
	_pendingOfferPayment = {"offerID": offerID, "price": float(price), "fromFlow": fromFlow if fromFlow else null}
	# (the Endless Boss offer shares SHOP_OFFER: only one payment waits)
	var eb = NotifyUtil.globalClass("EndlessBossManager")
	if eb:
		var inst = eb.call(&"getInstance")
		if inst and inst.has_method(&"cancelOfferPayment"):
			inst.call(&"cancelOfferPayment")


func cancelOfferPayment() -> void:
	_pendingOfferPayment = null


## (tests)
func getPendingOfferPayment():
	return _pendingOfferPayment


func requestPayGem() -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_PAY_GEM)


func requestInfo() -> void:
	_network.sendInfoRequest()


## the lobby is built again after the event ended (no icon yet: the local data expired): start the next-cycle wait
## from the server hint. true = waiting / retrying for the next cycle
func refreshCycleHintIfNeeded(icon = null) -> bool:
	var handled := EventCycleHintRefreshManager.getInstance().handleExpired(EventConstant.EVENT_ID.PROPHECY, getData(),
		requestInfo, _refreshFeatureMenuForCurrentTheme)
	if icon == null:
		icon = getIcon()
	if handled and is_instance_valid(icon) and icon.has_method(&"lockNextCycleWait"):
		icon.lockNextCycleWait()
	return handled


## the icon's countdown ended (timerBehavior expired callback): wait for the next cycle, else the feature menu
## drops the icon
func onIconExpired(icon) -> void:
	if refreshCycleHintIfNeeded(icon):
		return
	EventManager.getInstance().refreshFeatureMenu()


func requestRoll(rollId: int) -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_ROLL, Proto.encode("prophecy.RequestProphecyRoll", {"rollId": rollId}))


func requestChangeCurrency(currencyId: int) -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_CHANGE_CURRENCY,
		Proto.encode("prophecy.RequestChangeCurrency", {"currencyId": currencyId}))


func requestChangeBuff(buffId: int) -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_CHANGE_BUFF, Proto.encode("prophecy.RequestChangeBuff", {"buffId": buffId}))


func hasReddot() -> bool:
	return _data.hasReddot()


func hasRemainRollTimeToday() -> bool:
	return _data.hasRemainRollTimeToday()


## ShopModule: the SHOP_PROPHECY shop info is mine
func checkShopResponse(cmd) -> bool:
	if cmd.paymentType == ShopConstant.SHOP_TYPE.SHOP_PROPHECY:
		_shopData.parseResponse(cmd)
		return true
	return false


func getShopData() -> ShopModuleData:
	return _shopData


## the layer after the SHOP_PROPHECY shop info (the pay channels / packs)
func showView(closeCallback: Callable = Callable(), parent: Node = null) -> void:
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_PROPHECY, func(): _showLayer(closeCallback, parent))


## one layer on the running scene (shown again with the fresh data when it is kept)
func _showLayer(closeCallback: Callable = Callable(), parent: Node = null) -> void:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		if closeCallback.is_valid():
			closeCallback.call()
		return
	var view = getView()
	if view == null:
		view = ProphecyLayer.create()
		view.name = VIEW_NAME
		_popup = view
		view.setManager(self)
		parent.add_child(view)
		view.setData(_data)
		view.setCloseCallback(closeCallback)
	else:
		view.resetUI()
		view.setData(_data)
	view.show_popup()
	ProphecyManager.clientLog("ProphecyShow")


## paymentGross: the amount paid (the shop's pay success)
func onPaySuccess(paymentGross: float) -> void:
	getData().addPaidAmount(paymentGross)
	var view = getView()
	if view:
		view.onPaySuccess()
	var icon = getIcon()
	if icon:
		icon.refreshIcon()


## SystemModule.sendClientLogRequest (not ported yet)
static func clientLog(action: String) -> void:
	var sm = SystemModule.getInstance()
	if sm.has_method("sendClientLogRequest"):
		sm.call("sendClientLogRequest", action)


# ──────────────────────── ProphecyNetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[ProphecyNetworkHandler]"
	var _manager: ProphecyManager = null
	var _paymentRewardRequestPending := false

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("prophecy." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.PERSONALIZED_OFFER_LIST:
				var listResponse := Proto.decode("payment.ResponsePersonalizedOfferList", InPacket.new(data).getFlatBuffer())
				# the server always sets the placement, also when it pushes the list after an offer changed (no
				# offers = that placement's offer is gone); an unknown placement is skipped (not to clear Xin Xam's)
				var placement := str(listResponse.get("placement", ""))
				if placement == OFFER_PLACEMENT:
					_manager.onOfferResponse(listResponse)
				else:
					var offerOwner = _offerOwnerOfPlacement(placement)
					if offerOwner:
						offerOwner.onOfferResponse(listResponse)
			ProtoCmd.PERSONALIZED_OFFER_CLAIM:
				_manager.onOfferClaimResponse(Proto.decode("payment.ResponsePersonalizedOfferClaim",
					InPacket.new(data).getFlatBuffer()))
			ProtoCmd.PERSONALIZED_OFFER_SELECT_PAYMENT_REWARD:
				removeTimeout(ProtoCmd.PERSONALIZED_OFFER_SELECT_PAYMENT_REWARD)
				_paymentRewardRequestPending = false
				var selectResponse := Proto.decode("payment.ResponsePersonalizedOfferSelectPaymentReward",
					InPacket.new(data).getFlatBuffer())
				var offerOwner = _offerOwnerOfId(int(selectResponse.get("offerID", 0)))
				if offerOwner:
					offerOwner.onSelectPaymentRewardResponse(selectResponse)
				else:
					_manager.onSelectPaymentRewardResponse(selectResponse)
			ProtoCmd.PROPHECY_INFO:
				_manager.onInfoResponse(_decode("ResponseProphecyInfo", data))
			ProtoCmd.PROPHECY_PAY_GEM:
				_manager.onPayGemResponse(_decode("ResponseProphecyPayGem", data))
			ProtoCmd.PROPHECY_ROLL:
				_manager.onRollResponse(_decode("ResponseProphecyRoll", data))
			ProtoCmd.PROPHECY_CHANGE_BUFF:
				_manager.onChangeBuffResponse(_decode("ResponseChangeBuff", data))
			_:
				return false
		return true

	## an empty PROPHECY_INFO: the server answers with ResponseProphecyInfo
	func sendInfoRequest() -> void:
		sendProtobuf(ProtoCmd.PROPHECY_INFO)

	## context: the UI context (e.g. NocIndex "funding_tab": the server decides the auto popup)
	func sendOfferRequest(placement: String, context: String = "") -> void:
		sendProtobuf(ProtoCmd.PERSONALIZED_OFFER_LIST,
			Proto.encode("payment.RequestPersonalizedOfferList", {"placement": placement, "context": context}))

	func sendOfferClaim(offerId: int) -> void:
		sendProtobuf(ProtoCmd.PERSONALIZED_OFFER_CLAIM,
			Proto.encode("payment.RequestPersonalizedOfferClaim", {"offerID": offerId}))

	## force: skip the pending guard when sent right before the payment channel request (the server needs the
	## offerID before RequestPaymentDirectWebPay: the debounce must not swallow it)
	func sendSelectPaymentReward(offerId: int, paymentRewardItemId: int, force: bool = false) -> void:
		if _paymentRewardRequestPending and not force:
			return
		_paymentRewardRequestPending = true
		sendProtobuf(ProtoCmd.PERSONALIZED_OFFER_SELECT_PAYMENT_REWARD,
			Proto.encode("payment.RequestPersonalizedOfferSelectPaymentReward",
				{"offerID": offerId, "paymentRewardItemId": paymentRewardItemId}))
		addTimeout(ProtoCmd.PERSONALIZED_OFFER_SELECT_PAYMENT_REWARD, func(): _paymentRewardRequestPending = false)

	## EndlessBossManager / NocIndexManager (when they have the offer API: OFFER_PLACEMENT, onOfferResponse)
	static func _otherOfferOwners() -> Array:
		var out := []
		for cls in ["EndlessBossManager", "NocIndexManager"]:
			var c = NotifyUtil.globalClass(cls)
			if c == null:
				continue
			var inst = c.call(&"getInstance")
			if inst and inst.has_method(&"onOfferResponse"):
				out.append(inst)
		return out

	static func _offerOwnerOfPlacement(placement: String):
		for inst in _otherOfferOwners():
			var p = inst.get_script().get_script_constant_map().get("OFFER_PLACEMENT")
			if p != null and str(p) == placement:
				return inst
		return null

	static func _offerOwnerOfId(offerId: int):
		for inst in _otherOfferOwners():
			if inst.has_method(&"isOwnOffer") and inst.has_method(&"onSelectPaymentRewardResponse") \
					and inst.isOwnOffer(offerId):
				return inst
		return null
