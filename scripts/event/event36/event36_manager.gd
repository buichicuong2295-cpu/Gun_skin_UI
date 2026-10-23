## Event36Manager — ported from src/game/event/event36/Event36Manager.js
## Requests (enter, select resource / bet level, dive, surface, tools, ranking) and their responses: data updates,
## the dive result flow (chest open + ship animation, then the success / fail popup), out of token, ranking claim.
## The JS cc.eventManager custom events are EventBus custom events (Event36Constants.Event); the JS runAction
## fallback delay is a tree timer guarded by the pending serial.
## Ranking-common (looked up by duck typing): getData(), getNetwork().sendInfoRequest(), requestRankingInfo(),
## getPopup().showRankingPopup(), showPopup().
class_name Event36Manager
extends RootEventManager

const LOG_TAG := "[Event36Manager]"
const FAIL_POPUP_FALLBACK_DELAY := 4.5
const EID := EventConstant.EVENT_ID

static var _instance: Event36Manager = null

var _rankingPopup: Node = null
var _pendingFailPopupSerial: int = 0
var _pendingFailPopupListener: Callable
var _pendingShipDiveResponseListener: Callable
var _pendingEarnScoreListener: Callable
var _pendingFallbackToken: int = 0  # the fallback timer of _showDiveResultAfterChestOpen (stopAction)
var _pendingDiveResultResponse = null  # ica.proto.event36.ResponseDive
var _pendingDiveSpentToken: float = 0
var _pendingDiveWasFirstDive := false
var _pendingDiveEarnScorePlayed := false
var _pendingChestOpenFinished := false
var _pendingShipDiveResponseFinished := false
var _pendingSurfaceResponseCallback: Callable
var _pendingDiveClearAfterResultPopup := false


static func getInstance() -> Event36Manager:
	if _instance == null:
		_instance = Event36Manager.new()
	return _instance


func _init() -> void:
	_data = Event36Data.new()
	_network = Event36NetworkHandler.new()
	(_network as Event36NetworkHandler).setManager(self)


func getData() -> Event36Data: return _data
func getNetwork() -> Event36NetworkHandler: return _network


func clearLogin() -> void:
	_clearPendingFailPopup()
	_pendingDiveClearAfterResultPopup = false
	_data.clearLogin()


func setPopup(popup: Node) -> void:
	super(popup)
	if not popup:
		_clearPendingFailPopup()


func bootstrap() -> void:
	pass


func showPopup() -> void:
	requestEnter()


## ResourceDownloader.downloadGroup(EVENT_36): the resources ship with the build
func _openPopup() -> void:
	var parent := PopupManager.getParentForPopup()
	var popupName := "Event36Popup"
	if not is_instance_valid(parent) or parent.has_node(popupName):
		return
	var popup := Event36Popup.new()
	popup.name = popupName
	parent.add_child(popup)
	popup.show_popup()


func refreshReddot() -> void:
	var icon = getIcon()
	if icon and icon.has_method("setRedDotVisible"):
		icon.setRedDotVisible(getData().isAvailable() and getData().hasReddot())
	EventManager.getInstance().refreshEvent(EID.EVENT_36)
	EventManager.getInstance().refreshEvent(EID.EVENT_ALL)


func _dispatchUpdateInfo() -> void:
	EventBus.dispatchCustomEvent(Event36Constants.Event.UpdateInfo, _data)


func _syncPopupDiveButtonsUpdateInfo() -> void:
	_clearPendingDiveBeforeResultSync()
	_dispatchUpdateInfo()
	var popup = getPopup()
	if popup and popup.has_method("_syncDiveButtons"):
		popup._syncDiveButtons(_data)


func _clearPendingDiveBeforeResultSync() -> void:
	if not _pendingDiveClearAfterResultPopup:
		return
	_pendingDiveClearAfterResultPopup = false
	getData().setCurrentDive(null)


func _dispatchSearchCleared() -> void:
	EventBus.dispatchCustomEvent(Event36Constants.Event.SearchCleared)


