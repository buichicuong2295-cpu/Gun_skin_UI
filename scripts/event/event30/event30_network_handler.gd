## Event30NetworkHandler — ported from src/game/event/event30/network/Event30NetworkHandler.js
class_name Event30NetworkHandler
extends RootNetworkHandler

const LOG_TAG := "[Event30NetworkHandler]"


func _init() -> void:
	_cmdFlag[ProtoCmd.EVENT_30_TURN] = false


func onDisconnect() -> void:
	resetCmd(ProtoCmd.EVENT_30_TURN)


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.EVENT_30_INFO:
			onInfoResponse(_decode("ResponseInfo", data))
			return true
		ProtoCmd.EVENT_30_ENTER:
			onEnterResponse(_decode("ResponseEnter", data))
			return true
		ProtoCmd.EVENT_30_CHANGE_MODE:
			onChangeModeResponse(_decode("ResponseChangeMode", data))
			return true
		ProtoCmd.EVENT_30_TURN:
			onTurnResponse(_decode("ResponseTurn", data))
			return true
		ProtoCmd.EVENT_30_RANKING_INFO:
			onRankingInfoResponse(_decode("ResponseRankingInfo", data))
			return true
		ProtoCmd.EVENT_30_RANKING_CLAIM:
			onRankingClaimResponse(_decode("ResponseRankingClaim", data))
			return true
	return false


static func _decode(type: String, data: PackedByteArray) -> Dictionary:
	return Proto.decode("event30." + type, InPacket.new(data).getFlatBuffer())


# ──────────────────────── Requests ────────────────────────

func sendInfoRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_30_INFO)


func sendEnterRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_30_ENTER)


func sendChangeModeRequest(modeId: int) -> void:
	sendProtobuf(ProtoCmd.EVENT_30_CHANGE_MODE, Proto.encode("event30.RequestChangeMode", {"modeId": modeId}))


func sendTurnRequest(modeId: int, turnAmount: int) -> void:
	if not canSendCmd(ProtoCmd.EVENT_30_TURN):
		return
	var popup = Event30Manager.getInstance().getPopup()
	if popup:
		popup.lockUIs()
	sendProtobuf(ProtoCmd.EVENT_30_TURN, Proto.encode("event30.RequestTurn", {"modeId": modeId, "turnCount": turnAmount}))
	onSendCmd(ProtoCmd.EVENT_30_TURN)


func sendRankingInfoRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_30_RANKING_INFO)


func sendRankingClaimRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_30_RANKING_CLAIM)


# ──────────────────────── Responses ────────────────────────

func _setContent(data: Event30Data, info: Dictionary) -> void:
	data.setMap(EventExchangeData.MapData.createFromProtobuf(info.get("map", {})))
	data.setModes(EventExchangeData.ModeData.createFromProtobufArray(info.get("modes", [])))
	data.setGrandPrize(EventGrandPrizeData.fromProtobuf(info.get("grandPrize", {})))


func onInfoResponse(response: Dictionary) -> void:
	if response.is_empty():
		return
	var data := Event30Manager.getInstance().getData()
	data.setEnabled(true)
	data.setEXP(float(response.get("endTime", 0)))
	data.setToken(float(response.get("token", 0)))
	data.setUnitPrice(float(response.get("unitPrice", 0)))
	data.setIsRanking(bool(response.get("isRanking", false)))
	data.setHasRankingReward(bool(response.get("hasRankingReward", false)))
	if response.has("info"):
		_setContent(data, response["info"])
	data.loadRankIndexCache()
	var rankingPopup = Event30Manager.getInstance().getRankingPopup()
	if rankingPopup and rankingPopup.has_method("updateStateBtnClaimGift"):
		rankingPopup.updateStateBtnClaimGift()
	EventManager.notifyRankingCommonEventT1Info()


func onEnterResponse(response: Dictionary) -> void:
	if response.is_empty():
		return
	var data := Event30Manager.getInstance().getData()
	data.setToken(float(response.get("token", 0)))
	_setContent(data, response.get("info", {}))
	data.setCurrentMode(int(response.get("currentModeId", 0)))
	# ResourceDownloader.downloadGroup(EVENT_30): assets ship with the build
	Event30Manager.getInstance().showPopup()
	# update ranking
	sendRankingInfoRequest()


func onChangeModeResponse(response: Dictionary) -> void:
	if response.is_empty():
		return
	Event30Manager.getInstance().getData().setCurrentMode(int(response.get("modeId", 0)))


func onTurnResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.EVENT_30_TURN)
	if response.is_empty():
		return
	var module := Event30Manager.getInstance()
	var data := module.getData()
	var popup = module.getPopup()
	var token := float(response.get("token", 0))
	var spentToken := data.getToken() - token
	if int(response.get("result", 0)) == 1:
		data.setToken(token)
		var rewards := Event30Utils.getTurnRewards(int(response.get("modeId", 0)), response.get("exchangedGifts", []))
		var subTokenAmount := Event30Utils.getSubTokenAmount(rewards)
		var isQuickPlay := subTokenAmount > 500
		if popup:
			popup.onTurnResult(rewards, response.get("listTokens", []), response.get("exchangedGifts", []), subTokenAmount, isQuickPlay)
			popup.spentToken(spentToken)
			popup.setToken(token)
		sendRankingInfoRequest()
	else:
		PopupManager.showPopupSomethingWentWrong(int(response.get("result", 0)))


func onRankingInfoResponse(response: Dictionary) -> void:
	if response.is_empty():
		return
	var data := Event30Manager.getInstance().getData()
	data.setMinUserRanking(int(response.get("minUser", 0)))
	var rewardsByRank := {}
	for rewardInfo in response.get("rewards", []):
		var rewards := RewardItemData.createFromProtoObjectArr(rewardInfo.get("rewards", []))
		for i in range(int(rewardInfo.get("rankFrom", 0)), int(rewardInfo.get("rankTo", 0)) + 1):
			rewardsByRank[i] = rewards
	var pbUsers: Array = response.get("users", []).duplicate()
	pbUsers.sort_custom(func(a, b):
		var diff := float(b.get("score", 0)) - float(a.get("score", 0))
		if diff != 0:
			return diff < 0
		return float(a.get("lastUpdated", 0)) < float(b.get("lastUpdated", 0)))
	var users := []
	for index in pbUsers.size():
		var userData := EventUserRankingData.createFromProtobufObj(pbUsers[index])
		userData.setRewards(rewardsByRank.get(index + 1))
		users.append(userData)
	data.setUsersRanking(users)

	var rankingPopup = Event30Manager.getInstance().getRankingPopup()
	if rankingPopup:
		if rankingPopup.has_method("markRankingDataReady"):
			rankingPopup.markRankingDataReady()
		rankingPopup.syncData()
	var popup = Event30Manager.getInstance().getPopup()
	if popup:
		popup.updateRankStatus()


func onRankingClaimResponse(response: Dictionary) -> void:
	if response.is_empty():
		return
	var data := Event30Manager.getInstance().getData()
	var rankingPopup = Event30Manager.getInstance().getRankingPopup()
	if int(response.get("result", 0)) == 1:
		data.setHasRankingReward(false)
		if rankingPopup:
			rankingPopup.updateStateBtnClaimGift()
		var rewards := EventRewardUtils.convertItemGiftDataToRewardItemData(ItemGiftData.createFromDataGifts(response.get("rewards", [])))
		RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards), Callable())
