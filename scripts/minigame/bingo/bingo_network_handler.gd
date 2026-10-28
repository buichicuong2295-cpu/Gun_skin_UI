## BingoNetworkHandler — ported from src/game/mini-game/menu/bingo/network/BingoNetworkHandler.js
## (+ BingoNetworkProtocol.js as inner packet classes). Packets BINGO_* (MINIGAME5).
## TODO(GĐ2): fr.tracker.logDebugObj in _checkAndLogNoWinner (push_warning here)
class_name BingoNetworkHandler
extends RootNetworkHandler

const READY_JOIN_ROOM := 0  # BingoReadyRequest.TYPE
const READY_RESET := 1
const BET_SUCCESS := 1  # BingoBetResponse.RESULT_CODE
const BET_FAILED := -1
const BET_WRONG := -2
const BET_OUT_OF_TICKETS := -3
const BET_HARASS := -4
const STATUS := {WAITING = 0, READY = 1, STARTED = 2, RESULT = 3, FINISHED = 4}  # BingoStatusResponse.STATUS

static var _instance: BingoNetworkHandler = null


static func getInstance() -> BingoNetworkHandler:
	if _instance == null:
		_instance = BingoNetworkHandler.new()
	return _instance


func _scene() -> BingoScene:
	return BingoScene.instance if is_instance_valid(BingoScene.instance) else null


## BingoScene.queueCallback.push(fn) while the scene is not there yet
func _queue(fn: Callable) -> void:
	BingoScene.queueCallback.append(fn)


func onGameMessage(id: int, msg: PackedByteArray) -> bool:
	match id:
		PacketId.BINGO_ENTER:
			onBingoEnterResponse(BingoEnterResponse.new(msg))
			return true
		PacketId.BINGO_LIST_BET:
			BingoManager.getInstance()._updateListBet(BingoListBetResponse.new(msg).listBet)
			return true
		PacketId.BINGO_JOIN:
			onBingoJoinResponse(BingoJoinResponse.new(msg))
			return true
		PacketId.BINGO_LEAVE:
			onBingoLeaveResponse(BingoLeaveResponse.new(msg))
			return true
		PacketId.BINGO_BET:
			onBingoBetResponse(BingoBetResponse.new(msg))
			return true
		PacketId.BINGO_TOKEN:
			onBingoTokenResponse(BingoTokenResponse.new(msg))
			return true
		PacketId.BINGO_CHAT:
			var c := BingoChatResponse.new(msg)
			BingoManager.getInstance().playerChat(c.userId, c.content, c.isEmo)
			return true
		PacketId.BINGO_SHOW_TITLE:
			var t := BingoShowTitleResponse.new(msg)
			BingoManager.getInstance().playerShowTitle(t.userId, t.titleId, t.level)
			return true
		PacketId.BINGO_GIFT:
			onBingoGiftResponse(BingoGiftResponse.new(msg))
			return true
		PacketId.BINGO_RESULT:
			onBingoResultResponse(BingoResultResponse.new(msg))
			return true
		PacketId.BINGO_STATUS:
			onBingoStatusResponse(BingoStatusResponse.new(msg))
			return true
		PacketId.MINIGAME_USE_ITEM:
			var u := MiniGameManager.MinigameUseItemResponse.new(msg)
			if u.itemId == ItemConstants.ITEM_ID.X2EXP:
				BingoManager.getInstance().useX2ExpItem(u.result, u.userId, u.expireTime)
			return false
	return false


# ──────────────────────── Responses ────────────────────────

func onBingoEnterResponse(response: BingoEnterResponse) -> void:
	var manager := BingoManager.getInstance()
	var data := BingoData.getInstance()
	manager.resetFreeModeRoomInfoBeingCall()
	# ENTER starts a new session: drop callbacks left from the previous one (packets after leaving the scene)
	BingoScene.queueCallback = []
	BingoScene.enteredCallback = func():
		manager._updateUserInfo()
		manager._updateIndexBetButton(1)
		manager._updateListPlayers(response.userList)
		data.updateMaxGiftCnt(int(LobbyModule.getInstance()._data.get("MINIGAME5_DAILY_GIFT_SEND", 0)))
		sendBingoReadyRequest(READY_JOIN_ROOM)
		if _scene() and response.isBetOnTable:
			_scene().addFakeGoldOnTable()
	BingoUtils.resetColors()
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.BINGO, func():
		if _scene():
			_scene().onEnter())