func _dispatchEvent(eventName: String, payload = null) -> void:
	EventBus.dispatchCustomEvent(eventName, payload)


## returnCode / resultCode / result: whichever the response type has
func _getReturnCode(response) -> int:
	if not response is Dictionary:
		return 0
	for key in ["returnCode", "resultCode", "result"]:
		if response.has(key):
			return int(Event36Constants.toNumber(response[key]))
	return 0


func _isSuccessResponse(response) -> bool:
	return _getReturnCode(response) == 1


func _isSuccessResultCode(response) -> bool:
	return _getReturnCode(response) == 1


func _isOutOfTokenResponse(response) -> bool:
	return _getReturnCode(response) == Event36Constants.ResultCode.OUT_OF_TOKEN


func _notifyBot(textKey: String) -> void:
	NotificationLayer.getInstance().notifyBot(Localization.text(textKey))


func _notifyErrorCode(response) -> void:
	NotificationLayer.getInstance().notifyBot(str(_getReturnCode(response)))


## Object.hasOwnProperty on a protobufjs message = the field was on the wire. Proto3 does not send defaults and
## Proto.decode fills them in: a field is "present" when it is not its default (0 / "" / false / [] / null).
func _hasField(response, fieldName: String) -> bool:
	if not response is Dictionary or not response.has(fieldName):
		return false
	var v = response[fieldName]
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String or v is Array or v is Dictionary:
		return not v.is_empty()
	return true


# ──────────────────────── requests ────────────────────────

func requestEnter() -> void:
	getNetwork().sendEnterRequest()


func requestSelectResource(resourceItemId: int) -> void:
	getNetwork().sendSelectResourceRequest(resourceItemId)


func requestSelectBetLevel(betLevelId: int) -> void:
	getNetwork().sendSelectBetLevelRequest(betLevelId)


func showPopupOutOfToken(missingToken: float = 0) -> void:
	var popupName := "PopupEvent36OutOfToken"
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(popupName):
		return
	missingToken = Event36Constants.toNumber(missingToken)
	if missingToken <= 0:
		missingToken = getMissingDiveTokenByBetLevelId(getData().getSelectedBetLevelId())
	var formattedMissing := MeowUtils.formatNumber(missingToken, 13, true)
	var message := Localization.text("txt_event35_not_enough_token").replace("{1}", formattedMissing) \
		.replace("{2}", Localization.text("txt_event36_token"))
	var popup := PopupConfirmWithEmo.new()
	popup.name = popupName
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setEmo("event36_fuel_icon_big.png")
	popup.setMessage(message)
	popup.setBtnFontSize(28)
	popup.setStringYes(Localization.text("TXT_BUY_MORE"))
	popup.setStringNo(Localization.text("TXT_FIND_MORE"))
	popup.setYesFunc(func(): _openPiggyBankForMissingToken(missingToken))
	popup.setNoFunc(func():
		var eventPopup = getPopup()
		if eventPopup:
			eventPopup.hide_popup()
		QuestModule.getInstance().showQuestLayer())


func getMissingDiveTokenByBetLevelId(betLevelId: int) -> float:
	var betLevel := getData().getBetLevelInfoById(betLevelId)
	if not betLevel:
		return 0
	var cost := Event36Constants.toNumber(betLevel.getTokenPerTurn())
	var token := Event36Constants.toNumber(getData().getToken())
	return maxf(0, cost - token)


func hasEnoughTokenForDiveBetLevel(betLevelId: int) -> bool:
	return getMissingDiveTokenByBetLevelId(betLevelId) <= 0


func openPiggyBankForMinBetLevelTokenCost() -> void:
	if not Event15Data.getInstance().isAvailable():
		return
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func(_r = null):
		if not Event15Data.getInstance().isAvailable():
			return
		Event15Manager.getInstance().showPopup(Callable(), 0, _suggestPiggyPackIdForMinBetLevelTokenCost(), null, true))


