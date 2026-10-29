## LatCaModule — ported from src/game/mini-game/menu/LatCa/LatCaModule.js (+ cmd/LatCaRequests.js, cmd/LatCaResponses.js)
## Lật Cá (MINIGAME3): everyone bets gold, each bettor gets a billiard ball with a hidden fish number, the highest
## number takes the pot. Network, game flow and the callbacks of LatCaScene (SCREEN_ID.LATCA).
## TODO(GĐ3): ShopModule (showShop)
## TODO(GĐ4): InviteFriendToBoardModule (called to a freemode room)
class_name LatCaModule
extends RootNetworkHandler

const MODE := DataLatCa.MODE
const N_PLAYERS := 8
const STATUS_WAITING := 0
const STATUS_STARTED := 1
const STATUS_RESULT := 2
const STATUS_FINISHED := 3
const FLY_ACTION_TIME := 1.0
const EVENT_ID := {DEAL_CARD_MOVE_FINISH = 1, OPEN_CARD_FINISH = 2, EFFECT_WIN_FINISH = 3, TAP_OPEN_MY_CARD = 5}
const EMO_SAD := [1, 4, 6, 9, 10, 11, 12, 14, 15, 16]
const EMO_HAPPY := [2, 3, 5, 7, 8, 13]
const RESULT_CODE_SUCCESS := 1
const RESULT_CODE_FAIL := -1
const RESULT_CODE_WRONG_STATUS := -2
const RESULT_CODE_OUT_OF_TICKETS := -3
const RESULT_CODE_HARASS := -4
## CONSTANTS.CACHED_KEY.LATCA_TUTORIAL
const CACHED_KEY_LATCA_TUTORIAL := "LATCA_TUTORIAL"

static var _instance: LatCaModule = null

var data: DataLatCa = null
## bet answers received while the cards are being dealt (replayed one per frame)
var listPackageBet: Array = []
var listBetAmounts: Array = []
var listEquipment = null
var _freeModeRoomInfoBeingCall = null
var _status := 0


static func getInstance() -> LatCaModule:
	if _instance == null:
		_instance = LatCaModule.new()
	return _instance


func _init() -> void:
	data = DataLatCa.getInstance()
	data.setMode(MODE.GOLD)


func _scene() -> LatCaScene:
	return LatCaScene.instance if is_instance_valid(LatCaScene.instance) else null


## goToMinigame: menu tile -> enter
## TODO(GĐ6): ResourceDownloader group LAT_CA
func goToMinigame() -> void:
	var id: int = MiniGameConstants.MINIGAME_ID.FLIP_FISH
	if not MiniGameManager.canJoinMinigame(id):
		MiniGameManager.getInstance().showPopupNotEnoughResource(id)
		return
	sendMG3EnterRequest()
	LevelInfoNetworkHandler.getInstance().reqLevelInfo()


func onGameMessage(id: int, msg: PackedByteArray) -> bool:
	match id:
		PacketId.MINIGAME3_ENTER:
			onMG3EnterResponse(MG3EnterResponse.new(msg))
			return true
		PacketId.MINIGAME3_STATUS:
			onMG3StatusResponse(MG3StatusResponse.new(msg))
			return true
		PacketId.MINIGAME3_JOIN:
			onMG3JoinResponse(MG3JoinResponse.new(msg))
			return true
		PacketId.MINIGAME3_CHAT:
			var c := MG3ChatResponse.new(msg)
			playerChat(c.userId, c.content, c.isEmo)
			return true
		PacketId.MINIGAME3_SHOW_TITLE:
			var t := MG3ShowTitleResponse.new(msg)
			playerShowTitle(t.userId, t.id, t.level)
			return true
		PacketId.MINIGAME3_LEAVE:
			onMG3LeaveResponse(MG3LeaveResponse.new(msg))
			return true
		PacketId.MINIGAME3_RESULT:
			_onResult(MG3ResultResponse.new(msg))
			return true
		PacketId.MINIGAME3_BET:
			onMG3BetResponse(MG3BetResponse.new(msg), id)
			return true
		PacketId.MINIGAME3_GIFT:
			onMG3GiftResponse(MG3GiftResponse.new(msg))
			return true
		PacketId.MINIGAME3_EQUIPMENT:
			var e := MG3EquipmentsResponse.new(msg)
			if _scene():
				setListEquipment(null)
				_scene().updateEquipment(e.UserEquip)
			else:
				setListEquipment(e.UserEquip)
			return true
		PacketId.MINIGAME_USE_ITEM:
			var u := MiniGameManager.MinigameUseItemResponse.new(msg)
			if u.itemId == ItemConstants.ITEM_ID.X2EXP:
				useX2ExpItem(u.result, u.userId, u.expireTime)
			return false
	return false


