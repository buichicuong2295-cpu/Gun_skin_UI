## SlotThreeNetworkHandler — ported from src/game/mini-game/menu/slot-three/network/SlotThreeNetworkHandler.js
## (+ SlotThreeNetworkProtocol.js as inner classes; field order is the wire format)
## TODO(GĐ5): LoaderJS group MINIGAME_SLOT3 (no lazy JS in Godot); RankingNewModule.checkAndReqInfo on leave
class_name SlotThreeNetworkHandler
extends RootNetworkHandler

const RT := SlotThreeData.RESULT_TYPE

static var _instance: SlotThreeNetworkHandler = null


static func getInstance() -> SlotThreeNetworkHandler:
	if _instance == null:
		_instance = SlotThreeNetworkHandler.new()
	return _instance


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.SLOT_THREE_ENTER:
			onSlotThreeEnterResponse(SlotThreeEnterResponse.new(data))
			return true
		PacketId.SLOT_THREE_TURN:
			onSlotThreeSpinResponse(SlotThreeSpinResponse.new(data))
			return true
		PacketId.SLOT_THREE_JACKPOT:
			onSlotThreeJackpotInfoResponse(SlotThreeJackpotInfoResponse.new(data))
			return true
		PacketId.SLOT_THREE_LEAVE:
			onSlotThreeLeaveResponse(SlotThreeLeaveResponse.new(data))
			return true
		PacketId.SLOT_THREE_BROADCAST:
			onSlotThreeBroadCastResponse(SlotThreeBroadCastResponse.new(data))
			return true
		PacketId.MINIGAME_USE_ITEM:
			onMinigameUseItem(MiniGameManager.MinigameUseItemResponse.new(data))
			return false  # every mini-game reads it
	return false


# ──────────────────────── Requests ────────────────────────

func sendSlotThreeEnterRequest() -> void:
	if not canSendCmd(PacketId.SLOT_THREE_ENTER):
		return
	onSendCmd(PacketId.SLOT_THREE_ENTER)
	sendPacketId(PacketId.SLOT_THREE_ENTER)
	SystemManager.showProcessing()  # SystemModule.showDisableScreen


func sendSlotThreeJackpotInfo() -> void:
	sendPacketId(PacketId.SLOT_THREE_JACKPOT)


func sendSlotThreeSpinRequest(goldBet: float) -> void:
	if goldBet <= 0:
		PopupRuleManager.popupBankrupt()
		return
	var request := SlotThreeSpinRequest.new()
	request.goldBet = goldBet
	sendPacket(request)


func sendSlotThreeLeaveRequest() -> void:
	sendPacketId(PacketId.SLOT_THREE_LEAVE)


# ──────────────────────── Responses ────────────────────────

func onSlotThreeEnterResponse(response: SlotThreeEnterResponse) -> void:
	resetCmd(PacketId.SLOT_THREE_ENTER)
	SlotThreeManager.getInstance().resetFreeModeRoomInfoBeingCall()
	var data := SlotThreeData.getInstance()
	data.setMaxBet(response.maxBet)
	data.setMilestone(response.milestoneBet)
	data.setListReward(response.listReward)
	data.setListIconId(response.listIconId)
	data.setJackpotPrize(response.jackpotPrize)
	data.setLevel(response.level)
	data.setPercentExp(response.expPercent)
	data.updateAllIn()
	var menu = MiniGameManager.getInstance().getMenu()
	if menu:
		menu.quickHide()
	SystemManager.hideProcessing()
	SlotThreeManager.getInstance().showFeature()


func onSlotThreeSpinResponse(response: SlotThreeSpinResponse) -> void:
	var listIconId: Array
	var resultType: int
	var iconIds := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
	if response.prize <= 0:  # lose
		var r := SlotThreeManager.getInstance().randomFailedIcon()
		listIconId = r["listIcon"]
		resultType = r.get("resultType", 0)  # JS reads 'resultType' but randomFailedIcon returns 'type' -> undefined
	elif response.numIcon == RT.X3:
		listIconId = [response.iconID, response.iconID, response.iconID]
		resultType = RT.X3
	elif response.numIcon == RT.X2:
		var iconRand: int = iconIds[randi_range(0, iconIds.size() - 1)]
		while iconRand == response.iconID:
			iconRand = iconIds[randi_range(0, iconIds.size() - 1)]
		listIconId = [response.iconID, iconRand, response.iconID]
		resultType = RT.X2
	else:
		var r := SlotThreeManager.getInstance().randomFailedIcon()
		listIconId = r["listIcon"]
		resultType = r.get("resultType", 0)  # JS reads 'resultType' but randomFailedIcon returns 'type' -> undefined
	SlotThreeData.getInstance().setJackpotPrize(response.jackpotPrize)
	var scene = SlotThreeManager.getInstance().getScene()
	if scene:
		var realGoldJackpot := SlotThreeData.getInstance().calJackpotGoldWithBetValue()
		scene.onSpin(response.iconID, listIconId, response.prize, response.isJackpot, realGoldJackpot, response.level,
			response.expPercent, response.expGain, resultType)
		scene.spentGold(response.goldBet)