func _openPiggyBankForMissingToken(missingToken: float = 0) -> void:
	if not Event15Data.getInstance().isAvailable():
		return
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func(_r = null):
		if not Event15Data.getInstance().isAvailable():
			return
		Event15Manager.getInstance().showPopup(Callable(), 0, _suggestPiggyPackId(missingToken), null, true))


static func _packField(pack, key: String):
	if pack is Dictionary:
		return pack.get(key)
	if pack is Object:
		return pack.get(key)
	return null


## the cheapest pack giving enough tokens for the cheapest bet level, else the biggest
func _suggestPiggyPackIdForMinBetLevelTokenCost() -> int:
	var packs: Array = Event15Data.getInstance().getPacks()
	if packs.is_empty():
		return -1
	var minTokenCost := Event36Constants.toNumber(getData().getMinTokenPerTurn())
	var unitPrice := Event36Constants.toNumber(getData().getUnitPrice())
	if minTokenCost <= 0 or unitPrice <= 0:
		return -1
	return _choosePack(packs, func(price: float): return floorf(price / unitPrice) >= minTokenCost)


func _suggestPiggyPackId(missingToken: float = 0) -> int:
	var packs: Array = Event15Data.getInstance().getPacks()
	if packs.is_empty():
		return -1
	missingToken = Event36Constants.toNumber(missingToken)
	if missingToken <= 0:
		missingToken = getMissingDiveTokenByBetLevelId(getData().getSelectedBetLevelId())
	var unitPrice := Event36Constants.toNumber(getData().getUnitPrice())
	if unitPrice <= 0 or missingToken <= 0:
		return -1
	var rate := _piggyTokenRate()
	return _choosePack(packs, func(price: float): return floorf(floorf(price / unitPrice) * rate) >= missingToken)


## cheapestEnough || biggest
func _choosePack(packs: Array, isEnough: Callable) -> int:
	var cheapestEnough = null
	var cheapestPrice := 0.0
	var biggest = null
	var biggestPrice := 0.0
	for pack in packs:
		if not pack:
			continue
		var price := Event36Constants.toNumber(_packField(pack, "price"))
		if price <= 0:
			continue
		if biggest == null or price > biggestPrice:
			biggest = pack
			biggestPrice = price
		if not isEnough.call(price):
			continue
		if cheapestEnough == null or price < cheapestPrice:
			cheapestEnough = pack
			cheapestPrice = price
	var chosen = cheapestEnough if cheapestEnough != null else biggest
	return int(Event36Constants.toNumber(_packField(chosen, "id"), -1)) if chosen != null else -1


func _piggyTokenRate() -> float:
	var channel := Event15Manager.getInstance().getCurrentPayChannel()
	var shopData = ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var rate: float = shopData.getTokenRate(channel) if shopData else 0.0
	return rate if rate > 0 else 1.0


func requestDive() -> void:
	_dispatchSearchCleared()
	getNetwork().sendDiveRequest()


## callback(response, successPopup or null)
func requestSurface(callback: Callable = Callable()) -> void:
	_dispatchSearchCleared()
	_pendingSurfaceResponseCallback = callback
	getNetwork().sendSurfaceRequest()


func requestUseMineDetector() -> void:
	getNetwork().sendUseMineDetectorRequest()


func requestUseBuoy() -> void:
	getNetwork().sendUseBuoyRequest()


func requestRankingInfo() -> void:
	getNetwork().sendRankingInfoRequest()


func requestRankingClaim() -> void:
	getNetwork().sendRankingClaimRequest()


# ──────────────────────── lifecycle response ────────────────────────

func onInfoResponse(response) -> void:
	if not response is Dictionary:
		return
	getData().hydrateInfo(response)
	EventManager.getInstance().refreshMenu()
	var rankingPopup = getRankingPopup()
	if rankingPopup and rankingPopup.has_method("updateStateBtnClaimGift"):
		rankingPopup.updateStateBtnClaimGift()
	EventManager.notifyRankingCommonEventT1Info()


func onEnterResponse(response) -> void:
	if not response is Dictionary:
		return
	getData().hydrateContent(response.get("info"))
	_openPopup()
	requestRankingInfo()


