## Event22NetworkHandler — ported from src/game/event/event22/network/Event22NetworkHandler.js
## (+ Event22NetworkProtocol.js as inner classes; field order is the wire format)
class_name Event22NetworkHandler
extends RootNetworkHandler

static var _instance: Event22NetworkHandler = null


static func getInstance() -> Event22NetworkHandler:
	if _instance == null:
		_instance = Event22NetworkHandler.new()
	return _instance


func _init() -> void:
	_cmdFlag[PacketId.EVENT22_TURN] = false


func onDisconnect() -> void:
	resetCmd(PacketId.EVENT22_TURN)


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.EVENT22_INFO:
			onEvent22InfoResponse(InfoResponse.new(data))
			return true
		PacketId.EVENT22_ENTER:
			onEvent22EnterResponse(EnterResponse.new(data))
			return true
		PacketId.EVENT22_CHANGE_MODE:
			onEvent22ChangeModeResponse(data)
			return true
		PacketId.EVENT22_TURN:
			onEvent22TurnResponse(TurnResponse.new(data))
			return true
		PacketId.EVENT22_RANKING_INFO:
			onEvent22RankingInfoResponse(RankingInfoResponse.new(data))
			return true
		PacketId.EVENT22_RANKING_CLAIM:
			onEvent22RankingClaimResponse(RankingClaimResponse.new(data))
			return true
	return false


# ──────────────────────── Requests ────────────────────────

func sendEvent22EnterRequest() -> void:
	sendPacketId(PacketId.EVENT22_ENTER)


func sendEvent22ChangeModeRequest(modeId: int) -> void:
	var r := ChangeModeRequest.new()
	r.mode = modeId
	sendPacket(r)


func sendEvent22TurnRequest(modeId: int, turn: int) -> void:
	if not canSendCmd(PacketId.EVENT22_TURN):
		return
	var popup = Event22Module.getInstance().getPopup()
	if popup:
		popup.lockUIs()
	var r := TurnRequest.new()
	r.modeId = modeId
	r.turn = turn
	sendPacket(r)
	onSendCmd(PacketId.EVENT22_TURN)


func sendEvent22RankingInfoRequest() -> void:
	sendPacketId(PacketId.EVENT22_RANKING_INFO)


func sendInfoRequest() -> void:
	sendPacketId(PacketId.EVENT22_INFO)


func sendEvent22RankingClaimRequest() -> void:
	sendPacketId(PacketId.EVENT22_RANKING_CLAIM)


# ──────────────────────── Responses ────────────────────────

func onEvent22InfoResponse(response: InfoResponse) -> void:
	var data := Event22Data.getInstance()
	data.setEnabled(true)
	data.setEXP(response.endTime)
	data.setToken(response.tokens)
	data.setUnitPrice(response.unitPrice)
	data.setIsRanking(response.isRanking)
	data.setHasReward(response.hasReward)
	data.setCost(response.cost)
	data.loadRankIndexCache()


func onEvent22EnterResponse(response: EnterResponse) -> void:
	var data := Event22Data.getInstance()
	data.setToken(response.tokens)
	data.setMap(response.map)
	data.setModes(response.modes)
	data.setGrandPrize(response.grandPrize)
	data.setCurrentMode(response.currentMode)
	# ResourceDownloader.downloadGroup(EVENT_22): assets ship with the build
	Event22Module.getInstance().showPopup()
	sendEvent22RankingInfoRequest()


## JS parses this packet with Event22ChangeModeRequest (a request class), so response.modeId is undefined and the
## current mode becomes undefined: no mode matches any more (cost falls back to 1). Kept as is.
func onEvent22ChangeModeResponse(_data: PackedByteArray) -> void:
	Event22Data.getInstance().setCurrentMode(0)


func onEvent22TurnResponse(response: TurnResponse) -> void:
	resetCmd(PacketId.EVENT22_TURN)
	var data := Event22Data.getInstance()
	var module := Event22Module.getInstance()
	var popup = module.getPopup()
	var spentToken := data.getToken() - response.tokenAmount
	if response.result == 1:
		data.setToken(response.tokenAmount)
		var rewards := Event22Utils.getTurnRewards(response.modeId, response.rewards)
		var subTokenAmount := Event22Utils.getSubTokenAmount(rewards)
		if subTokenAmount > 100:  # 1000 là so ly bia (co the linh hoat)
			var milestoneGift := data.getMilestoneEarnGift(subTokenAmount)
			var gifts := EventRewardUtils.convertEventGiftDataToRewardItemData(rewards + milestoneGift)
			module.showEffectBoom(func():
				RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(gifts), func():
					if is_instance_valid(popup):
						popup.resetMap()
						popup.updateGrandPrizeProgress()))
			data.addMilestoneScore(subTokenAmount)
		elif popup:
			popup.onTurnResult(rewards, response.listToken, response.rewards, subTokenAmount)
		if popup:
			popup.spentToken(spentToken)
			popup.setToken(response.tokenAmount)
		sendEvent22RankingInfoRequest()
	else:
		PopupManager.showPopupSomethingWentWrong(response.result)


