## Event31NetworkHandler — ported from src/game/event/event31/network/Event31NetworkHandler.js (protobuf event31.*)
class_name Event31NetworkHandler
extends RootNetworkHandler

static var _instance: Event31NetworkHandler = null


static func getInstance() -> Event31NetworkHandler:
	if _instance == null:
		_instance = Event31NetworkHandler.new()
	return _instance


static func _decode(type: String, data: PackedByteArray) -> Dictionary:
	return Proto.decode("event31." + type, InPacket.new(data).getFlatBuffer())


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.EVENT_31_INFO:
			onEvent31InfoResponse(_decode("ResponseEvent31Info", data))
			return true
		ProtoCmd.EVENT_31_ENTER:
			onEvent31EnterResponse(_decode("ResponseEvent31Enter", data))
			return true
		ProtoCmd.EVENT_31_SELECT_MAP:
			onEvent31ChangeMapResponse(_decode("ResponseEvent31SelectMap", data))
			return true
		ProtoCmd.EVENT_31_TURN:
			onEvent31TurnResponse(_decode("ResponseEvent31Turn", data))
			return true
		ProtoCmd.EVENT_31_SELECT_MAP_FINISH_GIFT_GROUP:
			onEvent31ChangeFinalGiftResponse(_decode("ResponseEvent31SelectMapFinishGiftGroup", data))
			return true
		ProtoCmd.EVENT_31_RANKING_INFO:
			onEvent31RankingInfoResponse(_decode("ResponseEvent31RankingInfo", data))
			return true
		ProtoCmd.EVENT_31_RANKING_CLAIM:
			onEvent31RankingClaimResponse(_decode("ResponseEvent31RankingClaim", data))
			return true
		ProtoCmd.EVENT_31_UPDATE_TOKEN:
			# JS decodes this with ResponseEvent31RankingClaim, so curToken is undefined there (token shown as NaN);
			# the real message type is used here
			onEvent31UpdateTokenResponse(_decode("ResponseEvent31UpdateToken", data))
			return true
	return false


# ──────────────────────── Requests ────────────────────────

func sendInfoRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_31_INFO)


func sendEvent31EnterRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_31_ENTER)


func sendEvent31ChangeFinalGiftRequest(giftGroup: int) -> void:
	sendProtobuf(ProtoCmd.EVENT_31_SELECT_MAP_FINISH_GIFT_GROUP,
		Proto.encode("event31.RequestEvent31SelectMapFinishGiftGroup", {"giftGroup": giftGroup}))


func sendEvent31ChangeMapRequest(mapId: int) -> void:
	sendProtobuf(ProtoCmd.EVENT_31_SELECT_MAP, Proto.encode("event31.RequestEvent31SelectMap", {"mapId": mapId}))


func sendEvent31TurnRequest(turn: int) -> void:
	var mapId := Event31Data.getInstance().getCurrentMapId()
	sendProtobuf(ProtoCmd.EVENT_31_TURN, Proto.encode("event31.RequestEvent31Turn", {"mapId": mapId, "numTurn": turn}))


func sendEvent31RankingInfoRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_31_RANKING_INFO)


func sendEvent31RankingClaimRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_31_RANKING_CLAIM)


# ──────────────────────── Responses ────────────────────────

static func _cells(mapBuilt: Dictionary) -> Array:
	var cells := []
	for c in mapBuilt.get("cells", []):
		cells.append(Event31Data.CellBuiltData.createFromProtoObject(c))
	return cells


func onEvent31InfoResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	var data := Event31Data.getInstance()
	data.setEnabled(true)
	data.setEXP(float(r.get("timeEnd", 0)))
	data.setToken(float(r.get("curToken", 0)))
	var unit := float(r.get("unit", 0))
	data.setUnitPrice(float(r.get("currency", 0)) / unit if unit != 0 else INF)
	var maps := []
	var configs: Array = r.get("mapConfigs", [])
	for i in configs.size():
		maps.append(Event31Data.MapConfig.create(configs[i], i + 1))
	data.setMapsConfig(maps)
	data.setCurrentMapId(int(r.get("currentMap", 0)))
	data.setHasReward(bool(r.get("hasRankingReward", false)))
	data.setIsRanking(bool(r.get("isRanking", false)))
	data.loadRankIndexCache()
	EventManager.notifyRankingCommonEventT1Info()
	sendEvent31RankingInfoRequest()