# ──────────────────────── selection response ────────────────────────

func onSelectResourceResponse(response) -> void:
	if not response is Dictionary:
		return
	getData().setLastActionResultCode(_getReturnCode(response))
	if _isSuccessResponse(response):
		getData().setSelectedResourceItemId(response.get("resourceItemId", 0))
	_dispatchUpdateInfo()


func onSelectBetLevelResponse(response) -> void:
	if not response is Dictionary:
		return
	getData().setLastActionResultCode(_getReturnCode(response))
	if _isSuccessResponse(response):
		getData().setSelectedBetLevelId(response.get("betLevelId", 0))
	else:
		getData().clearPendingDiveBetLevelId()
	_dispatchUpdateInfo()


# ──────────────────────── dive / tool response ────────────────────────

func onDiveResponse(response) -> void:
	if not response is Dictionary:
		return
	var data := getData()
	var spentToken := 0.0
	var isFirstDive := data.getCurrentDive() == null
	var wasBuoyArmed := _isBuoyArmed()
	# Proto3 may omit token when a paid first dive leaves a zero balance.
	var hasTokenBalance := _hasField(response, "token") or _isFirstPaidDiveResponse(response, isFirstDive)
	var token := Event36Constants.toNumber(response.get("token", 0))
	if _isSuccessResponse(response) and hasTokenBalance:
		spentToken = maxf(0, Event36Constants.toNumber(data.getToken()) - token)
	data.setLastActionResultCode(_getReturnCode(response))
	data.setLastDiveOutcome(response.get("outcome", 0))
	if hasTokenBalance:
		if _isSuccessResponse(response):
			data.setTokenSilently(token)
		else:
			data.setToken(token)
	if _hasField(response, "freeDiveRemaining"):
		data.setFreeDiveRemaining(response["freeDiveRemaining"])
	elif _isFirstFreeDiveResponse(response, isFirstDive):
		data.setFreeDiveRemaining(maxi(0, data.getFreeDiveRemaining() - 1))
	data.setLastActionRewards(data.parseDataGifts(response.get("autoSurfaceRewards", [])))
	var diveAnimationState := _createDiveAnimationStateFromResponse(response, isFirstDive)
	var shouldDeferDiveClear := _shouldDeferDiveClearUntilResultPopup(response, isFirstDive, diveAnimationState)

	if response.get("dive") != null:
		data.setCurrentDive(_createDiveStateFromResponse(response, isFirstDive))
	elif _isSuccessResponse(response) and int(Event36Constants.toNumber(response.get("outcome", 0))) != Event36Constants.DiveOutcome.CONTINUE:
		if shouldDeferDiveClear:
			if not data.getCurrentDive() and diveAnimationState:
				data.setCurrentDive(diveAnimationState)
			_pendingDiveClearAfterResultPopup = true
		else:
			data.setCurrentDive(null)
	if _isSuccessResponse(response):
		_clearToolActionStates()
		data.increaseLastDiveResponseSerial()
	data.clearPendingDiveBetLevelId()

	if _isOutOfTokenResponse(response):
		_dispatchUpdateInfo()
		showPopupOutOfToken()
		return
	if _isSuccessResponse(response):
		_playDiveResponseChestFlow(response, isFirstDive, spentToken, wasBuoyArmed, diveAnimationState)
		return
	_dispatchUpdateInfo()


func _createDiveStateFromResponse(response, isFirstDive: bool) -> Event36DiveStateData:
	var diveState := Event36DiveStateData.createFromProtobuf(response.get("dive") if response is Dictionary else null)
	if not diveState:
		return null
	if _isFirstFreeDiveResponse(response, isFirstDive):
		var freeBetLevel := getData().getFreeDiveBetLevelInfo()
		if freeBetLevel:
			diveState.setBetLevelId(freeBetLevel.getID())
	return diveState