func _onResult(cmd: MG3ResultResponse) -> void:
	setStatus(STATUS_RESULT)
	if data.isMe(cmd.winID):
		data.user.nGold = cmd.gold
	if _scene():
		_scene().latCaResult(cmd)
	var me := LobbyModule.getInstance().getMyUserInfo()
	var newLevel: int = cmd.myLevel
	if newLevel != int(me.get("level", 0)):
		LevelInfoNetworkHandler.getInstance().reqLevelInfo(newLevel, newLevel)
	me["exp"] = cmd.myExp
	me["level"] = newLevel


## one queued bet answer per frame once the dealing is over (LatCaScene schedules this)
func handlePackageStuck() -> void:
	if listPackageBet.is_empty():
		return
	var cmd: MG3BetResponse = listPackageBet[0]
	if cmd.cmdID == PacketId.MINIGAME3_BET:
		onMG3BetResponse(cmd, cmd.cmdID)
	listPackageBet.remove_at(0)


# ──────────────────────── Requests ────────────────────────

func sendMG3ReadyRequest() -> void:
	sendPacketId(PacketId.MINIGAME3_READY)


func sendMG3EnterRequest() -> void:
	OfferData.getInstance().removeOffersByType(OfferConstant.TYPE.MG03)
	data.reset()
	sendPacketId(PacketId.MINIGAME3_ENTER)
	activeBetButton(0)


func sendMG3LeaveRequest() -> void:
	sendPacketId(PacketId.MINIGAME3_LEAVE)


func sendMG3BetRequest(amount: float) -> void:
	if amount <= 0:
		PopupRuleManager.popupBankrupt()
		return
	var r := MG3BetRequest.new()
	r.amount = amount
	sendPacket(r)


func sendMG3ChatRequest(content: String, isEmo: bool) -> void:
	var r := BCModule.MG2ChatRequest.new()
	r.content = content
	r.isEmo = isEmo
	r.cmd = PacketId.MINIGAME3_CHAT
	sendPacket(r)
	userChat(content, isEmo)


func sendMG3ShowTitleRequest(id: int, level: int, isCountAction: bool) -> void:
	var r := BCModule.MG2ShowTitleRequest.new()
	r.titleId = id
	r.level = level
	r.isCountAction = isCountAction
	r.cmd = PacketId.MINIGAME3_SHOW_TITLE
	sendPacket(r)
	userShowTitle(id, level)


func sendMG3GiftRequest(toUserId: int, amount: int) -> void:
	var r := BCModule.MG2GiftRequest.new()
	r.toUserId = toUserId
	r.amount = amount
	r.cmd = PacketId.MINIGAME3_GIFT
	sendPacket(r)


# ──────────────────────── Responses ────────────────────────

func onMG3JoinResponse(cmd: MG3JoinResponse) -> void:
	var p := DataLatCa.Player.new()
	p.userId = cmd.userId
	p.userName = cmd.userName
	p.userAvatar = cmd.userAvatar
	p.nGold = cmd.gold
	p.country = cmd.country
	onPlayerJoinRoom(p)


func onMG3EnterResponse(cmd: MG3EnterResponse) -> void:
	resetFreeModeRoomInfoBeingCall()
	updateUserInfo(cmd.userGold)  # so updateListPlayers below skips me
	data.updateListPlayers(cmd.usersList)
	var onLoaded := func():
		updateUserInfo(cmd.userGold)
		updateListBetAmounts(cmd.buttonsList)
		if _scene():
			_scene().updateListPlayers(data.listPlayers)
			if getStatus() == STATUS_STARTED:
				_scene().syncBetPlayersCards()
		activeBetButton(1)
		sendMG3ReadyRequest()
		updateMaxGiftCnt(int(LobbyModule.getInstance()._data.get("MINIGAME3_DAILY_GIFT_SEND", 0)))
		updateGiftCnt(cmd.giftGiveCnt)
		var key := CACHED_KEY_LATCA_TUTORIAL + str(UserData.currentUserId)
		if not UserData.getBoolFromKey(key, false) and _scene():
			_scene().showTutorial(false)
			UserData.setBoolFromKey(key, true)
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LATCA, onLoaded)