func onEvent31EnterResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	var data := Event31Data.getInstance()
	data.setToken(float(r.get("curToken", 0)))
	# Event31GrandPrizeData.createFromProtoObject: milestone ids are their index
	var gp := EventGrandPrizeData.new()
	var ms := []
	var list: Array = r.get("milestones", [])
	for i in list.size():
		var m := EventMilestoneData.new()
		m.setID(i)
		m.setAccumulate(float(list[i].get("tokenRequired", 0)))
		m.setGifts(EventGiftData.readArrayProto(list[i].get("rewards", [])))
		ms.append(m)
	gp.setMilestones(ms)
	gp.setCurrentAccumulate(float(r.get("accToken", 0)))
	data.setGrandPrize(gp)
	data.initMap(int(r.get("mapSize", 0)))
	data.setCurrentFinishMapGiftGroup(int(r.get("currentFinishMapGiftGroup", 0)))
	data.updateMapBuilt(_cells(r.get("mapBuilt", {})), true)
	# ResourceDownloader.downloadGroup(EVENT_31): assets ship with the build
	Event31Module.getInstance().showPopup()
	sendEvent31RankingInfoRequest()


func onEvent31ChangeMapResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	var data := Event31Data.getInstance()
	data.updateMapBuilt(_cells(r.get("mapBuilt", {})), true)
	data.setCurrentMapId(int(r.get("mapId", 0)))
	var popup = Event31Module.getInstance().getPopup()
	if popup:
		popup.changeMapResponse()


func onEvent31ChangeFinalGiftResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	Event31Data.getInstance().setCurrentFinishMapGiftGroup(int(r.get("giftGroup", 0)))
	var popup = Event31Module.getInstance().getPopup()
	if popup:
		popup.changeRewardFinalResponse()


func onEvent31TurnResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	var mapBuilt: Dictionary = r.get("mapBuilt", {})
	var cells := _cells(mapBuilt)
	var data := Event31Data.getInstance()
	data.updateMapBuilt(cells, false)
	var mapFinishRewards := EventGiftData.readArrayProto(mapBuilt.get("mapFinishRewards", []))
	var popup = Event31Module.getInstance().getPopup()
	if popup:
		var spentToken: float = cells.size() * data.getCurrentMapConfig().getCost()
		popup.spentToken(spentToken)
		var token: float = max(0.0, data.getToken() - spentToken)
		data.setToken(token)
		popup.setToken(token)
		popup.turnResponse(cells, mapFinishRewards)


func onEvent31RankingInfoResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	var data := Event31Data.getInstance()
	data.setMinUserRanking(int(r.get("minUser", 0)))
	var rewardsByRank := {}
	for info in r.get("rewards", []):
		var rewards := RewardItemData.createFromProtoObjectArr(info.get("rewards", []))
		for i in range(int(info.get("rankFrom", 0)), int(info.get("rankTo", 0)) + 1):
			rewardsByRank[i] = rewards
	var pbUsers: Array = r.get("users", []).duplicate()
	pbUsers.sort_custom(func(a, b):
		var diff := float(b.get("score", 0)) - float(a.get("score", 0))
		if diff != 0:
			return diff < 0
		return float(a.get("lastUpdated", 0)) < float(b.get("lastUpdated", 0)))
	var users := []
	for i in pbUsers.size():
		var u := EventUserRankingData.createFromProtobufObj(pbUsers[i])
		u.setRewards(rewardsByRank.get(i + 1))
		users.append(u)
	data.setUsersRanking(users)
	var rankingPopup = Event31Module.getInstance().getRankingPopup()
	if rankingPopup:
		if rankingPopup.has_method("markRankingDataReady"):
			rankingPopup.markRankingDataReady()
		rankingPopup.syncData()
	var popup = Event31Module.getInstance().getPopup()
	if popup:
		popup.updateRankStatus()


func onEvent31RankingClaimResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	var data := Event31Data.getInstance()
	var rankingPopup = Event31Module.getInstance().getRankingPopup()
	if int(r.get("returnCode", 0)) == 1:
		data.setHasReward(false)
		if rankingPopup:
			rankingPopup.updateStateBtnClaimGift()
		var rewards := EventRewardUtils.convertItemGiftDataToRewardItemData(EventGiftData.readArrayProto(r.get("rewards", [])))
		RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards))


func onEvent31UpdateTokenResponse(r: Dictionary) -> void:
	var data := Event31Data.getInstance()
	data.setToken(float(r.get("curToken", 0)))
	var popup = Event31Module.getInstance().getPopup()
	if popup:
		popup.syncToken()