func _createDiveAnimationStateFromResponse(response, isFirstDive: bool) -> Event36DiveStateData:
	if response is Dictionary and response.get("dive") != null:
		return _createDiveStateFromResponse(response, isFirstDive)
	var currentDive := getData().getCurrentDive()
	if currentDive:
		return currentDive
	if not _isFirstFreeDiveResponse(response, isFirstDive):
		return null
	var freeBetLevel := getData().getFreeDiveBetLevelInfo()
	if not freeBetLevel:
		return null
	var diveState := Event36DiveStateData.new()
	diveState.setCurrentTier(0)
	diveState.setBetLevelId(freeBetLevel.getID())
	return diveState


func _isFirstPaidDiveResponse(response, isFirstDive: bool) -> bool:
	if not isFirstDive or not _isSuccessResponse(response):
		return false
	var data := getData()
	var betLevelId := data.getPendingDiveBetLevelId() if data.hasPendingDiveBetLevelId() else data.getSelectedBetLevelId()
	var betLevel := data.getBetLevelInfoById(betLevelId)
	return betLevel != null and Event36Constants.toNumber(betLevel.getTokenPerTurn()) > 0


## A free dive may still include the unchanged token balance.
func _isFirstFreeDiveResponse(response, isFirstDive: bool) -> bool:
	var data := getData()
	return isFirstDive and _isSuccessResponse(response) and data.hasPendingDiveBetLevelId() \
		and data.isFreeDiveBetLevel(data.getPendingDiveBetLevelId())


func _shouldDeferDiveClearUntilResultPopup(response, isFirstDive: bool, diveAnimationState) -> bool:
	return _isBombDiveResponse(response) and _isDiveFinished(response) \
		and _getResultRewards(response.get("autoSurfaceRewards", [])).size() <= 0 \
		and _isFreeDiveAnimationState(response, isFirstDive, diveAnimationState)


func _isFreeDiveAnimationState(response, isFirstDive: bool, diveAnimationState) -> bool:
	if _isFirstFreeDiveResponse(response, isFirstDive):
		return true
	if diveAnimationState and diveAnimationState.hasBetLevelId():
		return getData().isFreeDiveBetLevel(diveAnimationState.getBetLevelId())
	return getData().isCurrentDiveFreeDive()


func _playDiveResponseChestFlow(response, isFirstDive: bool, spentToken: float, wasBuoyArmed: bool,
		diveAnimationState) -> void:
	_clearPendingFailPopup()
	_pendingDiveResultResponse = response
	_pendingDiveWasFirstDive = isFirstDive
	_pendingDiveSpentToken = spentToken
	_pendingDiveEarnScorePlayed = false
	var serial := getData().getLastDiveResponseSerial()
	print("[Event36Dive] ChestOpenStarted serial=", serial, " isFirstDive=", isFirstDive, " outcome=",
		response.get("outcome"), " isBomb=", _isBombDiveResponse(response), " wasBuoyArmed=", wasBuoyArmed,
		" hasDiveState=", diveAnimationState != null)
	_showDiveResultAfterChestOpen(serial)
	EventBus.dispatchCustomEvent(Event36Constants.Event.ChestOpenStarted, {
		"serial": serial,
		"eventData": getData(),
		"isBomb": _isBombDiveResponse(response),
		"wasBuoyArmed": wasBuoyArmed,
		"diveAnimationState": diveAnimationState,
	})


func _showDiveResultPopup(response) -> Node:
	if not _isSuccessResponse(response) or not _isDiveFinished(response):
		return null
	var rewards := _getResultRewards(response.get("autoSurfaceRewards", []))
	if rewards.size() > 0:
		return Event36SuccessPopup.showPopup(rewards, getPopup(), _syncPopupDiveButtonsUpdateInfo)
	return Event36FailPopup.showPopup(_syncPopupDiveButtonsUpdateInfo)


