## Event35Manager — ported from src/game/event/event35/Event35Manager.js (+ network/Event35NetworkHandler.js as the
## inner Network, Event35Analytics.js as logAction()). The claim is a claim-all: every pending milestone resolves in one
## response, the popup plays them one after another (NPC jumps, chests open, buffs fly) and the network keeps the
## content / reset that arrive meanwhile until the popup's flow is done (flushDeferredState).
## The room hooks (RoomScene.addEvent35Icon / _collectEvent35Tokens, FreemodeData.collectItem) are called when the
## room has them. ResourceDownloader / LoaderJS groups: everything ships with the build.
class_name Event35Manager
extends RootEventManager

const LOG_TAG := "[Event35Manager]"

static var _instance: Event35Manager = null

var _tokenGained := 0.0
var _requestSequence := 0
var _rewardPopup: Node = null


static func getInstance() -> Event35Manager:
	if _instance == null:
		_instance = Event35Manager.new()
	return _instance


func _init() -> void:
	_data = Event35Data.new()
	_network = Network.new()
	_network._manager = self
	InboxRewardLayer.addEventDelegateProvider(getPopup)


func clearLogin() -> void:
	_data.clearLogin()
	_network.clearSessionState()


func getData() -> Event35Data: return _data
func getNetwork() -> Network: return _network
func setRewardPopup(popup: Node) -> void: _rewardPopup = popup
func getRewardPopup() -> Node: return _rewardPopup if is_instance_valid(_rewardPopup) else null


func createRequestId(prefix: String = "e35") -> String:
	_requestSequence += 1
	return "%s-%d-%d" % [prefix, Time.get_ticks_msec(), _requestSequence]


func bootstrap() -> void:
	_network.sendInfoRequest()


## Event35Analytics.log: SystemModule.sendClientLogRequest(action + payload)
static func logAction(action: String, payload = null) -> void:
	var suffix := " " + JSON.stringify(payload) if payload != null else ""
	var sm = SystemModule.getInstance()  # (sendClientLogRequest is not ported yet)
	if sm.has_method("sendClientLogRequest"):
		sm.call("sendClientLogRequest", action + suffix)


func showPopup() -> void:
	if getData().getMilestones().is_empty():
		bootstrap()
	var parent := PopupManager.getParentForPopup()
	var popupName := "Event35Popup"
	if parent == null or parent.has_node(popupName):
		return
	var popup := Event35Popup.new()
	popup.name = popupName
	parent.add_child(popup)
	popup.show_popup()
	logAction("Event35Open")


func requestJump(milestoneId: int) -> bool:
	var popup = getPopup()
	if popup and popup.isResolvingFlow():
		return false
	var milestone := getData().getMilestoneById(milestoneId)
	if not milestone or not milestone.canJump() or _network.hasPendingRequest():
		return false
	var requestId := createRequestId("jump")
	logAction("Event35JumpTap", {"requestId": requestId, "milestoneId": milestoneId})
	return _network.sendJumpRequest(milestoneId, requestId)


## items: ItemGiftData[]
func claimRewards(items: Array, callback: Callable = Callable()) -> void:
	if items.is_empty():
		if callback.is_valid():
			callback.call()
		return
	Event35Popups.RewardPopup.claim(items, callback)


func showPopupInform(message: String, emo: String) -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := Event35Popups.InformPopup.new()
	popup.setMessage(message)
	popup.setEmo(emo)
	popup.setTextLeft(Localization.text("txt_ok"))
	popup.setLayoutRightVisible(false)
	popup.setBtnCloseVisible(false)
	parent.add_child(popup)
	popup.show_popup()
	return popup


## the room icon is built by the room (not in the event menu): set it directly, then the lobby menus
func refreshReddot() -> void:
	var icon = getIcon()
	if icon and icon.has_method("setRedDotVisible"):
		icon.setRedDotVisible(getData().isAvailable() and getData().hasReddot())
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_35)
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_ALL)