func onBingoJoinResponse(response: BingoJoinResponse) -> void:
	if not _scene():
		_queue(onBingoJoinResponse.bind(response))
		return
	var p := BingoData.Player.new()
	p.userId = response.userId
	p.userName = response.userName
	p.userAvatar = response.userAvatar
	p.nGold = response.gold
	p.country = response.country
	p.level = response.level
	BingoManager.getInstance()._onPlayerJoinRoom(p)


func onBingoLeaveResponse(response: BingoLeaveResponse) -> void:
	if not _scene():
		_queue(onBingoLeaveResponse.bind(response))
		return
	if response.userId == UserData.currentUserId:
		ExpMinigameDataModule.getInstance().setSessionExp(MiniGameConstants.MINIGAME_ID.BINGO, response.exp)
		if response.reason != "" and _scene():
			_scene().showPopupKick(response.reason)
	else:
		BingoManager.getInstance().onPlayerLeaveRoom(response.userId)


func onBingoBetResponse(response: BingoBetResponse) -> void:
	var manager := BingoManager.getInstance()
	var data := BingoData.getInstance()
	var layer := _scene()
	if not layer:
		# scene loading: queue it, replayed on entering (the JS dropped these bets before 3128e48230)
		_queue(onBingoBetResponse.bind(response))
		return
	var isMe := data.isMe(response.userId)
	match response.result:
		BET_SUCCESS:
			# (the JS passes a missing response.numPlayerBet: undefined -> counted from the seats)
			manager._onBetSuccess(response.amount, response.gold, response.userId, -1, isMe)
			layer.updateLabelWaiting()
		BET_FAILED:
			manager.checkUserAutoBet(200)
		BET_OUT_OF_TICKETS:
			if data and data.user.getTotalBetAmount() <= 0:
				DailyModule.getInstance().showGuiNotEnoughGoldInGame()


func onBingoGiftResponse(response: BingoGiftResponse) -> void:
	var manager := BingoManager.getInstance()
	var data := BingoData.getInstance()
	var giftName := str(BingoConstant.MODE)  # the JS passes BingoConstant.MODE (1) as the gift name
	var numGift = response.amount
	match response.resultCode:
		1:
			var layer := _scene()
			if data.isMe(response.fromUserId):
				manager._updateGold(response.fromGold)
				data.updateGiftCnt(data.getGiftCnt() + 1)
				if layer:
					ItemsManager.getInstance().addItemInventoryAmount(ItemConstants.ITEM_ID.RING, -1)
					layer.updateRing()
					layer.doActionUserSendRing(response.toUserId)
			elif data.isMe(response.toUserId):
				manager._updateGold(response.toGold)
				var player := data.getPlayer(response.fromUserId)
				if player:
					NotificationLayer.getInstance().notifyFriendSendMeGift(player.getDisplayName(), player.getAvatar(),
						giftName, numGift)
					if layer:
						layer.doActionUserTakeRing(response.fromUserId)
			else:
				var fromPlayer := data.getPlayer(response.fromUserId)
				var toPlayer := data.getPlayer(response.toUserId)
				if fromPlayer and toPlayer:
					NotificationLayer.getInstance().notifyFriendSendFriendGift(fromPlayer.getAvatar(), fromPlayer.getDisplayName(),
						toPlayer.getDisplayName(), giftName, numGift)
					if layer:
						layer.doActionPlayerSendRing(response.fromUserId, response.toUserId)
			LobbyModule.getInstance().sendUpdateInventory()
		-1:
			if data.isMe(response.fromUserId):
				_messageBox("txt_failed_please_check_again")
		-2:
			_messageBox("txt_bc_full_gift_today")
		-3:
			_messageBox("txt_bc_out_of_ring")
		-4:
			_messageBox("txt_player_not_found")
		-5:
			_messageBox("txt_player_cant_receive_anymore")


## PoolFunction.SYSTEM_SHOW_MESSAGE_BOX
func _messageBox(key: String) -> void:
	PopupManager.inform(Localization.text(key), Emoticon.random(Emoticon.GROUP_NEGATIVE))


