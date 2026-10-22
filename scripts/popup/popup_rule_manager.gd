## PopupRuleManager — ported from src/popup/PopupRuleManager.js
## The bankrupt / pay for token popup flows: the buy popups by the server's popup ids (LobbyModule.onBankruptPopup,
## POPUP_BANKRUPT_IDS: STARTER / PREMIUM_NEW / INVERSE / ONBOARD offers, the piggy bank, VIP; OFFER_1ST is not
## popped any more: the first pay offer is icon-only),
## then (bankrupt) the gold support of the day (DailyModule) or the out-of-gold popup. One flow at a time: the
## popups run from a queue, each one's close advances it once.
## Also the server-driven 1st lobby flow config (LobbyModule.onAutoPopupInfo, AUTO_POPUP_INFO: lobbyIds, lobbyShowCnt,
## popupLobbyTestType, offer1stShownChannels; LobbyLayer._checkLobbyPopups walks it) and the popupIndex of the
## lobby / bankrupt popup logs (LogUtils.sendAutoPopupTracking -> getAutoPopupTrackingInfo).
## The JS singleton's state lives in static vars; the API is static, so both PopupRuleManager.popupBankrupt() and
## PopupRuleManager.getInstance().popupBankrupt() work.
class_name PopupRuleManager
extends RefCounted

const PopupID := ProtoEnum.popup.PopupID
const KEY_INDEX := "POPUP_BANKRUPT_INDEX_"

static var _instance: PopupRuleManager = null

## the popup funcs of the running flow
static var _funcsQueue: Array[Callable] = []
## unitShowCnt: how many buy popups one bankrupt shows
static var _popupCnt := 0
## the server's popup ids (Protobuf.popup.PopupID), SUPPORT_GOLD removed
static var _popupIds: Array = []
static var _popupBankruptTestType := ""
## the current popup's place in the bankrupt flow (1-based), for the log's popupIndex
static var _bankruptPopupIndex := 0
## the 1st lobby flow (server-driven, no A/B: no rotating cnt / index as bankrupt, walked once per lobby enter)
## Protobuf.popup.LobbyPopupID
static var _lobbyIds: Array = []
static var _lobbyShowCnt := 0
static var _popupLobbyTestType := ""
## the current popup's place in the lobby flow (1-based), for the log's popupIndex
static var _lobbyPopupIndex := 0
## the first pay offer's rotating channels (ordered as the server sends them; OfferFistPayData.getShowingChannel)
static var _offer1stShownChannels: Array = []
## ItemConstants.ITEM_ID the player lacks (the piggy bank's preselected gift)
static var _resourceId: int = ItemConstants.ITEM_ID.GOLD
## bankrupts since the room was entered (startSession): from the second one only the gold support
static var _sessionCount := 0
static var _bankruptTrackingActive := false
static var _isPopupFlowRunning := false
## bumped on every begin / finish: the advance callbacks of an older flow do nothing
static var _popupFlowGeneration := 0


static func getInstance() -> PopupRuleManager:
	if _instance == null:
		_instance = PopupRuleManager.new()
	return _instance


## startSession (RoomScene enter): the bankrupt count starts over
static func startSession() -> void:
	_finishPopupFlow()
	_sessionCount = 0


static func clearOnLogin() -> void:
	_popupCnt = 0
	_popupIds = []
	_popupBankruptTestType = ""
	_bankruptPopupIndex = 0
	_lobbyIds = []
	_lobbyShowCnt = 0
	_popupLobbyTestType = ""
	_lobbyPopupIndex = 0
	_offer1stShownChannels = []
	_resourceId = ItemConstants.ITEM_ID.GOLD
	_finishPopupFlow()


static func setResourceId(itemId: int) -> void:
	_resourceId = itemId


static func getResourceId() -> int:
	return _resourceId


## cc.director.getRunningScene()
static func _getParent() -> Node:
	return PopupManager.getParentForPopup()


## the group's first offer
static func _popupOfferByGroup(group: int) -> void:
	var offers := OfferData.getInstance().getOffersByGroup(group)
	if offers.is_empty():
		return
	var offer = offers[0]
	if offer:
		_popupOffer(offer.getID())