func _showDiveResultAfterChestOpen(serial: int) -> void:
	_pendingFailPopupSerial = serial
	_pendingChestOpenFinished = false
	_pendingShipDiveResponseFinished = false
	_pendingFailPopupListener = EventBus.addCustomListener(Event36Constants.Event.ChestOpenFinished,
		_onChestOpenFinishedForFailPopup)
	_pendingShipDiveResponseListener = EventBus.addCustomListener(Event36Constants.Event.ShipDiveResponseFinished,
		_onShipDiveResponseFinishedForFailPopup)
	_pendingEarnScoreListener = EventBus.addCustomListener(Event36Constants.Event.ChestOpenEarnScoreReady,
		_onChestOpenEarnScoreReady)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		_pendingFallbackToken += 1
		var token := _pendingFallbackToken
		tree.create_timer(FAIL_POPUP_FALLBACK_DELAY).timeout.connect(func():
			if token == _pendingFallbackToken:
				_showPendingFailPopup())


static func _serialOf(payload) -> int:
	return int(payload.get("serial", 0)) if payload is Dictionary else 0


func _onChestOpenFinishedForFailPopup(payload = null) -> void:
	if not payload is Dictionary or _serialOf(payload) != _pendingFailPopupSerial:
		return
	_pendingChestOpenFinished = true
	_tryFinishPendingDiveResponse()


func _onShipDiveResponseFinishedForFailPopup(payload = null) -> void:
	if not payload is Dictionary or _serialOf(payload) != _pendingFailPopupSerial:
		return
	_pendingShipDiveResponseFinished = true
	_tryFinishPendingDiveResponse()


func _onChestOpenEarnScoreReady(payload = null) -> void:
	if not payload is Dictionary or _serialOf(payload) != _pendingFailPopupSerial:
		return
	_playPendingFirstDiveSpentTokenFlow()


func _showPendingFailPopup() -> void:
	if not _pendingFailPopupSerial:
		return
	_finishPendingDiveResponse()


func _tryFinishPendingDiveResponse() -> void:
	if not _pendingChestOpenFinished or not _pendingShipDiveResponseFinished:
		return
	_finishPendingDiveResponse()


func _finishPendingDiveResponse() -> void:
	if not _pendingFailPopupSerial:
		return
	var response = _pendingDiveResultResponse
	var isFirstDive := _pendingDiveWasFirstDive
	var spentToken := _pendingDiveSpentToken
	var shouldPlaySpentTokenFlow := isFirstDive and spentToken > 0 and not _pendingDiveEarnScorePlayed
	_clearPendingFailPopup()
	if not getPopup():
		return
	if shouldPlaySpentTokenFlow:
		_playFirstDiveSpentTokenFlow(spentToken)
	if _shouldDeferDiveResultSyncUntilPopupClosed(response):
		if not _showDiveResultPopup(response):
			_syncPopupDiveButtonsUpdateInfo()
		return
	_syncPopupDiveButtonsUpdateInfo()
	_showDiveResultPopup(response)


func _shouldDeferDiveResultSyncUntilPopupClosed(response) -> bool:
	return _isSuccessResponse(response) and _isDiveFinished(response)


func _clearPendingFailPopup() -> void:
	if _pendingFailPopupListener.is_valid():
		EventBus.removeListener(Event36Constants.Event.ChestOpenFinished, _pendingFailPopupListener)
		_pendingFailPopupListener = Callable()
	if _pendingShipDiveResponseListener.is_valid():
		EventBus.removeListener(Event36Constants.Event.ShipDiveResponseFinished, _pendingShipDiveResponseListener)
		_pendingShipDiveResponseListener = Callable()
	if _pendingEarnScoreListener.is_valid():
		EventBus.removeListener(Event36Constants.Event.ChestOpenEarnScoreReady, _pendingEarnScoreListener)
		_pendingEarnScoreListener = Callable()
	_pendingFallbackToken += 1  # stopAction(_pendingFailPopupAction)
	_pendingFailPopupSerial = 0
	_pendingDiveResultResponse = null
	_pendingDiveSpentToken = 0
	_pendingDiveWasFirstDive = false
	_pendingDiveEarnScorePlayed = false
	_pendingChestOpenFinished = false
	_pendingShipDiveResponseFinished = false