func onBingoTokenResponse(response: BingoTokenResponse) -> void:
	var data := BingoData.getInstance()
	var layer := _scene()
	if not layer:
		_queue(onBingoTokenResponse.bind(response))
		return
	if data.isMe(response.userId):
		data.user.setTicket(response.token)
		if layer.guiUser:
			layer.guiUser._initListIndex(response.token.value.size())
			layer.guiUser.fastShowAllNumber(data.user.getTicket().getValue())
	else:
		var player := data.getPlayer(response.userId)
		if player:
			player.setTicket(response.token)
			player.isBet = true
		var guiPlayer := layer.getGUIPlayer(response.userId)
		if guiPlayer and player:
			guiPlayer._initListIndex(response.token.value.size())
			guiPlayer.fastShowAllNumber(player.getTicket().getValue())


func onBingoStatusResponse(response: BingoStatusResponse) -> void:
	var manager := BingoManager.getInstance()
	var previousStatus = manager.getStatus()
	var status := response.status
	var layer := _scene()
	manager.setStatus(status)
	match status:
		STATUS.WAITING:
			manager.updateFlagCanBet(false)
		STATUS.READY:
			manager.checkBeingCallToFreemodeRoom(true)
			manager.kickPlayerWhenRestartGame()
			manager.kickFakePlayerWhenRestartGame()
			manager.playerJoinWhenRestartGame()
			if layer:
				if previousStatus == STATUS.STARTED:
					layer.guiTimer.doActionDisappear()
				else:
					layer.doActionStart()
		STATUS.STARTED:
			_onStarted(response, manager, layer)
		STATUS.RESULT:
			manager.updateFlagCanBet(false)
		STATUS.FINISHED:
			manager.resetGame()
			manager.updateFlagCanBet(false)
	if is_instance_valid(layer):
		layer.updateLabelWaiting()


func _onStarted(response: BingoStatusResponse, manager: BingoManager, layer: BingoScene) -> void:
	if response.time > 0:
		manager.setBetTime(response.time)
		manager.setStartTime(response.beginTime + 0.5)
		# came back while the bet countdown was running
		if manager.getFlagInterruptInWaitingStatus():
			manager.setFlagInterruptInWaitingStatus(false)
			var timeSpent := BingoUtils.getServerNowSec() - response.beginTime - 0.5
			if timeSpent > 0 and timeSpent <= response.betTime:
				manager.updateFlagCanBet(true)
				manager.updateRemainingBetTime(response.betTime - timeSpent)
				return
			elif timeSpent > response.betTime:
				manager.setTimeCacheAfterResumed(timeSpent - response.betTime - 0.5)
				return
	if response.time == response.betTime:
		manager.updateFlagCanBet(true)
		manager.updateRemainingBetTime(response.time)
	elif response.time >= 2 and response.time < response.betTime:
		if layer:
			layer.doActionStart()
		manager.updateFlagCanBet(true)
		manager.updateRemainingBetTime(response.time)
	else:
		manager.updateFlagCanBet(false)


func onBingoResultResponse(response: BingoResultResponse) -> void:
	var manager := BingoManager.getInstance()
	var data := manager._data
	var layer := _scene()
	if not data:
		return
	for r in response.playersResult:
		if data.isMe(r.userId) and r.ticket.value.size() > 0:
			data.user.setTicket(r.ticket)
		else:
			var player := data.getPlayer(r.userId)
			if player and r.ticket.value.size() > 0:
				player.setLevel(r.level)
				player.setTicket(r.ticket)
				player.isBet = true
	data.updateBetResults(response.playersResult)
	if data.isMe(response.myWinId):
		data.user.nGold = response.myGold
	if not layer:
		return
	# I joined while the numbers were being called
	if response.time > 0:
		manager.setCmdResult(response)
		layer.updateListPlayers(data.listPlayers)
		_checkAndLogNoWinner(response)
		layer.doActionUserJoinWhenResulting(response)
		return
	# came back to the app during the result
	var timeResumed := manager.getTimeCachedAfterResumed()
	if timeResumed >= 0:
		manager.setCmdResult(response)
		manager.onResumedResult(timeResumed, response)
		if timeResumed < manager.getTimeOneGame(response.nResult):
			_checkAndLogNoWinner(response)
		return
	manager.setCmdResult(response)
	layer.showMissingPlayerTickets(response.playersResult)
	_checkAndLogNoWinner(response)
	layer.doActionResult()
	layer.eventCallback(BingoScene.RESULT_EVENT_ID.SHOW_USER_NUMBER, 0)
	# level up
	var me := LobbyModule.getInstance().getMyUserInfo()
	var myLevel := response.myLevel
	if myLevel != int(me.get("level", 0)) and myLevel != 0:
		LevelInfoNetworkHandler.getInstance().reqLevelInfo(myLevel, myLevel)
		me["exp"] = response.myExp
		me["level"] = myLevel