func onMG3LeaveResponse(cmd: MG3LeaveResponse) -> void:
	if cmd.userId == data.user.userId:
		ExpMinigameDataModule.getInstance().setSessionExp(MiniGameConstants.MINIGAME_ID.FLIP_FISH, cmd.exp)
		if cmd.reason != "":
			showPopupKick(cmd.reason)
	else:
		onPlayerLeaveRoom(cmd.userId)


func showPopupKick(message: String) -> void:
	var parent := PopupManager.getParentForPopup()
	if not is_instance_valid(parent) or parent.has_node("popup_kich"):
		return
	var popup := PopupInformWithEmo.new()
	popup.name = "popup_kich"
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setEmo("emo_16.png")
	popup.setMessage(message)
	popup.setOkFunc(func():
		if not checkBeingCallToFreemodeRoom(false):
			leaveRoom(ScreenMgr.SCREEN_ID.LOBBY))


func onMG3StatusResponse(cmd: MG3StatusResponse) -> void:
	setStatus(cmd.status)
	match cmd.status:
		STATUS_WAITING:
			sendMG3ReadyRequest()
		STATUS_STARTED:
			if cmd.time >= 5:
				startGame()
				updateRemainingBetTime(cmd.time)
				if _scene():
					_scene().startNewGame()
		STATUS_RESULT:
			if _scene():
				_scene().resultEffect = true
			updateFlagCanBet(false)
		STATUS_FINISHED:
			data.resetBetData()
			updateFlagCanBet(false)
			sendMG3ReadyRequest()


func onMG3BetResponse(cmd: MG3BetResponse, id: int) -> void:
	if not data:
		return
	var layer := _scene()
	if not layer:
		# scene still loading: keep the bet in data so the ball is lit on entering (updateListPlayers / updateBetStatus)
		if cmd.result == RESULT_CODE_SUCCESS and not data.isMe(cmd.userId):
			data.playerBetLatCa(cmd.userId, cmd.amount, cmd.gold)
		return
	if layer.isDealing():
		cmd.cmdID = id
		listPackageBet.append(cmd)
		return
	match cmd.result:
		RESULT_CODE_SUCCESS:
			if data.isMe(cmd.userId):
				userBet(cmd.amount, cmd.gold, cmd.numPlayerBet)
				Sound.playSoundEffect(SoundEffects.latca_bet)
			else:
				playerBet(cmd.userId, cmd.amount, cmd.gold)
		RESULT_CODE_OUT_OF_TICKETS:
			if data.user.getTotalBetAmount() <= 0:
				showOutOfTicketInform()


func onMG3GiftResponse(cmd: MG3GiftResponse) -> void:
	var layer := _scene()
	match cmd.resultCode:
		1:
			if data.isMe(cmd.fromUserId):
				updateUserGold(cmd.fromGold)
				data.updateGiftCnt(data.getGiftCnt() + 1)
				if layer:
					layer.doActionUserSendGift(cmd.toUserId)
					ItemsManager.getInstance().addItemInventoryAmount(ItemConstants.ITEM_ID.RING, -1)
					layer.updateRing()
			elif data.isMe(cmd.toUserId):
				updateUserGold(cmd.toGold)
				var player := data.getPlayer(cmd.fromUserId)
				if player:
					NotificationLayer.getInstance().notifyFriendSendMeGift(player.getDisplayName(), player.getAvatar(),
						DataLatCa.getGiftNameByMode(data.getMode()), cmd.amount)
					if layer:
						layer.doActionUserTakeGift(cmd.fromUserId)
			else:
				var fromPlayer := data.getPlayer(cmd.fromUserId)
				var toPlayer := data.getPlayer(cmd.toUserId)
				if fromPlayer and toPlayer:
					NotificationLayer.getInstance().notifyFriendSendFriendGift(fromPlayer.getAvatar(), fromPlayer.getDisplayName(),
						toPlayer.getDisplayName(), DataLatCa.getGiftNameByMode(data.getMode()), cmd.amount)
					if layer:
						layer.doActionPlayerSendGift(cmd.fromUserId, cmd.toUserId)
			if data.getMode() == MODE.GOLD:
				LobbyModule.getInstance().sendUpdateInventory()
		-1:
			if data.isMe(cmd.fromUserId):
				_messageBox("txt_failed_please_check_again")
		-2:
			_messageBox("txt_bc_full_gift_today")
		-3:
			_messageBox("txt_LatCa_out_of_tickets" if data.getMode() == MODE.GEM else "txt_bc_out_of_ring")
		-4:
			_messageBox("txt_player_not_found")
		-5:
			_messageBox("txt_player_cant_receive_anymore")