## the cycle completed popup
func showPopupReset() -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := Event35Popups.ResetPopup.new()
	parent.add_child(popup)
	popup.show_popup()
	return popup


func claimTokenFromFreemode(amount: float) -> void:
	if amount > 0:
		_tokenGained += amount


func setTokenFromFreemode(amount: float) -> void:
	_tokenGained = max(0.0, amount)


func getTokenFromFreemode() -> float:
	return _tokenGained


## the torches seen on the popup last time (local, per user); -1 before the first visit
func _getGuideShownKey() -> String:
	var userId := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))  # game.userData.getId()
	return Event35Data.GUIDE_SHOWN_KEY + str(userId) + "_" + str(int(getData().getEXP()))


func hasShownGuide() -> bool:
	return UserData.getBoolFromKey(_getGuideShownKey(), false)


func markGuideShown() -> void:
	UserData.setBoolFromKey(_getGuideShownKey(), true)


func getLastSeenToken() -> float:
	return UserData.getNumberFromKey(Event35Data.LAST_SEEN_TOKEN_KEY, -1, true)


func saveLastSeenToken(value: float) -> void:
	UserData.setNumberFromKey(Event35Data.LAST_SEEN_TOKEN_KEY, max(0.0, floorf(value)), true)


# ──────────────────────── Event35NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event35NetworkHandler]"
	var _manager: Event35Manager = null
	var _pendingRequestId = null
	var _deferredContentInfo = null
	var _deferredResetInfo = null
	var _hasDeferredReset := false
	var _needsContentRefresh := false

	func hasPendingRequest() -> bool: return _pendingRequestId != null
	func clearPendingRequest() -> void: _pendingRequestId = null

	func clearSessionState() -> void:
		_pendingRequestId = null
		_deferredContentInfo = null
		_deferredResetInfo = null
		_hasDeferredReset = false
		_needsContentRefresh = false

	func _isPopupResolving() -> bool:
		var popup = _manager.getPopup()
		return popup != null and popup.isResolvingFlow()

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("event35." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.EVENT_35_INFO:
				onInfoResponse(_decode("ResponseInfo", data))
			ProtoCmd.EVENT_35_CONTENT_INFO:
				onContentInfoResponse(_decode("ResponseContentInfo", data))
			ProtoCmd.EVENT_35_CLAIM:
				onClaimResponse(_decode("ResponseClaim", data))
			ProtoCmd.EVENT_35_UPDATE:
				onUpdateResponse(_decode("ResponseUpdateToken", data))
			ProtoCmd.EVENT_35_RESET:
				onResetEventResponse(_decode("ResponseReset", data))
			_:
				return false
		return true

	func sendInfoRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_35_INFO)

	func sendContentInfoRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_35_CONTENT_INFO)

	## RequestClaim is empty: the claim takes every pending milestone
	func sendJumpRequest(milestoneId: int, requestId: String) -> bool:
		if hasPendingRequest():
			return false
		_beginRequest(requestId, milestoneId)
		sendProtobuf(ProtoCmd.EVENT_35_CLAIM)
		return true

	func _beginRequest(requestId: String, milestoneId: int) -> void:
		_pendingRequestId = requestId
		var milestone := _manager.getData().getMilestoneById(milestoneId)
		if milestone:
			milestone.setState(Event35Data.STATE.REQUESTING)
		EventBus.dispatchCustomEvent(Event35Data.EVENT_JUMP_REQUESTED, {"requestId": requestId, "milestoneId": milestoneId})

	func _failPending(reason: String) -> void:
		var requestId = _pendingRequestId
		_pendingRequestId = null
		sendContentInfoRequest()
		EventBus.dispatchCustomEvent(Event35Data.EVENT_REQUEST_FAILED, {"requestId": requestId, "reason": reason})

	func onInfoResponse(response: Dictionary) -> void:
		var data := _manager.getData()
		data.setEnabled(true)
		data.setEXP(float(response.get("endTime", 0)))
		data.setUnitPrice(float(response.get("unitPrice", 0)))
		data.setToken(float(response.get("token", 0)))
		EventManager.getInstance().refreshMenu()
		if RoomScene.instance and RoomScene.instance.has_method("addEvent35Icon"):
			RoomScene.instance.addEvent35Icon()
		sendContentInfoRequest()

	func onContentInfoResponse(response: Dictionary) -> void:
		if not response.has("info"):
			return
		if _isPopupResolving():
			_deferredContentInfo = response["info"]
			return
		_applyLegacyContent(response["info"])

	func _applyLegacyContent(content: Dictionary) -> void:
		_manager.getData().hydrateContentInfo(content)
		_manager.setTokenFromFreemode(0)
		_manager.refreshReddot()

	## every claimed milestone: the landed pedestal, its rewards, the buff it grants (to the next milestone) and
	## the active buff it consumes
	func onClaimResponse(response: Dictionary) -> void:
		if _pendingRequestId == null:
			return
		var data := _manager.getData()
		var results := []
		var activeBuff := data.getActiveBuff()
		for entry in response.get("claimed", []):
			var milestoneId := int(entry.get("id", 0))
			var milestone := data.getMilestoneById(milestoneId)
			var consumedBuff = null
			if activeBuff and activeBuff.getTargetMilestoneId() == milestoneId:
				consumedBuff = {"type": activeBuff.getType(), "sourceMilestoneId": activeBuff.getSourceMilestoneId(),
					"targetMilestoneId": activeBuff.getTargetMilestoneId()}
			var grantedBuff = _normalizeGrantedBuff(entry.get("buffGranted", 0), milestoneId)
			var pedestals: Array = milestone.getPedestals() if milestone else []
			results.append({
				"requestId": _pendingRequestId,
				"milestoneId": milestoneId,
				"landedChestIndex": Event35Data.MilestoneInfo.pedestalIndexOfType(pedestals, int(entry.get("pedestal", 0))),
				"rewards": entry.get("rewards", []),
				"grantedBuff": grantedBuff,
				"consumedBuff": consumedBuff,
			})
			if consumedBuff:
				activeBuff = null
			if grantedBuff:
				activeBuff = Event35Data.BuffInfo.createFromObject(grantedBuff)
		_applyResults(results)
		_pendingRequestId = null
		if _isPopupResolving():
			_needsContentRefresh = true
		else:
			sendContentInfoRequest()

	func _applyResults(results: Array) -> void:
		var data := _manager.getData()
		var allRewards := []
		for result in results:
			result["grantedBuff"] = _normalizeGrantedBuff(result.get("grantedBuff"), result["milestoneId"])
			var milestone := data.getMilestoneById(result["milestoneId"])
			if milestone:
				milestone.setLandedChestIndex(result["landedChestIndex"])
				var resolvedRewards := _createGifts(result.get("rewards", []))
				milestone.setResolvedRewards(resolvedRewards)
				allRewards.append_array(resolvedRewards)
				milestone.setState(Event35Data.STATE.REVEALING)
			if result.get("consumedBuff"):
				data.clearActiveBuff()
				EventBus.dispatchCustomEvent(Event35Data.EVENT_BUFF_CONSUMED, result["consumedBuff"])
			var granted = result.get("grantedBuff")
			if granted and granted.get("type", 0):
				var buff := Event35Data.BuffInfo.createFromObject(granted)
				data.setActiveBuff(buff)
				EventBus.dispatchCustomEvent(Event35Data.EVENT_BUFF_GRANTED, buff)
			Event35Manager.logAction("Event35JumpResult", {"milestoneId": result["milestoneId"],
				"chestIndex": result["landedChestIndex"]})
		EventBus.dispatchCustomEvent(Event35Data.EVENT_JUMP_RESOLVED, results)
		if not allRewards.is_empty() and not _manager.getPopup():
			(Engine.get_main_loop() as SceneTree).create_timer(0.85).timeout.connect(func():
				_manager.claimRewards(allRewards))

	static func _createGifts(raw: Array) -> Array:
		var result := []
		for r in raw:
			var gift := Event35Data.ChestInfo.createGift(r)
			if gift:
				result.append(gift)
		return result

	## buffGranted is a percent (25 / 50 / 100): the buff of the next milestone
	func _normalizeGrantedBuff(raw, sourceMilestoneId: int):
		if raw == null:
			return null
		if raw is Dictionary:
			return raw
		var percent := float(raw)
		if percent <= 0:
			return null
		var milestones := _manager.getData().getMilestones()
		var targetMilestoneId := 0
		for i in milestones.size() - 1:
			if milestones[i].getID() == sourceMilestoneId:
				targetMilestoneId = milestones[i + 1].getID()
				break
		return {"type": Event35Data.buffTypeFromPercent(percent), "value": percent,
			"sourceMilestoneId": sourceMilestoneId, "targetMilestoneId": targetMilestoneId}

	## response.token is the TOTAL; the gain is total - cached (the room collects it)
	func onUpdateResponse(response: Dictionary) -> void:
		var data := _manager.getData()
		var total := float(response.get("token", 0))
		var gained := total - data.getToken()
		var tokenFree: Dictionary = response.get("tokenFree", {})
		data.setMaxTokenFree(int(tokenFree.get("max", data.getMaxTokenFree())))
		data.setGoldPerToken(float(tokenFree.get("bullet", data.getGoldPerToken())))
		# daily before accBullet: setCurAccGold fires FreeTokenProgress, which reads isLimitTokenFree()
		data.setCurrentTokenFree(int(tokenFree.get("daily", data.getCurrentTokenFree())))
		data.setCurAccGold(float(tokenFree.get("accBullet", 0)))
		if gained > 0:
			data.earnToken(gained)
			if is_instance_valid(RoomScene.instance):
				var fd = FreemodeData.getInstance()
				if fd.has_method("collectItem"):
					fd.collectItem(ItemConstants.ITEM_ID.EVENT_35_TOKEN, gained)
				if RoomScene.instance.has_method("_collectEvent35Tokens"):
					var win := GameUtils.getWinSize(RoomScene.instance)
					RoomScene.instance._collectEvent35Tokens(gained, win * 0.5)

	func onResetEventResponse(response: Dictionary) -> void:
		if _isPopupResolving():
			_deferredResetInfo = response.get("info")
			_hasDeferredReset = true
			return
		_manager.getData().clearActiveBuff()
		if response.has("info"):
			_applyLegacyContent(response["info"])
		EventBus.dispatchCustomEvent(Event35Data.EVENT_CYCLE_RESET)

	## after the popup's flow: the deferred reset, else a fresh content (the claim changed the progression)
	func flushDeferredState() -> void:
		var resetInfo = _deferredResetInfo
		var contentInfo = _deferredContentInfo
		var needsContentRefresh := _needsContentRefresh
		_deferredResetInfo = null
		_deferredContentInfo = null
		var hasDeferredReset := _hasDeferredReset
		_hasDeferredReset = false
		_needsContentRefresh = false
		if hasDeferredReset:
			_manager.getData().clearActiveBuff()
			if resetInfo:
				_applyLegacyContent(resetInfo)
			else:
				sendContentInfoRequest()
			EventBus.dispatchCustomEvent(Event35Data.EVENT_CYCLE_RESET)
			return
		if needsContentRefresh:
			sendContentInfoRequest()
			return
		if contentInfo:
			_applyLegacyContent(contentInfo)

	func onDisconnect() -> void:
		if hasPendingRequest():
			_failPending("disconnect")