## a winner (not me) that has no visible seat: the "winner not displayed" tracking log
func _checkAndLogNoWinner(response: BingoResultResponse) -> void:
	var layer := _scene()
	if not layer:
		return
	var winIds: Array = response.playersWin.map(func(p): return p.userId)
	if winIds.is_empty():
		return
	var notShown := winIds.filter(func(id):
		var gui := layer.getGUIPlayer(id)
		return gui == null or gui.isNone())
	if notShown.is_empty():
		return
	var players := BingoData.getInstance().getListPlayer().filter(func(p): return p.userId > 0) \
		.map(func(p): return {playerId = p.userId, isBet = p.haveBet(), ticket = p.getTicket().getValue()})
	push_warning("HOTPOT_TRACKING: Winner Not Found. Data: %s" % {serverWinIds = winIds, notShownIds = notShown,
		resultTicket = response.result, responseTime = response.time,
		timeResumed = BingoManager.getInstance().getTimeCachedAfterResumed(), userId = UserData.currentUserId,
		playersData = players})


# ──────────────────────── Requests ────────────────────────

func sendBingoEnterRequest() -> void:
	BingoData.getInstance().reset()
	sendPacketId(PacketId.BINGO_ENTER)


func sendBingoLeaveRequest() -> void:
	sendPacketId(PacketId.BINGO_LEAVE)


func sendBingoReadyRequest(type: int) -> void:
	var r := BingoReadyRequest.new()
	r.type = type
	sendPacket(r)


func sendBingoBetRequest(amount: float) -> void:
	if amount <= 0:
		PopupRuleManager.popupBankrupt()
		return
	var r := BingoBetRequest.new()
	r.amount = amount
	sendPacket(r)


func sendBingoChatRequest(content: String, isEmo: bool) -> void:
	var r := BCModule.MG2ChatRequest.new()
	r.content = content
	r.isEmo = isEmo
	r.cmd = PacketId.BINGO_CHAT
	sendPacket(r)
	BingoManager.getInstance().userChat(content, isEmo)


func sendBingoGiftRequest(toUserId: int, amount: int) -> void:
	var r := BCModule.MG2GiftRequest.new()
	r.toUserId = toUserId
	r.amount = amount
	r.cmd = PacketId.BINGO_GIFT
	sendPacket(r)


func sendBingoShowTitleRequest(titleId: int, level: int, isCountAction: bool) -> void:
	var r := BCModule.MG2ShowTitleRequest.new()
	r.titleId = titleId
	r.level = level
	r.isCountAction = isCountAction
	r.cmd = PacketId.BINGO_SHOW_TITLE
	sendPacket(r)
	if _scene():
		_scene().userShowTitle(titleId, level)


# ──────────────────────── Packets ────────────────────────

class BingoBetRequest extends OutPacket:
	var amount := 0.0

	func getId() -> int:
		return PacketId.BINGO_BET

	func writeData() -> void:
		putDouble(amount)


class BingoReadyRequest extends OutPacket:
	var type := 0

	func getId() -> int:
		return PacketId.BINGO_READY

	func writeData() -> void:
		putByte(type)


class BingoEnterResponse extends InPacket:
	var gold := 0.0
	var userList: Array = []
	var isBetOnTable := false

	func readData() -> void:
		gold = getDouble()
		var n := getByte()
		for i in n:
			var u := BingoData.Player.new()
			u.userId = getInt()
			u.userName = getString()
			u.userAvatar = getString()
			u.country = getShort()
			u.exp = getDouble()
			u.level = getInt()
			for j in getByte():
				u.equips.append(getInt())
			u.isBet = getBool()
			u.isFake = getBool()
			if u.isBet:
				isBetOnTable = true
			userList.append(u)