func _messageBox(key: String) -> void:
	PopupManager.inform(Localization.text(key), Emoticon.random(Emoticon.GROUP_NEGATIVE))


# ──────────────────────── Data ────────────────────────

func getData() -> DataLatCa:
	return data


func setListEquipment(l) -> void:
	listEquipment = l


func getListEquipment():
	return listEquipment


func resetZOderPlayers() -> void:
	if _scene():
		_scene().resetZOderPlayers()


func showShop() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)  # cmdSendShopInfo(SHOP_GOLD) + SHOP_SHOW_SHOP


func hideInteractMenu() -> void:
	if _scene():
		_scene().hideInteractMenu()


func showOutOfTicketInform() -> void:
	DailyModule.getInstance().showGuiNotEnoughGoldInGame()


## bet with the active button (or the remembered last bet), capped to my gold
func onLatCaUserBet() -> void:
	var layer := _scene()
	if not data or not layer:
		return
	var amount := data.getCurrentBetAmount(false)
	if data.user.nGold < amount:
		amount = data.user.nGold
	if data.user.nGold <= 0 and layer.guiLatCaUser.goldBetting <= 0:
		PopupRuleManager.popupBankrupt()
		return
	sendMG3BetRequest(amount)


func userChat(content: String, isEmo: bool) -> void:
	if not data or not _scene():
		return
	data.userChat(content, isEmo)
	_scene().userChat(content, isEmo)


func userShowTitle(id: int, level: int) -> void:
	if _scene():
		_scene().userShowTitle(id, level)


func playerChat(playerId: int, content: String, isEmo: bool) -> void:
	if not content.contains(".png"):
		isEmo = false
	if not data or not _scene():
		return
	data.playerChat(playerId, content, isEmo)
	_scene().playerChat(playerId, content, isEmo)


func playerShowTitle(playerId: int, id: int, level: int) -> void:
	if _scene():
		_scene().playerShowTitle(playerId, id, level)


func playerSayHi(playerId: int) -> void:
	var i := int(roundf(randf_range(1, 3)))
	playerChat(playerId, Localization.text("txt_LatCa_welcome_" + str(i)), false)


func showInteractMenu(playerId: int, hud = null) -> void:
	if data:
		var p := data.getPlayer(playerId)
		if p and _scene():
			_scene().showInteractMenu(playerId, p.getDisplayName(), p.userAvatar, hud)


func userBet(amount: float, nGold: float, numPlayer: int) -> void:
	if data:
		if data.user:
			data.user.setIsBet(true)
		updateUserGold(nGold)
	if _scene():
		_scene().doActionUserBetLatCa(amount, numPlayer)


func playerBet(playerId: int, amount: float, nGold: float) -> void:
	var layer := _scene()
	if not data or not layer:
		return
	data.playerBetLatCa(playerId, amount, nGold)
	layer.updateListPlayers(data.listPlayers)
	layer.doActionPlayerBetLatCa(playerId, amount)


func onPlayerJoinRoom(playerData: DataLatCa.Player) -> void:
	if data:
		data.onPlayerJoinRoom(playerData)
	var uiUpdated := false
	if _scene():
		uiUpdated = _scene().updateListPlayers(data.listPlayers)
	if not uiUpdated:
		return
	playerSayHi(playerData.userId)
	NotificationLayer.getInstance().notifyJoinRoom(playerData.getDisplayName(), playerData.getAvatar())


func leaveRoom(nextScreen: int = -1) -> void:
	if nextScreen >= 0:
		ScreenMgr.viewScreenById(nextScreen)


func onPlayerLeaveRoom(playerId: int) -> void:
	if data:
		data.onPlayerLeaveRoom(playerId)
	var layer := _scene()
	if not layer:
		return
	layer.playerLeaveRoom(playerId)
	# as the JS: looked up after data.onPlayerLeaveRoom reset the seat (userId -1), so it is not found any more and
	# Lat Ca shows no leave toast (BC / Bingo look the player up first)
	var player := data.getPlayer(playerId)
	if player:
		NotificationLayer.getInstance().notifyLeaveRoom(player.getDisplayName(), player.getAvatar())
	if not layer.resultEffect or playerId != layer.getWinID():
		layer.updateListPlayers(data.listPlayers)
	else:
		layer.delayUpdateListPlayer = true
	var menu = layer.getInteractMenu()
	if menu and menu.getId() == playerId:
		layer.hideInteractMenu()