static func _popupOffer(offerId: int) -> void:
	var parent := _getParent()
	var complete := _createQueueAdvanceCallback()
	var fromFlow = _getPopupTrackingFromFlow()
	_addFuncToQueue(func():
		OfferManager.getInstance().showOffer(offerId, parent, complete, true, fromFlow))


## the first pay offer on the channel shown now (OfferLayerPaymentChannel, as LobbyLayer._popupFirstPayOffer); kept as
## in JS, no flow calls it any more (OFFER_1ST left the bankrupt popups)
static func _checkPopupOffer1st() -> void:
	var fp := OfferFistPayData.getInstance()
	if not fp.hasOffer():
		return
	var channelInfo = fp.getShowingChannel()
	if channelInfo == null:
		return
	var complete := _createQueueAdvanceCallback()
	var fromFlow = _getPopupTrackingFromFlow()
	_addFuncToQueue(func():
		OfferLayerPaymentChannel.showOffer(channelInfo["channel"], channelInfo["remainTime"], _getParent(), complete,
			true, fromFlow))


## the piggy bank (Event15) after its shop info (SHOP_FISHY_BANK); OfferManager.requestShopInfo calls back once
## even offline / when the answer is lost, so the queue never stalls
static func _checkPopupPiggyBank() -> void:
	if not Event15Data.getInstance().isAvailable():
		return
	var generation := _popupFlowGeneration
	var complete := _createQueueAdvanceCallback()
	var fromFlow = _getPopupTrackingFromFlow()
	_addFuncToQueue(func():
		OfferManager.getInstance().requestShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func():
			if not _isGenerationActive(generation):  # complete.isActive()
				return
			Event15Manager.getInstance().showPopup(complete, _resourceId, -1, fromFlow)))


static func _checkPopupVip() -> void:
	if not VipData.getInstance().isAvailable():
		return
	var complete := _createQueueAdvanceCallback()
	var fromFlow = _getPopupTrackingFromFlow()
	_addFuncToQueue(func():
		VipManager.getInstance().showPopup(VipData.getInstance().getRecommendType(), complete, fromFlow))


## the gold support of the day when there is some left, else the out-of-gold popup; both end the flow
static func _checkPopupSupportGold(ignorePopupOutOfGold: bool) -> void:
	if ignorePopupOutOfGold:
		return
	if DailyModule.getInstance().canReceiveGoldSupport():
		_addFuncToQueue(func():
			_finishPopupFlow()
			DailyModule.getInstance().sendDailySupportGold())
	else:
		_addFuncToQueue(func():
			_finishPopupFlow()
			PopupManager.showPopupOutOfGold())


# ---------------------------------------------------------------- the queue

static func _addFuncToQueue(fn: Callable) -> void:
	if fn.is_valid():
		_funcsQueue.append(fn)


static func _setBankruptTrackingActive(active: bool) -> void:
	_bankruptTrackingActive = active


## false while another flow runs (the call is dropped, as in JS)
static func _beginPopupFlow(isBankruptTracking: bool) -> bool:
	if _isPopupFlowRunning:
		return false
	_funcsQueue = []
	_popupFlowGeneration += 1
	_isPopupFlowRunning = true
	_bankruptPopupIndex = 0
	_setBankruptTrackingActive(isBankruptTracking)
	return true


static func _finishPopupFlow() -> void:
	_funcsQueue = []
	_popupFlowGeneration += 1
	_isPopupFlowRunning = false
	_setBankruptTrackingActive(false)


## the popup's close callback: the next popup of this flow, once (a second call, or a call after the flow ended /
## another began, does nothing)
static func _createQueueAdvanceCallback() -> Callable:
	var generation := _popupFlowGeneration
	var used := [false]
	return func():
		if used[0] or not _isGenerationActive(generation):
			return
		used[0] = true
		_checkFuncsQueue()


## JS callback.isActive(): the flow the callback was made in still runs
static func _isGenerationActive(generation: int) -> bool:
	return _isPopupFlowRunning and generation == _popupFlowGeneration


