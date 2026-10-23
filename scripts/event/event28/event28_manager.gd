## Event28Manager — ported from src/game/event/event28/Event28Manager.js (+ network/Event28NetworkHandler.js as the
## inner Network): "train trip" event. Enter opens the Event28 screen (ScreenMgr EVENT_28).
## The rewards go into the inventory when the scene's claim is done (Event28Layer.onClaimDone).
class_name Event28Manager
extends RootEventManager

const LOG_TAG := "[Event28Manager]"

static var _instance: Event28Manager = null

var _turnCost: float = 0
var _resetCost: float = 0
var _rankingPopup: Node = null


static func getInstance() -> Event28Manager:
	if _instance == null:
		_instance = Event28Manager.new()
	return _instance


func _init() -> void:
	_data = Event28Data.new()
	_network = Network.new()
	_network.setManager(self)


func getData() -> Event28Data: return _data
func getNetwork() -> Network: return _network
func getRankingPopup() -> Node: return _rankingPopup if is_instance_valid(_rankingPopup) else null
func setRankingPopup(v: Node) -> void: _rankingPopup = v


## ResourceDownloader.downloadGroup(EVENT_28): assets ship with the build
func play() -> void:
	_network.sendEnterRequest()


func getTutorialKey() -> String:
	return "event28_tutorial_{1}".replace("{1}", str(EventRankingData._myUserId()))


func hasTutorial() -> bool:
	return not UserData.getBoolFromKey(getTutorialKey(), false)


func markTutorial() -> void:
	UserData.setBoolFromKey(getTutorialKey(), true)


func onInfoResponse(r: Dictionary) -> void:
	var data := getData()
	data.setEnabled(true)
	data.setEXP(float(r.get("timeEnd", 0)))
	data.setUnitPrice(float(r.get("currency", 0)))
	data.setUnitToken(float(r.get("unit", 0)))
	data.setToken(float(r.get("userToken", 0)))
	var grandGifts := []
	for g in r.get("grandGiftGroups", []):
		grandGifts.append(Event28Data.GiftData.createFromProtoObject(g))
	data.setIsRanking(bool(r.get("isRanking", false)))
	data.setHasReward(bool(r.get("hasRankingReward", false)))
	data.setGrandPrizeOptions(grandGifts)
	requestRankingInfo()
	EventManager.notifyRankingCommonEventT1Info()
	updateCommonData(r)


## Event28SessionInfo | ResponseEvent28Info
func updateCommonData(sessionInfo: Dictionary) -> void:
	getData().setTokenPerTurn(float(sessionInfo.get("tokenPerRound", 0)))
	getData().setTokenQuickPlay(float(sessionInfo.get("tokenQuickPlay", 0)))
	getData().setQuickPlayCount(int(sessionInfo.get("quickPlayCount", 0)))


func onEnterResponse(r: Dictionary) -> void:
	requestRankingInfo()
	_updateSessionInfo(r.get("sessionInfo", {}))
	openScene()


func _updateSessionInfo(sessionInfo: Dictionary) -> void:
	updateCommonData(sessionInfo)
	var data := getData()
	data.setToken(float(sessionInfo.get("userToken", 0)))
	var gifts := []
	for o in sessionInfo.get("rewardGroups", []):
		gifts.append(Event28Data.GiftData.createFromProtoObject(o))
	gifts.sort_custom(func(a, b): return a.compareTo(b) < 0)
	data.setGifts(gifts)
	data.setIsChosenGiftParis(bool(sessionInfo.get("isSelectGrandGift", false)))
	data.setLastGroupId(int(sessionInfo.get("lastGroupId", 0)))
	data.setTicketToReset(float(sessionInfo.get("ticketToReset", 0)))


func openScene() -> void:
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.EVENT_28)


func onTurnResponse(r: Dictionary) -> void:
	var data := getData()
	data.setTokenPerTurn(float(r.get("tokenPerRound", 0)))
	data.setToken(float(r.get("userToken", 0)))
	data.setTokenQuickPlay(float(r.get("tokenQuickPlay", 0)))
	data.setQuickPlayCount(int(r.get("quickPlayCount", 0)))
	data.setTicketToReset(float(r.get("ticketToReset", 0)))
	var rewardGroupIds := []
	for id in r.get("rewardGroupIds", []):
		rewardGroupIds.append(int(id))
	var rewardMap := data.getRewardMap(rewardGroupIds, true)
	var rewards := []
	for itemId in rewardMap:
		rewards.append(RewardItemData.createWithData(itemId, rewardMap[itemId]))
	var cost := _turnCost
	_turnCost = 0
	var scene = getScene()
	if scene:
		scene.onTurnResponse(rewardGroupIds, rewards, cost)