func _playPendingFirstDiveSpentTokenFlow() -> void:
	if _pendingDiveEarnScorePlayed:
		return
	_pendingDiveEarnScorePlayed = true
	if _pendingDiveWasFirstDive and _pendingDiveSpentToken > 0:
		_playFirstDiveSpentTokenFlow(_pendingDiveSpentToken)


func _playFirstDiveSpentTokenFlow(spentToken: float) -> void:
	var popup = getPopup()
	if popup and popup.has_method("spentItem"):
		popup.spentItem(spentToken)
	if popup and popup.has_method("earnGrandPrizeScore"):
		popup.earnGrandPrizeScore(spentToken)


func _isDiveFinished(response) -> bool:
	return response is Dictionary and response.get("dive") == null \
		and int(Event36Constants.toNumber(response.get("outcome", 0))) != Event36Constants.DiveOutcome.CONTINUE


func _isBombDiveResponse(response) -> bool:
	return _isSuccessResponse(response) and Event36Constants.isBombDiveOutcome(response.get("outcome", 0))


## ica.proto.common.DataGift[] -> collapsed RewardItemData[]
func _getResultRewards(dataGifts) -> Array:
	var gifts := ItemGiftData.createFromDataGifts(dataGifts if dataGifts is Array else [])
	var rewards := EventRewardUtils.convertItemGiftDataToRewardItemData(gifts)
	return EventRewardUtils.collapseGifts(rewards)


func onSurfaceResponse(response) -> void:
	if not response is Dictionary:
		return
	var callback := _pendingSurfaceResponseCallback
	_pendingSurfaceResponseCallback = Callable()
	getData().setLastActionResultCode(_getReturnCode(response))
	getData().setLastActionRewards(getData().parseDataGifts(response.get("rewards", [])))
	if _isSuccessResponse(response):
		getData().setCurrentDive(null)
		_clearToolActionStates()
	if _shouldDeferSurfaceResultSyncUntilPopupClosed(response):
		if not _showSurfaceResultPopup(response, callback):
			_dispatchUpdateInfo()
		return
	_dispatchUpdateInfo()
	_showSurfaceResultPopup(response, callback)
	if not _isSuccessResponse(response) and callback.is_valid():
		callback.call(response, null)


func _shouldDeferSurfaceResultSyncUntilPopupClosed(response) -> bool:
	return _isSuccessResponse(response) and _getResultRewards(response.get("rewards", [])).size() > 0


func _showSurfaceResultPopup(response, callback: Callable) -> Node:
	if not _isSuccessResponse(response):
		return null
	var rewards := _getResultRewards(response.get("rewards", []))
	if rewards.size() > 0:
		var popup := Event36SuccessPopup.showPopup(rewards, getPopup(), _dispatchUpdateInfo)
		if callback.is_valid():
			callback.call(response, popup)
		return popup
	if callback.is_valid():
		callback.call(response, null)
	return null


func onUseMineDetectorResponse(response) -> void:
	if not response is Dictionary:
		return
	var data := getData()
	var spentToken := 0.0
	if _isSuccessResultCode(response) and _hasField(response, "token"):
		spentToken = maxf(0, Event36Constants.toNumber(data.getToken()) - Event36Constants.toNumber(response["token"]))
	data.setLastActionResultCode(_getReturnCode(response))
	if _isSuccessResultCode(response):
		_increaseMineDetectorUsedCountThisTurn()
		_notifyBot("txt_use_detector_success")
	else:
		_notifyErrorCode(response)
	if response.get("tools") != null:
		data.setTools(Event36ToolStateData.createFromProtobuf(response["tools"]))
	if _isSuccessResultCode(response) and _hasRevealedNextTier():
		data.increaseLastMineDetectorResponseSerial()
	if _hasField(response, "token"):
		data.setToken(Event36Constants.toNumber(response["token"]))
	_dispatchUpdateInfo()
	if _isSuccessResultCode(response):
		_dispatchEvent(Event36Constants.Event.MineDetectorUsed, {"eventData": data, "spentToken": spentToken})