class BingoJoinResponse extends InPacket:
	var userId := 0
	var userName := ""
	var userAvatar := ""
	var gold := 0.0
	var country := 0
	var exp := 0.0
	var level := 0
	var listItem: Array = []

	func readData() -> void:
		userId = getInt()
		userName = getString()
		userAvatar = getString()
		gold = getDouble()
		country = getShort()
		exp = getDouble()
		level = getInt()
		for j in getByte():
			listItem.append(getInt())


class BingoListBetResponse extends InPacket:
	var listBet: Array = []

	func readData() -> void:
		listBet = Array(readDoubleArray(getByte()))


class BingoTokenResponse extends InPacket:
	var userId := 0
	var token: BingoData.Ticket = null

	func readData() -> void:
		userId = getInt()
		var value: Array = []
		for i in getByte():
			value.append(getByte())
		token = BingoData.Ticket.new()
		token.setValue(value)


class BingoBetResponse extends InPacket:
	var result := 0
	var userId := 0
	var amount := 0.0
	var gold := 0.0
	var cntPlayerBet := 0

	func readData() -> void:
		result = getByte()
		userId = getInt()
		amount = getDouble()
		gold = getDouble()
		cntPlayerBet = getByte()


class BingoLeaveResponse extends InPacket:
	var userId := 0
	var reason := ""
	var gold := 0.0
	var exp := 0.0

	func readData() -> void:
		userId = getInt()
		reason = getString()
		gold = getDouble()
		exp = getDouble()


class BingoChatResponse extends InPacket:
	var userName := ""
	var userId := 0
	var content := ""
	var isEmo := false

	func readData() -> void:
		userName = getString()
		userId = getInt()
		content = getString()
		isEmo = getBool()


class BingoShowTitleResponse extends InPacket:
	var userName := ""
	var userId := 0
	var titleId := 0
	var level := 0

	func readData() -> void:
		userName = getString()
		userId = getInt()
		titleId = getByte()
		level = getByte()


class BingoGiftResponse extends InPacket:
	var resultCode := -1
	var fromUserId := 0
	var fromGold := 0.0
	var toUserId := 0
	var toGold := 0.0
	var amount := 0.0

	func readData() -> void:
		resultCode = getByte()
		fromUserId = getInt()
		fromGold = getDouble()
		toUserId = getInt()
		toGold = getDouble()
		amount = getDouble()


class BingoStatusResponse extends InPacket:
	var status := -1
	var time := 0
	var betTime := 0
	var beginTime := 0

	func readData() -> void:
		status = getByte()
		time = getInt()
		betTime = getInt()
		beginTime = getInt()


## numbers called, every bettor's ticket / win / gold, the replay offset (time, s) for late joiners
class BingoResultResponse extends InPacket:
	var nResult := 0
	var result: Array = []
	var nUser := 0
	var playersResult: Array = []
	var playersWin: Array = []
	var myWinId := -1
	var myGold := 0.0
	var myGoldWin := 0.0
	var myExp := 0.0
	var myLevel := 0
	var time := 0.0

	func readData() -> void:
		nResult = getByte()
		for i in nResult:
			result.append(getByte())
		nUser = getByte()
		for i in nUser:
			var r := BingoData.UserResult.new()
			r.userId = getInt()
			r.isWin = getByte() != 0
			r.ticket = readTicket()
			r.exp = getDouble()
			r.level = getInt()
			r.nGoldWin = getDouble()
			r.nGold = getDouble()
			checkWin(r)
			playersResult.append(r)
		time = getInt() / 1000.0

	func readTicket() -> BingoData.Ticket:
		var value: Array = []
		for i in getByte():
			value.append(getByte())
		var t := BingoData.Ticket.new()
		t.setValue(value)
		return t

	func checkWin(r: BingoData.UserResult) -> void:
		var me := UserData.currentUserId
		if r.isWin:
			if r.userId == me:
				myWinId = r.userId
				myGold = r.nGold
				myGoldWin = r.nGoldWin
			else:
				playersWin.append(r)
		if r.userId == me:
			myExp = r.exp
			myLevel = r.level
			myGold = r.nGold