func requestChooseGift(id: int) -> void:
	_network.sendProtobuf(ProtoCmd.EVENT_28_CHOOSE_GRAND_PRIZE,
		Proto.encode("event28.RequestEvent28ChooseGrandPrize", {"grandPrizeId": id}))


func onChooseGiftResponse(r: Dictionary) -> void:
	match int(r.get("resultCode", 0)):
		Event28Data.CHOOSE_GRAND_PRIZE_RESULT.SUCCESS:
			getData().setGrandPrizeId(int(r.get("grandGiftGroupId", 0)))
			getData().setIsChosenGiftParis(true)
			var scene = getScene()
			if scene:
				scene.onChooseGift(int(r.get("grandGiftGroupId", 0)))
		_:
			PopupManager.showPopupSomethingWentWrong(int(r.get("resultCode", 0)))


## type: Event28Data.TURN_TYPE
func requestTurn(type: int, cost: float) -> void:
	_turnCost = cost
	_network.sendProtobuf(ProtoCmd.EVENT_28_TURN, Proto.encode("event28.RequestEvent28Turn", {"type": type}))


func requestReset(cost: float) -> void:
	_resetCost = cost
	_network.sendProtobuf(ProtoCmd.EVENT_28_RESET)


func onResetResponse(r: Dictionary) -> void:
	_updateSessionInfo(r.get("sessionInfo", {}))
	var info := LobbyModule.getInstance().getMyUserInfo()  # game.userData.spentGem (gem = ticket)
	info["ticket"] = maxf(0, float(info.get("ticket", 0)) - _resetCost)
	_resetCost = 0
	openScene()


func requestRankingInfo() -> void:
	_network.sendProtobuf(ProtoCmd.EVENT_28_RANKING_INFO)


func onRankingInfoResponse(r: Dictionary) -> void:
	var data := getData()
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
	data.setRankingUsers(users)
	var rankingPopup = getRankingPopup()
	if rankingPopup:
		if rankingPopup.has_method("markRankingDataReady"):
			rankingPopup.markRankingDataReady()
		rankingPopup.syncData()
	var scene = getScene()
	if scene:
		scene.onRankingInfoResponse()


func requestRankingClaim() -> void:
	_network.sendProtobuf(ProtoCmd.EVENT_28_RANKING_CLAIM)


func onRankingClaimResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	if int(r.get("returnCode", 0)) == 1:
		getData().setHasReward(false)
		getData().setIsRanking(false)
		var rankingPopup = getRankingPopup()
		if rankingPopup:
			rankingPopup.updateStateBtnClaimGift()
		var rewards := RewardItemData.createFromProtoObjectArr(r.get("rewards", []))
		RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards))  # ItemUtils.mergeItems


# ──────────────────────── Event28NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event28NetworkHandler]"
	var _manager: Event28Manager = null

	func setManager(m: Event28Manager) -> void:
		_manager = m

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("event28." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.EVENT_28_INFO:
				_manager.onInfoResponse(_decode("ResponseEvent28Info", data))
			ProtoCmd.EVENT_28_ENTER:
				_manager.onEnterResponse(_decode("ResponseEvent28Enter", data))
			ProtoCmd.EVENT_28_TURN:
				_manager.onTurnResponse(_decode("ResponseEvent28Turn", data))
			ProtoCmd.EVENT_28_RESET:
				_manager.onResetResponse(_decode("ResponseEvent28Reset", data))
			ProtoCmd.EVENT_28_RANKING_INFO:
				_manager.onRankingInfoResponse(_decode("ResponseEvent28RankingInfo", data))
			ProtoCmd.EVENT_28_RANKING_CLAIM:
				_manager.onRankingClaimResponse(_decode("ResponseEvent28RankingClaim", data))
			ProtoCmd.EVENT_28_CHOOSE_GRAND_PRIZE:
				_manager.onChooseGiftResponse(_decode("ResponseEvent28ChooseGrandPrize", data))
			_:
				return false
		return true

	func sendEnterRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_28_ENTER)

	func sendInfoRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_28_INFO)