static func _checkFuncsQueue() -> void:
	if _funcsQueue.is_empty():
		_finishPopupFlow()
		return
	var fn: Callable = _funcsQueue.pop_front()
	if fn.is_valid():
		fn.call()


# ---------------------------------------------------------------- server config (LobbyModule.onBankruptPopup)

static func setPopupBankruptTestType(type: String) -> void:
	_popupBankruptTestType = type


static func getPopupBankruptTestType() -> String:
	return _popupBankruptTestType


## increments and returns the bankrupt popup's place (1-based): once, when the PopupView is logged
static func advanceBankruptPopupIndex() -> int:
	_bankruptPopupIndex += 1
	return _bankruptPopupIndex


static func getBankruptPopupIndex() -> int:
	return _bankruptPopupIndex


## ArrayUtil.removeAllItems(ids, SUPPORT_GOLD)
static func setPopupBankruptIds(ids: Array) -> void:
	_popupIds = ids.filter(func(id): return int(id) != PopupID.SUPPORT_GOLD).map(func(id): return int(id))


# ---------------------------------------------------------------- the 1st lobby flow (LobbyModule.onAutoPopupInfo)

## Protobuf.popup.LobbyPopupID[]
static func setLobbyPopupIds(ids) -> void:
	_lobbyIds = (ids as Array).map(func(id): return int(id)) if ids is Array else []


static func getLobbyPopupIds() -> Array:
	return _lobbyIds


static func setLobbyShowCnt(value: int) -> void:
	_lobbyShowCnt = value


static func getLobbyShowCnt() -> int:
	return _lobbyShowCnt


static func setPopupLobbyTestType(type: String) -> void:
	_popupLobbyTestType = type


static func getPopupLobbyTestType() -> String:
	return _popupLobbyTestType


## at the start of each lobby walk of lobbyIds, before the first popup logs its PopupView
static func resetLobbyPopupIndex() -> void:
	_lobbyPopupIndex = 0


## increments and returns the lobby popup's place (1-based): once, when the PopupView is logged
static func advanceLobbyPopupIndex() -> int:
	_lobbyPopupIndex += 1
	return _lobbyPopupIndex


static func getLobbyPopupIndex() -> int:
	return _lobbyPopupIndex


## the first pay offer's rotating channels, read from the server instead of hardcoded in OfferFirstPayData: ORDERED
## (rotation by index), kept in the server's order
static func setOffer1stShownChannels(channelIds) -> void:
	_offer1stShownChannels = (channelIds as Array).map(func(id): return int(id)) if channelIds is Array else []


static func getOffer1stShownChannels() -> Array:
	return _offer1stShownChannels


## LogUtils.sendAutoPopupTracking's testType / popupIndex: only the lobby / bankrupt flows have them (A/B cohort +
## place in that session's popup queue), manual keeps "" / 0. popupIndex advances exactly once, on PopupView (the
## popup really shows); ClickPay / PaySuccess after it read the same value. -> {testType, popupIndex}
static func getAutoPopupTrackingInfo(popupAction: String, fromFlow) -> Dictionary:
	var testType := ""
	var popupIndex := 0
	if fromFlow is String and fromFlow == OfferManager.FROM_FLOW.BANKRUPT:
		if popupAction == "PopupView":
			advanceBankruptPopupIndex()
		testType = _popupBankruptTestType
		popupIndex = _bankruptPopupIndex
	elif fromFlow is String and fromFlow == OfferManager.FROM_FLOW.LOBBY:
		if popupAction == "PopupView":
			advanceLobbyPopupIndex()
		testType = _popupLobbyTestType
		popupIndex = _lobbyPopupIndex
	return {"testType": testType, "popupIndex": popupIndex}


static func setMaxCnt(value: int) -> void:
	_popupCnt = value


static func _indexKey() -> String:
	return KEY_INDEX + str(UserData.currentUserId)


## clearSession (free mode / the out-of-gold "buy more"): the rotation starts from the first id again
static func clearSession() -> void:
	UserData.setNumberFromKey(_indexKey(), 0)


static func getCurrentIndex() -> int:
	return int(UserData.getNumberFromKey(_indexKey(), 0))