func onEvent22RankingInfoResponse(response: RankingInfoResponse) -> void:
	var data := Event22Data.getInstance()
	data.setUsersRanking(response.users)
	data.setRewardRanking(response.rewards)
	data.setMinUserRanking(response.minUser)
	var rankingPopup = Event22Module.getInstance().getRankingPopup()
	if rankingPopup:
		rankingPopup.syncData()
	var popup = Event22Module.getInstance().getPopup()
	if popup:
		popup.updateRankStatus()


func onEvent22RankingClaimResponse(response: RankingClaimResponse) -> void:
	var data := Event22Data.getInstance()
	var rankingPopup = Event22Module.getInstance().getRankingPopup()
	if response.result == 1:
		data.setHasReward(false)
		if rankingPopup:
			rankingPopup.updateStateBtnClaimGift()
		var rewards := EventRewardUtils.convertItemGiftDataToRewardItemData(response.reward)
		RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards))


# ──────────────────────── Packets (Event22NetworkProtocol.js) ────────────────────────

## fr.InPacket.readGiftsInfo: byte count, then int id + int amount -> ItemGiftData[]
static func _readGiftsInfo(p: InPacket) -> Array:
	var out := []
	for i in p.getByte():
		var item := ItemGiftData.new()
		item.setID(p.getInt())
		item.setAmount(p.getInt())
		out.append(item)
	return out


class TurnRequest extends OutPacket:
	var modeId := 0
	var turn := 0

	func getId() -> int:
		return PacketId.EVENT22_TURN

	func writeData() -> void:
		putByte(modeId)
		putByte(turn)  # all in = -1


class ChangeModeRequest extends OutPacket:
	var mode := 0

	func getId() -> int:
		return PacketId.EVENT22_CHANGE_MODE

	func writeData() -> void:
		putInt(mode)


class InfoResponse extends InPacket:
	var tokens: float = 0
	var endTime: float = 0
	var unitPrice: float = 0
	var isRanking := true
	var hasReward := true
	var cost: float = 1

	func readData() -> void:
		endTime = getDouble()
		var price := getDouble()
		unitPrice = price / getInt()  # giá 1 token
		tokens = getInt()
		isRanking = getBool()
		hasReward = getBool()
		cost = getInt()


class EnterResponse extends InPacket:
	var tokens: float = 0
	var currentMode := 0
	var map: EventExchangeData.MapData = null
	var modes: Array = []
	var grandPrize: EventGrandPrizeData = null

	func readData() -> void:
		tokens = getInt()
		currentMode = getInt()
		grandPrize = EventGrandPrizeData.new()
		grandPrize.setCurrentAccumulate(getInt())
		grandPrize.setMilestones(_getMilestones())
		map = EventExchangeData.MapData.new()
		map.nRow = getByte()
		map.nCol = getByte()
		modes = []
		for i in getByte():
			modes.append(_getModeData())

	func _getMilestones() -> Array:
		var milestones := []
		for i in getByte():
			var milestone := EventMilestoneData.new()
			milestone.setID(getInt())
			milestone.setAccumulate(getInt())
			milestone.setGifts(EventGiftData.readEventGiftsLong(self))
			milestones.append(milestone)
		return milestones

	func _getModeData() -> EventExchangeData.ModeData:
		var mode := EventExchangeData.ModeData.new()
		mode.setID(getInt())
		mode.setCost(getInt())
		var gifts := []
		for i in getByte():
			var g := EventExchangeData.ExchangeGiftData.new()
			g.setID(getInt())
			g.setTokens(EventGiftData.readEventGifts(self))
			g.setRewards(EventGiftData.readEventGifts(self))
			gifts.append(g)
		mode.setExchangeGifts(gifts)
		return mode


class ExchangeResult extends RefCounted:
	var exchangeGiftId := 0
	var xValue: float = 0


class TurnResponse extends InPacket:
	var result := 0
	var modeId := 0
	var tokenAmount: float = 0
	var listToken: Array = []  # int[][] per round
	var rewards: Array = []  # ExchangeResult[]

	func readData() -> void:
		result = getByte()
		modeId = getByte()
		tokenAmount = getInt()
		rewards = []
		for i in getByte():
			var r := ExchangeResult.new()
			r.exchangeGiftId = getByte()
			r.xValue = getInt()
			rewards.append(r)
		listToken = []
		for k in getByte():
			var tokens := []
			for i in getByte():
				tokens.append(getInt())
			listToken.append(tokens)


class RankingInfoResponse extends InPacket:
	var users: Array = []  # EventUserRankingData[]
	var rewards: Array = []  # ItemGiftData[] per rank
	var minUser := 0

	func readData() -> void:
		minUser = getByte()
		users = []
		for i in getByte():
			var user := EventUserRankingData.new()
			user.setUserID(getInt())
			user.setUserName(getString())
			user.setUserScore(getInt())
			user.setLastUpdated(getLong())
			users.append(user)
		rewards = []
		for i in getByte():
			rewards.append(Event22NetworkHandler._readGiftsInfo(self))


class RankingClaimResponse extends InPacket:
	var result := 0
	var reward: Array = []  # ItemGiftData[]

	func readData() -> void:
		result = getByte()
		reward = Event22NetworkHandler._readGiftsInfo(self)