func startGame() -> void:
	var layer := _scene()
	if layer:
		layer.hideWaitingLayer()
		layer.shuffleColor()
	updateFlagCanBet(false)


func updateUserInfo(userGold: float) -> void:
	updateUserData(LobbyModule.getInstance().getMyUserInfo())
	updateUserGold(userGold)


func activeBetButton(index: int, gold: float = 0.0) -> void:
	if not data or not _scene():
		return
	data.activeBetButton(index, gold)
	_scene().activeBetButton(index)


func updateUserData(info: Dictionary) -> void:
	data.updateUserData(info)
	if _scene():
		_scene().updateUserData(info)


func updateUserGold(nGold: float) -> void:
	data.user.nGold = nGold
	if _scene():
		_scene().updateUserGold(nGold)


func updateListBetAmounts(l: Array) -> void:
	listBetAmounts = l
	data.updateListBetAmounts(l)
	if _scene():
		_scene().updateListBetAmounts(l)


## the last button is "all in"
func updateAllInBetAmount() -> void:
	if listBetAmounts.is_empty():
		return
	listBetAmounts[listBetAmounts.size() - 1] = data.user.nGold
	data.updateListBetAmounts(listBetAmounts)
	if _scene():
		_scene().updateListBetAmounts(listBetAmounts)


func updateGiftCnt(n: int) -> void:
	data.updateGiftCnt(n)


func updateMaxGiftCnt(n: int) -> void:
	data.updateMaxGiftCnt(n)


func updateListPlayersDelay() -> void:
	if _scene():
		_scene().updateListPlayers(data.listPlayers)


func updateRemainingBetTime(time: float) -> void:
	if not data or not _scene():
		return
	data.updateRemainingBetTime(time)
	_scene().updateRemainingBetTime(time)


func updateRemainingBetTimeData(time: float) -> void:
	if not data:
		return
	data.updateRemainingBetTime(time)
	if time <= 0:
		updateFlagCanBet(false)


func updateFlagCanBet(canBet: bool) -> void:
	if _scene():
		_scene().setCanBet(canBet)
	if data:
		data.updateFlagCanBet(canBet)


func checkVIPHUD(userID: int) -> bool:
	return _scene().checkVIPHUD(userID) if _scene() else false


func refreshRings() -> void:
	if _scene():
		_scene().refreshRings()


func eventCallback(eventID: int, d = null) -> void:
	if _scene():
		_scene().eventCallback(eventID, d)


## Utility.random(0, n, false) rounds, so the last index can be n (undefined in JS -> "emo_undefined.png", no frame)
func getEmoSad() -> String:
	var rd := int(roundf(randf_range(0, EMO_SAD.size())))
	return "emo_" + (str(EMO_SAD[rd]) if rd < EMO_SAD.size() else "undefined") + ".png"


func getEmoHappy() -> String:
	var rd := int(roundf(randf_range(0, EMO_HAPPY.size())))
	return "emo_" + (str(EMO_HAPPY[rd]) if rd < EMO_HAPPY.size() else "undefined") + ".png"


func getNumPlayerBetting() -> int:
	return _scene().numPlayer if _scene() else 0


func useX2ExpItem(result: int, userId: int, expireTime: float) -> void:
	if _scene():
		_scene().useX2ExpItem(result, userId, expireTime)


func deactivateX2ExpItem(userId: int) -> void:
	if _scene():
		_scene().deactivateX2ExpItem(userId)


func getStatus() -> int:
	return _status


func setStatus(s: int) -> void:
	_status = s


func getLayer() -> LatCaScene:
	return _scene()


## auto bet: 0.5 s after betting opens if "auto" is on and I have not bet yet
func checkUserAutoPlay() -> void:
	var layer := _scene()
	if not data or not layer or not data.user:
		return
	if getStatus() == STATUS_RESULT or data.user.isBet():
		return
	if layer.guiLatCaUser.isAutoBet():
		var t := layer.create_tween()
		t.tween_interval(0.5)
		t.tween_callback(onLatCaUserBet)


