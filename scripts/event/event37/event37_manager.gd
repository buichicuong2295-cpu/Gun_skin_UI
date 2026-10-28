## Event37Manager — ported from src/game/event/event37/Event37Manager.js (+ network/Event37NetworkHandler.js as the
## inner Network): the "train trip" event of Event28 with a server journey (JourneyInfo: token, turn, prices, stages,
## grand prize options). Enter opens the Event37 screen (ScreenMgr EVENT_37). Every response but the ranking claim
## carries an event37.Event37ResultCode.
class_name Event37Manager
extends RootEventManager

const LOG_TAG := "[Event37Manager]"
const RESULT_CODE := ProtoEnum.event37.Event37ResultCode

static var _instance: Event37Manager = null

var _turnCost: float = 0
var _rankingPopup: Node = null


static func getInstance() -> Event37Manager:
	if _instance == null:
		_instance = Event37Manager.new()
	return _instance


func _init() -> void:
	_data = Event37Data.new()
	_network = Network.new()
	_network.setManager(self)


func clearLogin() -> void:
	getData().clearLogin()


func getData() -> Event37Data: return _data
func getNetwork() -> Network: return _network
func getRankingPopup() -> Node: return _rankingPopup if is_instance_valid(_rankingPopup) else null
func setRankingPopup(v: Node) -> void: _rankingPopup = v


## ResourceDownloader.downloadGroup(EVENT_37): assets ship with the build
func play() -> void:
	_network.sendEnterRequest()