func onUseBuoyResponse(response) -> void:
	if not response is Dictionary:
		return
	var data := getData()
	data.setLastActionResultCode(_getReturnCode(response))
	if _isSuccessResultCode(response):
		_spendBuoyDiamond()
		_increaseBuoyUsedCountThisTurn()
		_notifyBot("txt_use_bouy_success")
	else:
		_notifyErrorCode(response)
	if response.get("tools") != null:
		data.setTools(Event36ToolStateData.createFromProtobuf(response["tools"]))
	_dispatchUpdateInfo()
	if _isSuccessResultCode(response):
		_dispatchEvent(Event36Constants.Event.BuoyUsed, {"eventData": data})


## game.userData.setGem(gem - price): the diamonds are LobbyModule's "ticket"
func _spendBuoyDiamond() -> void:
	var price := _getCurrentBuoyPriceDiamond()
	if price <= 0:
		return
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["ticket"] = maxf(0, Event36Constants.toNumber(me.get("ticket", 0)) - price)


func _getCurrentBuoyPriceDiamond() -> float:
	var data := getData()
	var currentDive := data.getCurrentDive()
	var currentTier: Event36TierData = null
	if currentDive:
		currentTier = data.getTierRewardInfoForDive(currentDive, currentDive.getCurrentTier())
	else:
		var betLevel := data.getSelectedBetLevelInfo()
		var tiers: Array = betLevel.getTierRewards() if betLevel else []
		currentTier = tiers[0] if tiers.size() > 0 else null
	return Event36Constants.toNumber(currentTier.getBuoyPriceDiamond()) if currentTier else 0.0


func _increaseMineDetectorUsedCountThisTurn() -> void:
	var currentDive := getData().getCurrentDive()
	if currentDive:
		currentDive.setMineDetectorUsedCountThisTurn(currentDive.getMineDetectorUsedCountThisTurn() + 1)


func _hasRevealedNextTier() -> bool:
	var tools := getData().getTools()
	return tools != null and tools.getRevealedNextTier() > 0


func _isBuoyArmed() -> bool:
	var tools := getData().getTools()
	return tools != null and tools.isBuoyArmed()


func _increaseBuoyUsedCountThisTurn() -> void:
	var currentDive := getData().getCurrentDive()
	if currentDive:
		currentDive.setBuoyUsedCountThisTurn(currentDive.getBuoyUsedCountThisTurn() + 1)


func _clearToolActionStates() -> void:
	var tools := getData().getTools()
	if not tools:
		return
	tools.setRevealedNextTier(0)
	tools.setBuoyArmed(false)


# ──────────────────────── ranking response ────────────────────────

func onRankingInfoResponse(response) -> void:
	if not response is Dictionary:
		return
	getData().hydrateRankingInfo(response)
	_dispatchUpdateInfo()
	var rankingPopup = getRankingPopup()
	if rankingPopup:
		if rankingPopup.has_method("markRankingDataReady"):
			rankingPopup.markRankingDataReady()
		rankingPopup.setData(getData().getUsersRanking(), getData().getRankingRewards())


func onRankingClaimResponse(response) -> void:
	if not response is Dictionary:
		return
	getData().setLastActionResultCode(_getReturnCode(response))
	getData().setLastActionRewards(getData().parseDataGifts(response.get("rewards", [])))
	if _isSuccessResponse(response):
		getData().setHasRankingReward(false)
		var rewards := EventRewardUtils.convertItemGiftDataToRewardItemData(
			ItemGiftData.createFromDataGifts(response.get("rewards", [])))
		RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards), Callable())
		_dispatchUpdateInfo()
		var rankingPopup = getRankingPopup()
		if rankingPopup:
			rankingPopup.updateStateBtnClaimGift()
		EventManager.getInstance().refreshMenu()


func getRankingPopup() -> Node:
	return _rankingPopup if is_instance_valid(_rankingPopup) else null


func setRankingPopup(value: Node) -> void:
	_rankingPopup = value


## the lobby icon (EventItem.create(EVENT_36))
func createIcon() -> Node:
	return Event36Icon.new()