## the next unitShowCnt ids from the saved index (at most up to the list's end per call); the index after them is
## saved per user. The saved index is normalized first: one from a longer list no longer gets stuck when the server
## sends a shorter one (the old `currentIndex <= length` guard hid the bankrupt popup for good)
static func getPopupBankruptIds() -> Array:
	var ids := []
	var n := _popupIds.size()
	if n == 0:
		return ids
	var currentIndex := getCurrentIndex() % n
	var cnt := mini(_popupCnt, n)
	while ids.size() < cnt:
		ids.append(_popupIds[currentIndex])
		currentIndex += 1
		if currentIndex >= n:
			break
	UserData.setNumberFromKey(_indexKey(), currentIndex)
	var unique := []  # ArrayUtil.removeDuplicates
	for id in ids:
		if not unique.has(id):
			unique.append(id)
	return unique


# ---------------------------------------------------------------- flows

## popupBankrupt(ignorePopupOutOfGold): the game ran out of gold (spin / shoot without enough gold); from the
## second bankrupt of the session only the gold support / out-of-gold popup
static func popupBankrupt(ignorePopupOutOfGold: bool = false) -> void:
	_sessionCount += 1
	if not _beginPopupFlow(true):
		return
	if _sessionCount >= 2:
		_checkPopupSupportGold(false)
		_checkFuncsQueue()
		return
	_runPopupBankruptFlow(ignorePopupOutOfGold)


## popupPayForToken: an event's out of token "buy more": the buy popups only
static func popupPayForToken() -> void:
	if not _beginPopupFlow(false):
		return
	_checkPopupBuy()
	_checkFuncsQueue()


## popupBankruptFromUserAction(ignorePopupOutOfGold): the user tapped a "+gold" / "buy more" button
static func popupBankruptFromUserAction(ignorePopupOutOfGold: bool = false) -> void:
	if not _beginPopupFlow(false):
		return
	_runPopupBankruptFlow(ignorePopupOutOfGold)


static func _runPopupBankruptFlow(ignorePopupOutOfGold: bool) -> void:
	_checkPopupBuy()
	_checkPopupSupportGold(ignorePopupOutOfGold)
	_checkFuncsQueue()


static func _checkPopupBuy() -> void:
	for raw in getPopupBankruptIds():
		var id := int(raw)
		if id == PopupID.OFFER_STATER:
			_popupOfferByGroup(OfferConstant.GROUP.STARTER)
		elif id == PopupID.OFFER_PREMIUM:
			_popupOfferByGroup(OfferConstant.GROUP.PREMIUM_NEW)
		elif id == PopupID.OFFER_INVERSE:
			_popupOfferByGroup(OfferConstant.GROUP.INVERSE)
		elif id == PopupID.OFFER_ONBOARD:
			_popupOfferByGroup(OfferConstant.GROUP.ONBOARD)
		elif id == PopupID.PIGGY_BANK:
			_checkPopupPiggyBank()
		elif id == PopupID.VIP:
			_checkPopupVip()


static func clearFuncQueue() -> void:
	_finishPopupFlow()


static func isBankruptTrackingActive() -> bool:
	return _bankruptTrackingActive


static func isPopupFlowRunning() -> bool:
	return _isPopupFlowRunning


## LOG_CONSTANTS.AUTO_POPUP_FROM_FLOW.BANKRUPT while a bankrupt flow runs, else null
static func _getPopupTrackingFromFlow():
	return OfferManager.FROM_FLOW.BANKRUPT if isBankruptTrackingActive() else null


## the popup id of an offer group (OFFER_OTHERS for the rest)
static func getPopupIdByOfferGroup(group: int) -> int:
	var G := OfferConstant.GROUP
	if group == G.ONBOARD:
		return PopupID.OFFER_ONBOARD
	if group == G.PREMIUM or group == G.PREMIUM_NEW:
		return PopupID.OFFER_PREMIUM
	if group == G.PAID:
		return PopupID.OFFER_PAID
	if group == G.INVERSE:
		return PopupID.OFFER_INVERSE
	if group == G.STARTER:
		return PopupID.OFFER_STATER
	if group == G.SEGMENT:
		return PopupID.OFFER_SEGMENT
	return PopupID.OFFER_OTHERS