## DEV ONLY: the scene with a fake journey (no server packet); cheat script Event37Manager.getInstance().cheatOpen()
func cheatOpen() -> void:
	var tokenId: int = ItemConstants.ITEM_ID.EVENT_37_TOKEN
	var stageCnt := Event37Data.BUILDING_IMAGES.size()
	var stages := []
	for i in stageCnt:
		var isGrand := i == stageCnt - 1
		stages.append({"stage": i + 1, "landmarkId": i + 1, "group": Event37Data.GRAND_GROUP if isGrand else i / 4 + 1,
			"isReceived": i < 2, "rewards": [] if isGrand else [{"itemId": tokenId, "amount": 10 * (i + 1)}]})
	var grandOptions := []
	for option in [1, 2, 3, 4]:
		grandOptions.append({"option": option, "rewards": [{"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 1000000 * option}]})
	stages[stageCnt - 1]["rewards"] = grandOptions[0]["rewards"]
	var prices := []
	for s in stages:
		prices.append(1)
	getData().setEnabled(true)
	getData().setEXP(Time.get_unix_time_from_system() + 7 * 24 * 3600)
	getData().setIsRanking(false)
	_updateJourney({"token": 20, "turn": 2, "prices": prices, "stages": stages, "grandOptions": grandOptions,
		"grandOption": 1, "lastStage": 2})
	openScene()


func getTutorialKey() -> String:
	return "event37_tutorial_{1}".replace("{1}", str(EventRankingData._myUserId()))


func hasTutorial() -> bool:
	return not UserData.getBoolFromKey(getTutorialKey(), false)


func markTutorial() -> void:
	UserData.setBoolFromKey(getTutorialKey(), true)


func _isSuccess(resultCode: int) -> bool:
	return resultCode == RESULT_CODE.EVENT37_RESULT_SUCCESS


func onInfoResponse(r: Dictionary) -> void:
	var data := getData()
	data.setEnabled(true)
	data.setEXP(float(r.get("timeEnd", 0)))
	data.setUnitPrice(float(r.get("currency", 0)))
	data.setUnitToken(float(r.get("unit", 0)))
	data.setToken(float(r.get("token", 0)))
	data.setTokenPerTurn(float(r.get("tokenPerRound", 0)))
	data.setIsRanking(bool(r.get("isRanking", false)))
	data.setHasReward(bool(r.get("hasRankingReward", false)))
	requestRankingInfo()


func onEnterResponse(r: Dictionary) -> void:
	if not _isSuccess(int(r.get("resultCode", 0))):
		PopupManager.showPopupSomethingWentWrong(int(r.get("resultCode", 0)))
		return
	requestRankingInfo()
	_updateJourney(r.get("journey", {}))
	openScene()


## event37.JourneyInfo -> the data (the next turn's price, quick play and the end are worked out from token + turn +
## prices)
func _updateJourney(journey: Dictionary) -> void:
	if journey.is_empty():
		return
	var data := getData()
	data.setToken(float(journey.get("token", 0)))
	data.setPrices(journey.get("prices", []))
	data.setTurn(int(journey.get("turn", 0)))
	var grandOptions := []
	for o in journey.get("grandOptions", []):
		grandOptions.append(Event37Data.GiftData.createFromGrandOption(o))
	grandOptions.sort_custom(func(a, b): return a.getId() < b.getId())
	data.setGrandPrizeOptions(grandOptions)
	var gifts := []
	for o in journey.get("stages", []):
		gifts.append(Event37Data.GiftData.createFromStage(o))
	gifts.sort_custom(func(a, b): return a.getId() < b.getId())
	data.setGifts(gifts)
	# the server already gives the G5 stage the rewards of the chosen option
	data.setGrandOption(int(journey.get("grandOption", 1)), false)
	data.setLastStage(int(journey.get("lastStage", -1)))


func openScene() -> void:
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.EVENT_37)


## type: Event37Data.TURN_TYPE
func requestTurn(type: int, cost: float) -> void:
	_turnCost = cost
	_network.sendProtobuf(ProtoCmd.EVENT_37_TURN, Proto.encode("event37.RequestTurn", {"type": type}))


func onTurnResponse(r: Dictionary) -> void:
	var cost := _turnCost
	_turnCost = 0
	var scene = getScene()
	if not _isSuccess(int(r.get("resultCode", 0))):
		_updateJourney(r.get("journey", {}))
		PopupManager.showPopupSomethingWentWrong(int(r.get("resultCode", 0)))
		if scene:
			scene.onTurnFailed()
		return
	var results: Array = r.get("results", [])
	# the tokens really spent = the prices of the turns played; the refunded tokens (EVENT_37_TOKEN) are rewards
	var spentToken := 0.0
	for result in results:
		spentToken += getData().getPrice(int(result.get("turn", 0)))
	if spentToken <= 0:
		spentToken = cost
	var rewards := []
	var stages := []
	for result in results:
		rewards.append_array(RewardItemData.createFromProtoObjectArr(result.get("rewards", [])))
		stages.append(int(result.get("stage", 0)))
	_updateJourney(r.get("journey", {}))
	if scene:
		scene.onTurnResponse(stages, rewards, spentToken)


## option 1..4
func requestChooseGift(option: int) -> void:
	_network.sendProtobuf(ProtoCmd.EVENT_37_CHOOSE_GRAND, Proto.encode("event37.RequestChooseGrand", {"option": option}))


func onChooseGiftResponse(r: Dictionary) -> void:
	var scene = getScene()
	if not _isSuccess(int(r.get("resultCode", 0))):
		PopupManager.showPopupSomethingWentWrong(int(r.get("resultCode", 0)))
		if scene:
			scene.onChooseGiftFailed()
		return
	getData().setGrandOption(int(r.get("option", 1)), true)
	if scene:
		scene.onChooseGift(int(r.get("option", 1)))


## the journey reset at the end, free
func requestReset() -> void:
	_network.sendProtobuf(ProtoCmd.EVENT_37_RESET)


func onResetResponse(r: Dictionary) -> void:
	if not _isSuccess(int(r.get("resultCode", 0))):
		PopupManager.showPopupSomethingWentWrong(int(r.get("resultCode", 0)))
		return
	_updateJourney(r.get("journey", {}))
	openScene()


func requestRankingInfo() -> void:
	_network.sendProtobuf(ProtoCmd.EVENT_37_RANKING_INFO)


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
		rankingPopup.syncData()
	var scene = getScene()
	if scene:
		scene.onRankingInfoResponse()


func requestRankingClaim() -> void:
	_network.sendProtobuf(ProtoCmd.EVENT_37_RANKING_CLAIM)


func onRankingClaimResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	if int(r.get("result", 0)) == 1:
		getData().setHasReward(false)
		getData().setIsRanking(false)
		var rankingPopup = getRankingPopup()
		if rankingPopup:
			rankingPopup.updateStateBtnClaimGift()
		var rewards := RewardItemData.createFromProtoObjectArr(r.get("rewards", []))
		RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards))  # ItemUtils.mergeItems


# ──────────────────────── Event37NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event37NetworkHandler]"
	var _manager: Event37Manager = null

	func setManager(m: Event37Manager) -> void:
		_manager = m

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("event37." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.EVENT_37_INFO:
				_manager.onInfoResponse(_decode("ResponseInfo", data))
			ProtoCmd.EVENT_37_ENTER:
				_manager.onEnterResponse(_decode("ResponseEnter", data))
			ProtoCmd.EVENT_37_TURN:
				_manager.onTurnResponse(_decode("ResponseTurn", data))
			ProtoCmd.EVENT_37_RESET:
				_manager.onResetResponse(_decode("ResponseReset", data))
			ProtoCmd.EVENT_37_RANKING_INFO:
				_manager.onRankingInfoResponse(_decode("ResponseRankingInfo", data))
			ProtoCmd.EVENT_37_RANKING_CLAIM:
				_manager.onRankingClaimResponse(_decode("ResponseRankingClaim", data))
			ProtoCmd.EVENT_37_CHOOSE_GRAND:
				_manager.onChooseGiftResponse(_decode("ResponseChooseGrand", data))
			_:
				return false
		return true

	func sendEnterRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_37_ENTER)

	func sendInfoRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_37_INFO)