func onSlotThreeJackpotInfoResponse(response: SlotThreeJackpotInfoResponse) -> void:
	SlotThreeData.getInstance().setJackpotPrize(response.jackpotGold)
	var scene = SlotThreeManager.getInstance().getScene()
	if scene:
		scene.onUpdateJackpotPrize(SlotThreeData.getInstance().calJackpotGoldWithBetValue())


func onSlotThreeLeaveResponse(_response: SlotThreeLeaveResponse) -> void:
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	var scene = SlotThreeManager.getInstance().getScene()
	if scene:
		scene.queue_free()


func onSlotThreeBroadCastResponse(response: SlotThreeBroadCastResponse) -> void:
	var broadcast := BroadcastData.new()
	broadcast.initTypeSlot3(response.playerName, response.reward)
	var scene = SlotThreeManager.getInstance().getScene()
	if not scene:
		return
	var t: Tween = scene.create_tween()
	t.tween_interval(4)
	t.tween_callback(func():
		BroadcastManager.getInstance().addBroadcast(broadcast)
		BroadcastManager.getInstance().setInterval(13))


func onMinigameUseItem(cmd: MiniGameManager.MinigameUseItemResponse) -> void:
	if cmd.itemId == ItemConstants.ITEM_ID.X2EXP:
		SlotThreeManager.getInstance().useX2ExpItem(cmd.result, cmd.userId, cmd.expireTime)


# ──────────────────────── Packets ────────────────────────

class SlotThreeSpinRequest extends OutPacket:
	var goldBet := 0.0

	func getId() -> int:
		return PacketId.SLOT_THREE_TURN

	func writeData() -> void:
		putDouble(goldBet)


class SlotThreeEnterResponse extends InPacket:
	var jackpotPrize := -1.0
	var maxBet := 1.0
	var milestoneBet: SlotThreeData.SlotThreeMilestone = null
	var listReward: Array = []
	var listIconId: Array = []
	var level := 1
	var expPercent := 0

	func readData() -> void:
		jackpotPrize = getDouble()
		maxBet = getDouble()
		milestoneBet = SlotThreeData.SlotThreeMilestone.new()
		milestoneBet.setMinGold(getDouble())
		milestoneBet.setMaxGold(getDouble())
		var nGoldBet := getShort()
		var listGoldBet := []
		for i in nGoldBet:
			listGoldBet.append(getDouble())
		milestoneBet.setListGoldBet(listGoldBet)
		var nReward := getShort()
		for j in nReward:
			var reward := SlotThreeData.SlotThreeReward.new()
			reward.setIconID(getInt())
			reward.setPrize(getDouble())
			reward.setIsJackpot(getBool())
			listReward.append(reward)
			if reward.getIconID() <= 12:
				listIconId.append(reward.getIconID())
		level = getInt()
		expPercent = getInt()


class SlotThreeSpinResponse extends InPacket:
	var iconID := -1
	var isJackpot := false
	var prize := 0.0
	var goldBet := 0.0
	var jackpotPrize := 0.0
	var expGain := 1.0
	var level := 0
	var expPercent := 1
	var numIcon := 0

	func readData() -> void:
		iconID = getInt()
		isJackpot = getBool()
		prize = getDouble()
		goldBet = getDouble()
		jackpotPrize = getDouble()
		expGain = getDouble()
		level = getInt()
		expPercent = getInt()
		numIcon = getByte()


class SlotThreeJackpotInfoResponse extends InPacket:
	var jackpotGold := 0.0

	func readData() -> void:
		jackpotGold = getDouble()


class SlotThreeLeaveResponse extends InPacket:
	var currGold := 0.0
	var exp := 0.0

	func readData() -> void:
		currGold = getDouble()
		exp = getDouble()


class SlotThreeBroadCastResponse extends InPacket:
	var timestamp := 0
	var playerName := ""
	var reward := 0.0

	func readData() -> void:
		timestamp = getInt()
		playerName = getString()
		reward = getDouble()