func onInvitationToFreemodeAnswerAccept(roomInfo, _guiInvitation = null) -> void:
	if roomInfo == null or not data or not data.user:
		return
	_freeModeRoomInfoBeingCall = roomInfo
	if not data.user.isBet():
		checkBeingCallToFreemodeRoom(true)


func checkBeingCallToFreemodeRoom(willSendLeaveRequest: bool) -> bool:
	if _freeModeRoomInfoBeingCall != null:
		if willSendLeaveRequest:
			sendMG3LeaveRequest()
		_freeModeRoomInfoBeingCall = null  # TODO(GĐ4): InviteFriendToBoardModule.joinRoom
		return true
	return false


func resetFreeModeRoomInfoBeingCall() -> void:
	_freeModeRoomInfoBeingCall = null


# ──────────────────────── Packets ────────────────────────

class MG3BetRequest extends OutPacket:
	var amount := 0.0

	func getId() -> int:
		return PacketId.MINIGAME3_BET

	func writeData() -> void:
		putDouble(amount)


class MG3EnterResponse extends InPacket:
	var userGold := 0.0
	var buttonsList: Array = []
	var giftGiveCnt := 0
	var giftRevCnt := 0
	var usersList: Array = []

	func readData() -> void:
		userGold = getDouble()
		buttonsList = Array(readDoubleArray(getByte()))
		giftGiveCnt = getInt()
		giftRevCnt = getInt()
		var n := getByte()
		for i in n:
			var p := DataLatCa.Player.new()
			p.userId = getInt()
			p.userName = getString()
			p.userAvatar = getString()
			p.country = getShort()
			p.exp = getDouble()
			p.level = getInt()
			p.setIsBet(getBool())
			usersList.append(p)


class MG3BetResponse extends InPacket:
	var cmdID := 0
	var result := 0
	var userId := 0
	var amount := 0.0
	var gold := 0.0
	var numPlayerBet := 0

	func readData() -> void:
		result = getByte()
		userId = getInt()
		amount = getDouble()
		gold = getDouble()
		numPlayerBet = getByte()


class MG3LeaveResponse extends InPacket:
	var userId := 0
	var reason := ""
	var nGold := 0.0
	var exp := 0.0

	func readData() -> void:
		userId = getInt()
		reason = getString()
		nGold = getDouble()
		exp = getDouble()


class MG3ChatResponse extends InPacket:
	var userName := ""
	var userId := 0
	var content := ""
	var isEmo := false

	func readData() -> void:
		userName = getString()
		userId = getInt()
		content = getString()
		isEmo = getBool()


class MG3ShowTitleResponse extends InPacket:
	var userName := ""
	var userId := 0
	var id := 0
	var level := 0

	func readData() -> void:
		userName = getString()
		userId = getInt()
		id = getByte()
		level = getByte()


class MG3GiftResponse extends InPacket:
	var resultCode := 0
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


class MG3ResultResponse extends InPacket:
	var userCnt := 0
	var usersList: Array = []
	var winID := 0  # winner user id (-1: nobody played)
	var betWin := 0.0
	var gold := 0.0
	var myExp := 0.0
	var myLevel := 0
	var myWinAmount := 0.0

	func readData() -> void:
		userCnt = getByte()
		for i in userCnt:
			var uid := getInt()
			var card := getInt()
			var e := getDouble()
			var l := getInt()
			usersList.append(DataLatCa.Result.new(uid, card, e, l))
			if uid == UserData.currentUserId:
				myExp = e
				myLevel = l
		winID = getInt()
		betWin = getDouble()
		myWinAmount = betWin if winID == UserData.currentUserId else 0.0
		gold = getDouble()


class MG3StatusResponse extends InPacket:
	var zoneId := 0
	var status := 0
	var time := 0

	func readData() -> void:
		zoneId = getInt()
		status = getInt()
		time = getInt()


class MG3JoinResponse extends InPacket:
	var userId := 0
	var userName := ""
	var userAvatar := ""
	var gold := 0.0
	var country := 0
	var exp := 0.0
	var level := 0

	func readData() -> void:
		userId = getInt()
		userName = getString()
		userAvatar = getString()
		gold = getDouble()
		country = getShort()
		exp = getDouble()
		level = getInt()


## the JS ctor clears UserEquip after reading: always empty
class MG3EquipmentsResponse extends InPacket:
	var UserEquip: Array = []

	func readData() -> void:
		var n := getByte()
		for i in n:
			getInt()
			var size := getByte()
			for j in size:
				getInt()
		UserEquip = []
