## BCModule — ported from src/game/mini-game/menu/baucua/BCModule.js (+ cmd/BCRequests.js, cmd/BCResponses.js)
## Bầu Cua / "Máy Gắp Thú" (MINIGAME2, gem or gold mode): network, game flow and the chain of animation callbacks
## (shake -> đặt đế -> bet time -> khui nhà -> open box -> results -> pay out). BCScene is the screen (SCREEN_ID.BAUCUA).
## TODO(GĐ3): ShopModule (showShop), MedalShop
## TODO(GĐ4): InviteFriendToBoardModule (called to a freemode room)
class_name BCModule
extends RootNetworkHandler

const BC_MODE := BCUtils.BC_MODE
const N_PLAYERS := 8
const STATUS_WAITING := 0
const STATUS_STARTED := 1
const STATUS_RESULT := 2
const STATUS_FINISHED := 3
const FLY_ACTION_TIME := 1.0
## MG2BetResponse.RESULT_CODE_* / MG2ResetResponse.RESULT_CODE_*
const RESULT_CODE_SUCCESS := 1
const RESULT_CODE_FAIL := -1
const RESULT_CODE_WRONG_STATUS := -2
const RESULT_CODE_OUT_OF_TICKETS := -3
const RESULT_CODE_HARASS := -4
## CONSTANTS.CACHED_KEY.BC_TUTORIAL
const CACHED_KEY_BC_TUTORIAL := "BC_TUTORIAL"
## PAYMENT_SHOP_TYPE
const SHOP_GOLD := 1
const SHOP_DIAMOND := 2

static var _instance: BCModule = null

var data: DataBCModule = null
var listBetAmounts: Array = []
var listEquipment = null
var _freeModeRoomInfoBeingCall = null


static func getInstance() -> BCModule:
	if _instance == null:
		_instance = BCModule.new()
	return _instance


func _init() -> void:
	data = DataBCModule.getInstance()


func _scene() -> BCScene:
	return BCScene.instance if is_instance_valid(BCScene.instance) else null


func onGameMessage(id: int, msg: PackedByteArray) -> bool:
	match id:
		PacketId.MINIGAME2_ENTER:
			onMG2EnterResponse(MG2EnterResponse.new(msg), BC_MODE.GEM)
			return true
		PacketId.MINIGAME2_ENTER_GOLD:
			onMG2EnterResponse(MG2EnterGoldResponse.new(msg), BC_MODE.GOLD)
			return true
		ProtoCmd.MINIGAME2_ENTER_NEW:
			onMG2EnterResponse2(Proto.decode("minigame02.ResponseMinigame02Enter", InPacket.new(msg).getFlatBuffer()))
			return true
		PacketId.MINIGAME2_BET:
			onMG2BetResponse(MG2BetResponse.new(msg), SHOP_DIAMOND)
			return true
		PacketId.MINIGAME2_BET_GOLD:
			onMG2BetResponse(MG2BetGoldResponse.new(msg), SHOP_GOLD)
			return true
		PacketId.MINIGAME2_LEAVE:
			onMG2LeaveResponse(MG2LeaveResponse.new(msg))
			return true
		PacketId.MINIGAME2_RESET:
			onMG2ResetResponse(MG2ResetResponse.new(msg))
			return true
		PacketId.MINIGAME2_CHAT:
			var c := MG2ChatResponse.new(msg)
			playerChat(c.userId, c.content, c.isEmo)
			return true
		PacketId.MINIGAME2_SHOW_TITLE:
			var t := MG2ShowTitleResponse.new(msg)
			playerShowTitle(t.userId, t.id, t.level)
			return true
		PacketId.MINIGAME2_GIFT:
			onMG2GiftResponse(MG2GiftResponse.new(msg))
			return true
		PacketId.MINIGAME2_GIFT_GOLD:
			onMG2GiftResponse(MG2GiftGoldResponse.new(msg))
			return true
		PacketId.MINIGAME2_REWARD:
			onMG2RewardResponse(MG2RewardResponse.new(msg))
			return true
		PacketId.MINIGAME2_NOTIFY:
			return true
		PacketId.MINIGAME2_RESULT:
			onMG2ResultResponse(MG2ResultResponse.new(msg))
			return true
		PacketId.MINIGAME2_RESULT_GOLD:
			onMG2ResultResponse(MG2ResultGoldResponse.new(msg))
			return true
		PacketId.MINIGAME2_STATUS:
			onMG2StatusResponse(MG2StatusResponse.new(msg))
			return true
		PacketId.MINIGAME2_JOIN:
			onMG2JoinResponse(MG2JoinResponse.new(msg))
			return true
		PacketId.MINIGAME2_EQUIPMENT:
			onMG2Equiments(MG2EquipmentsResponse.new(msg))
			return true
		PacketId.MINIGAME_USE_ITEM:
			onMinigameUseItem(MiniGameManager.MinigameUseItemResponse.new(msg))
			return false
	return false


# ──────────────────────── Requests ────────────────────────

func sendMG2ReadyRequest() -> void:
	sendPacketId(PacketId.MINIGAME2_READY)


func sendMG2EnterRequest(mode: int) -> void:
	OfferData.getInstance().removeOffersByType(OfferConstant.TYPE.MG02_GOLD)
	OfferData.getInstance().removeOffersByType(OfferConstant.TYPE.MG02_GEM)
	data.reset()
	data.mode = mode
	var T: Dictionary = ProtoEnum.minigame02.Minigame02Type
	var type: int = T.TICKET if mode == BC_MODE.GEM else T.GOLD
	sendProtobuf(ProtoCmd.MINIGAME2_ENTER_NEW, Proto.encode("minigame02.RequestMinigame02Enter", {"type": type}))


func sendMG2LeaveRequest() -> void:
	sendPacketId(PacketId.MINIGAME2_LEAVE)


func sendMG2BetRequest(choose: int, amount: float) -> void:
	if amount <= 0:
		PopupRuleManager.popupBankrupt()
		return
	sendProtobuf(ProtoCmd.MINIGAME2_BET_NEW, Proto.encode("minigame02.RequestMinigame02Bet",
		{"choose": choose, "betValue": int(amount)}))


func sendMG2ResetRequest() -> void:
	sendPacketId(PacketId.MINIGAME2_RESET)


func sendMG2ChatRequest(content: String, isEmo: bool) -> void:
	var r := MG2ChatRequest.new()
	r.content = content
	r.isEmo = isEmo
	sendPacket(r)
	userChat(content, isEmo)


func sendMG2ShowTitleRequest(id: int, level: int, isCountAction: bool) -> void:
	var r := MG2ShowTitleRequest.new()
	r.titleId = id
	r.level = level
	r.isCountAction = isCountAction
	sendPacket(r)
	userShowTitle(id, level)


func sendMG2GiftRequest(toUserId: int, amount: int) -> void:
	var r := MG2GiftRequest.new()
	r.toUserId = toUserId
	r.amount = amount
	sendPacket(r)


func sendMinigameUseItem(itemId: int, amount: int) -> void:
	MiniGameManager.getInstance().sendMinigameUseItem(itemId, amount)


# ──────────────────────── Responses ────────────────────────

func onMG2JoinResponse(cmd: MG2JoinResponse) -> void:
	var p := DataBCPlayer.new()
	p.userId = cmd.userId
	p.userName = cmd.userName
	p.userAvatar = cmd.userAvatar
	p.nDiamonds = cmd.nDiamonds if data.getMode() == BC_MODE.GEM else cmd.gold
	p.country = cmd.country
	onPlayerJoinRoom(p)


## binary enter (old server path)
func onMG2EnterResponse(cmd, mode: int) -> void:
	data.setMode(mode)
	resetFreeModeRoomInfoBeingCall()
	_enter(cmd.listBetAmounts, cmd.giftCnt, cmd.listPlayers)


## protobuf enter (MINIGAME2_ENTER_NEW)
func onMG2EnterResponse2(response: Dictionary) -> void:
	var T: Dictionary = ProtoEnum.minigame02.Minigame02Type
	data.setMode(BC_MODE.GOLD if int(response.get("type", 0)) == T.GOLD else BC_MODE.GEM)
	resetFreeModeRoomInfoBeingCall()
	var players := []
	for p in response.get("players", []):
		players.append(DataBCPlayer.createFromProtoObj(p))
	var bets := []
	for b in response.get("betChannels", []):
		bets.append(float(b))
	_enter(bets, int(response.get("giftCnt", 0)), players)


func _enter(betAmounts: Array, giftCnt: int, players: Array) -> void:
	var onLoaded := func():
		updateUserInfo()
		updateListBetAmounts(betAmounts)
		activeBetButton(1)
		var lobbyData: Dictionary = LobbyModule.getInstance()._data
		var maxGiftCnt: int = lobbyData.get("MINIGAME2_DAILY_GIFT_SEND" if data.getMode() == BC_MODE.GEM
			else "MINIGAME2_DAILY_GOLD_SEND", 0)
		updateMaxGiftCnt(maxGiftCnt)
		updateGiftCnt(giftCnt)
		updateListPlayers(players)
		sendMG2ReadyRequest()
		var key := CACHED_KEY_BC_TUTORIAL + str(UserData.currentUserId)
		if not UserData.getBoolFromKey(key, false) and _scene():
			_scene().showTutorial()
			UserData.setBoolFromKey(key, true)
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.BAUCUA, onLoaded)


func onMG2LeaveResponse(cmd: MG2LeaveResponse) -> void:
	if cmd.userId == UserData.currentUserId:
		ExpMinigameDataModule.getInstance().setSessionExp(MiniGameConstants.MINIGAME_ID.DICE_GAME_GOLD, cmd.exp)
		if cmd.reason != "":
			showPopupKick(cmd.reason)
		elif _freeModeRoomInfoBeingCall != null:
			_freeModeRoomInfoBeingCall = null  # TODO(GĐ4): InviteFriendToBoardModule.joinRoom
		else:
			leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)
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
		if _freeModeRoomInfoBeingCall != null:
			_freeModeRoomInfoBeingCall = null  # TODO(GĐ4): InviteFriendToBoardModule.joinRoom
		else:
			leaveRoom(ScreenMgr.SCREEN_ID.LOBBY))


func onMG2StatusResponse(cmd: MG2StatusResponse) -> void:
	match cmd.status:
		STATUS_WAITING:
			sendMG2ReadyRequest()
		STATUS_STARTED:
			startGame()
			updateRemainingBetTime(cmd.time)
		STATUS_RESULT:
			updateFlagCanBet(false)
		STATUS_FINISHED:
			updateFlagCanBet(false)
			sendMG2ReadyRequest()


func onMG2ResultResponse(cmd) -> void:
	if data:
		data.updateBetResults(cmd.listPlayersResults)
	updateListResults(cmd.results)
	if data:
		if _scene():
			_scene().updateListPlayers(data.listPlayers)
		var me := LobbyModule.getInstance().getMyUserInfo()
		var myLevel: int = cmd.myLevel
		if myLevel != int(me.get("level", 0)):
			LevelInfoNetworkHandler.getInstance().reqLevelInfo(myLevel, myLevel + 1)
		me["exp"] = cmd.myExp
		me["level"] = myLevel


func onMG2BetResponse(cmd, shopType: int) -> void:
	if not data:
		return
	var isMe := data.isMe(cmd.userId)
	match cmd.resultCode:
		RESULT_CODE_SUCCESS:
			if isMe:
				userBet(cmd.choose, cmd.amount, cmd.nDiamonds)
			else:
				playerBet(cmd.userId, cmd.choose, cmd.amount, cmd.nDiamonds)
		RESULT_CODE_OUT_OF_TICKETS:
			if data.user.getTotalBetDiamonds() <= 0 and shopType == SHOP_DIAMOND:
				showOutOfTicketInform()
			elif shopType == SHOP_GOLD:
				PopupManager.showPopupOutOfGold()


func onMG2ResetResponse(cmd: MG2ResetResponse) -> void:
	if not data or not _scene():
		return
	var value: float = cmd.nDiamonds if data.getMode() == BC_MODE.GEM else cmd.gold
	if cmd.resultCode == RESULT_CODE_SUCCESS:
		if data.isMe(cmd.userId):
			userResetBet(value)
		else:
			playerResetBet(cmd.userId, value)


func onMG2GiftResponse(cmd) -> void:
	var layer := _scene()
	match cmd.resultCode:
		1:
			if data.isMe(cmd.fromUserId):
				updateUserNumDiamonds(cmd.fromNumDiamonds)
				updatePlayerDiamonds(cmd.toUserId, cmd.toNumDiamonds)
				data.updateGiftCnt(data.getGiftCnt() + 1)
				if layer:
					layer.doActionUserSendGift(cmd.toUserId)
				if data.getMode() == BC_MODE.GOLD:
					ItemsManager.getInstance().addItemInventoryAmount(ItemConstants.ITEM_ID.RING, -1)
					if layer:
						layer.refreshRings()
			elif data.isMe(cmd.toUserId):
				updateUserNumDiamonds(cmd.toNumDiamonds)
				updatePlayerDiamonds(cmd.fromUserId, cmd.fromNumDiamonds)
				var player := data.getPlayer(cmd.fromUserId)
				if player:
					NotificationLayer.getInstance().notifyFriendSendMeGift(player.getDisplayName(), player.getAvatar(),
						BCUtils.getGiftNameByMode(data.getMode()), cmd.amount)
					if layer:
						layer.doActionUserTakeGift(cmd.fromUserId)
			else:
				updatePlayerDiamonds(cmd.fromUserId, cmd.fromNumDiamonds)
				updatePlayerDiamonds(cmd.toUserId, cmd.toNumDiamonds)
				var fromPlayer := data.getPlayer(cmd.fromUserId)
				var toPlayer := data.getPlayer(cmd.toUserId)
				if fromPlayer and toPlayer:
					NotificationLayer.getInstance().notifyFriendSendFriendGift(fromPlayer.getAvatar(), fromPlayer.getDisplayName(),
						toPlayer.getDisplayName(), BCUtils.getGiftNameByMode(data.getMode()), cmd.amount)
					if layer:
						layer.doActionPlayerSendGift(cmd.fromUserId, cmd.toUserId)
		-1:
			if data.isMe(cmd.fromUserId):
				_messageBox("txt_failed_please_check_again")
		-2:
			_messageBox("txt_bc_full_gift_today")
		-3:
			_messageBox("txt_bc_out_of_tickets" if data.getMode() == BC_MODE.GEM else "txt_bc_out_of_ring")
		-4:
			_messageBox("txt_player_not_found")
		-5:
			_messageBox("txt_player_cant_receive_anymore")


## PoolFunction.SYSTEM_SHOW_MESSAGE_BOX
func _messageBox(key: String) -> void:
	PopupManager.inform(Localization.text(key), Emoticon.random(Emoticon.GROUP_NEGATIVE))


func onMG2RewardResponse(cmd: MG2RewardResponse) -> void:
	data.setGemDailyReward(cmd.nDiamonds)
	if cmd.nDiamonds > 0 and _scene():
		_scene().showPopupBCDailyReward()


func onMG2Equiments(cmd: MG2EquipmentsResponse) -> void:
	if _scene():
		setListEquipment(null)
		_scene().updateEquipment(cmd.UserEquip)
	else:
		setListEquipment(cmd.UserEquip)


# ──────────────────────── Data ────────────────────────

func getData() -> DataBCModule:
	return data


func setListEquipment(l) -> void:
	listEquipment = l


func getListEquipment():
	return listEquipment


func resetZOderPlayers() -> void:
	if _scene():
		_scene().resetZOderPlayers()


func showShop() -> void:
	# cmdSendShopInfo(mode GEM ? SHOP_DIAMOND : SHOP_GOLD) + SHOP_SHOW_SHOP
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_DIAMOND if data.getMode() == BC_MODE.GEM
		else ShopConstant.SHOP_TYPE.SHOP_GOLD)


func hideInteractMenu() -> void:
	if _scene():
		_scene().hideInteractMenu()


func showOutOfTicketInform() -> void:
	PopupManager.showPopupOutOfGem()


# ──────────────────────── Animation chain ────────────────────────

func onActionDealerShakeDone() -> void:
	updateAllInBetAmount()
	var layer := _scene()
	if not data or not layer:
		return
	layer.doActionDatDe()
	layer.doActionBetButtonsNhun()


func onActionDatDeDone() -> void:
	var layer := _scene()
	if not data or not layer:
		return
	layer.doActionShowTimer()
	updateFlagCanBet(true)


func onActionKhuiNhaDone() -> void:
	var layer := _scene()
	if not data or not layer:
		return
	layer.doActionOpenBox(data.listResults)
	layer.hideDiadem()
	layer.doActionShowResults(data.listResults, data.resultType, data.listIdPlayersWin)


func onActionOpenBoxDone() -> void:
	var layer := _scene()
	if not data or not layer:
		return
	layer.doActionClearLoseDiamonds(data.listResults, data.user.listCurrentBets)


## result: card 0..5, resultType 1..3 (x1..x3)
func onActionResultMoveToCardDone(result: int, resultType: int, isLastCard: bool) -> void:
	if not data or not _scene():
		return
	_scene().doActionBetButtonsTakeResults(result, resultType, isLastCard)


func onActionLastCardTakeResultDone() -> void:
	var layer := _scene()
	if not data or not layer:
		return
	layer.doActionUpdateDiamondsOnBetTable(data.listResults, data.user.listCurrentBets)
	layer.doActionCloseBox()


func onActionUpdateDiamondsOnTableDone(hasUserUpdateDiamondAction: bool) -> void:
	var layer := _scene()
	if not data or not layer:
		return
	if hasUserUpdateDiamondAction:
		layer.doActionUserTakeWinDiamonds(data.getUserDiamondsBeforeWin(), data.getUserDiamonds())
	layer.hideHighlightResults()
	layer.doActionPlayersTakeWinDiamonds()
	layer.showNumWinGems(data.user, data.listPlayers, data.getMostWinPlayerId(), onShowNumWinGemsDone)
	if randf() < 0.5:
		if canDoActionCanocLose():
			layer.doAcitonCanocLose()
		elif canDoActionCanocWin():
			layer.doAcitonCanocWin()


func onUserTakeWinDiamondsDone() -> void:
	var layer := _scene()
	if not data or not layer:
		return
	data.resetBetData()
	layer.resetBetTable()


func onShowNumWinGemsDone() -> void:
	checkBeingCallToFreemodeRoom(true)


# ──────────────────────── Others ────────────────────────

## onUserBet(card): steps the bet button down while the bet is more than I have
func onUserBet(choose: int) -> void:
	if not data or not _scene():
		return
	var amount := data.getCurrentBetAmount()
	var n := data.user.nDiamonds
	while n < amount and data.indexActiveBetButton - 1 >= 0:
		activeBetButton(data.indexActiveBetButton - 1)
		amount = data.getCurrentBetAmount()
	sendMG2BetRequest(choose, amount)


func userResetBet(nDiamonds: float) -> void:
	if not data or not _scene():
		return
	data.userResetBet(nDiamonds)
	_scene().userResetBet(nDiamonds)
	checkBeingCallToFreemodeRoom(true)


func playerResetBet(playerId: int, nDiamonds: float) -> void:
	if not data or not _scene():
		return
	data.playerResetBet(playerId, nDiamonds)
	_scene().updateListPlayers(data.listPlayers)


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
	var i := int(roundf(randf_range(1, 3)))  # Utility.random(1, 3)
	playerChat(playerId, Localization.text("txt_bc_welcome_" + str(i)), false)


func showInteractMenu(playerId: int, hud = null) -> void:
	if data:
		var p := data.getPlayer(playerId)
		if p and _scene():
			_scene().showInteractMenu(playerId, p.getDisplayName(), p.userAvatar, hud)


func userBet(choose: int, amount: float, nDiamonds: float) -> void:
	if not data or not _scene():
		return
	data.userBet(choose, amount, nDiamonds)
	updateUserNumDiamonds(nDiamonds)
	_scene().doActionUserBet(choose, amount, data.getUserBetAmountForCard(choose))


func playerBet(playerId: int, choose: int, amount: float, nDiamonds: float) -> void:
	var layer := _scene()
	if not data or not layer:
		return
	data.playerBet(playerId, choose, amount, nDiamonds)
	layer.updateListPlayers(data.listPlayers)
	layer.doActionPlayerBet(playerId, choose, amount, data.getPlayerBetAmountForCard(playerId, choose))


func onPlayerJoinRoom(playerData: DataBCPlayer) -> void:
	if data:
		data.onPlayerJoinRoom(playerData)
	if _scene():
		_scene().updateListPlayers(data.listPlayers)
	playerSayHi(playerData.userId)
	NotificationLayer.getInstance().notifyJoinRoom(playerData.getDisplayName(), playerData.getAvatar())


func leaveRoom(nextScreen: int = ScreenMgr.SCREEN_ID.LOBBY) -> void:
	ScreenMgr.viewScreenById(nextScreen)


func onPlayerLeaveRoom(playerId: int) -> void:
	var layer := _scene()
	if not data or not layer:
		return
	var player := data.getPlayer(playerId)
	if player:
		NotificationLayer.getInstance().notifyLeaveRoom(player.getDisplayName(), player.getAvatar())
	data.onPlayerLeaveRoom(playerId)
	layer.updateListPlayers(data.listPlayers)
	var menu = layer.getInteractMenu()
	if menu and menu.getId() == playerId:
		layer.hideInteractMenu()


func startGame() -> void:
	var layer := _scene()
	if not data or not layer:
		return
	data.resetBetData()
	layer.resetBetTable()
	layer.hideHighlightResults()
	layer.hideWaitingLayer()
	layer.doActionShake(1)
	updateFlagCanBet(false)


func updateUserInfo() -> void:
	var info := LobbyModule.getInstance().getMyUserInfo()
	updateUserData(info)
	updateUserNumDiamonds(info.get("ticket", 0) if data.mode == BC_MODE.GEM else info.get("gold", 0))


func activeBetButton(index: int) -> void:
	if not data or not _scene():
		return
	data.activeBetButton(index)
	_scene().activeBetButton(index)


func updateUserData(info: Dictionary) -> void:
	data.updateUserData(info)
	if _scene():
		_scene().updateUserData(info)


func updateUserNumDiamonds(n: float) -> void:
	data.updateUserNumDiamonds(n)
	if _scene():
		_scene().updateUserNumDiamonds(n)


func updatePlayerDiamonds(id: int, n: float) -> void:
	data.updatePlayerDiamonds(id, n)
	if _scene():
		_scene().updatePlayerDiamonds(id, n)


func updateListBetAmounts(l: Array) -> void:
	listBetAmounts = l
	data.updateListBetAmounts(l)
	if _scene():
		_scene().updateListBetAmounts(l)


## the last bet button is "all in"
func updateAllInBetAmount() -> void:
	if listBetAmounts.is_empty():
		return
	listBetAmounts[listBetAmounts.size() - 1] = maxf(data.user.nDiamonds, 1)
	data.updateListBetAmounts(listBetAmounts)
	if _scene():
		_scene().updateListBetAmounts(listBetAmounts)


func updateGiftCnt(n: int) -> void:
	data.updateGiftCnt(n)


func updateMaxGiftCnt(n: int) -> void:
	data.updateMaxGiftCnt(n)


func updateListPlayers(l: Array) -> void:
	data.updateListPlayers(l)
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
	if not data or not _scene():
		return
	data.updateFlagCanBet(canBet)
	_scene().updateFlagCanBet(data.flagCanBet)


func updateListResults(l: Array) -> void:
	if not data or not _scene():
		return
	data.updateListResults(l)
	_scene().doActionKhuiNha()


func canDoActionCanocWin() -> bool:
	return data.isUserLoseAll() if data else false


func canDoActionCanocLose() -> bool:
	return data != null and (data.isUserWinAll() or data.isUserWinDoubleLose())


func checkVIPHUD(userID: int) -> bool:
	return _scene().checkVIPHUD(userID) if _scene() else false


func canShowChooseMode() -> bool:
	return int(LobbyModule.getInstance().getMyUserInfo().get("level", 0)) >= 200


func refreshRings() -> void:
	if _scene():
		_scene().refreshRings()


func onMinigameUseItem(cmd: MiniGameManager.MinigameUseItemResponse) -> void:
	if cmd.itemId == ItemConstants.ITEM_ID.X2EXP:
		useX2ExpItem(cmd.result, cmd.userId, cmd.expireTime)


func useX2ExpItem(result: int, userId: int, expireTime: float) -> void:
	if _scene():
		_scene().useX2ExpItem(result, userId, expireTime)


func deactivateX2ExpItem(userId: int) -> void:
	if _scene():
		_scene().deactivateX2ExpItem(userId)


func getLayer() -> BCScene:
	return _scene()


func onInvitationToFreemodeAnswerAccept(roomInfo, _guiInvitation = null) -> void:
	if roomInfo == null or not data or not data.user:
		return
	_freeModeRoomInfoBeingCall = roomInfo
	if not data.user.isBet():
		checkBeingCallToFreemodeRoom(true)


func checkBeingCallToFreemodeRoom(willSendLeaveRequest: bool) -> bool:
	if _freeModeRoomInfoBeingCall != null:
		if willSendLeaveRequest:
			sendMG2LeaveRequest()
		return true
	return false


func resetFreeModeRoomInfoBeingCall() -> void:
	_freeModeRoomInfoBeingCall = null


## goToMinigame(mode): menu tile -> enter (gold / gem)
## TODO(GĐ6): ResourceDownloader group BAU_CUA
func goToMinigame(mode: int) -> void:
	var id: int = MiniGameConstants.MINIGAME_ID.DICE_GAME_GEM if mode == BC_MODE.GEM \
		else MiniGameConstants.MINIGAME_ID.DICE_GAME_GOLD
	if not MiniGameManager.canJoinMinigame(id):
		MiniGameManager.getInstance().showPopupNotEnoughResource(id)
		return
	sendMG2EnterRequest(mode)
	LevelInfoNetworkHandler.getInstance().reqLevelInfo()


# ──────────────────────── Packets (BCRequests.js / BCResponses.js) ────────────────────────

class MG2ChatRequest extends OutPacket:
	var cmd: int = PacketId.MINIGAME2_CHAT  # Lật Cá / Bingo send the same layout with their own id
	var content := ""
	var isEmo := false

	func getId() -> int:
		return cmd

	func writeData() -> void:
		putString(content)
		putByte(1 if isEmo else 0)


class MG2ShowTitleRequest extends OutPacket:
	var cmd: int = PacketId.MINIGAME2_SHOW_TITLE  # Lật Cá / Bingo send the same layout with their own id
	var titleId := 0
	var level := 0
	var isCountAction := false

	func getId() -> int:
		return cmd

	func writeData() -> void:
		putByte(titleId)
		putByte(level)
		putByte(1 if isCountAction else 0)


class MG2GiftRequest extends OutPacket:
	var cmd: int = PacketId.MINIGAME2_GIFT  # Lật Cá / Bingo send the same layout with their own id
	var toUserId := 0
	var amount := 0

	func getId() -> int:
		return cmd

	func writeData() -> void:
		putInt(toUserId)
		putInt(amount)


class MG2EnterResponse extends InPacket:
	var ticket := 0.0
	var listBetAmounts: Array = []
	var giftCnt := 0
	var maxGiftCnt := 0
	var listPlayers: Array = []

	func readData() -> void:
		ticket = getInt()
		var n := getByte()
		for i in n:
			listBetAmounts.append(maxf(getInt(), 1))
		giftCnt = getInt()
		maxGiftCnt = getInt()
		var users := getByte()
		for i in users:
			var p := DataBCPlayer.new()
			p.userId = getInt()
			p.userName = getString()
			p.userAvatar = getString()
			p.nDiamonds = getInt()
			p.country = getShort()
			p.exp = getDouble()
			p.level = getInt()
			listPlayers.append(p)


class MG2EnterGoldResponse extends InPacket:
	var ticket := 0.0
	var listBetAmounts: Array = []
	var giftCnt := 0
	var listPlayers: Array = []

	func readData() -> void:
		ticket = getDouble()
		var n := getByte()
		for i in n:
			listBetAmounts.append(float(getInt()))
		giftCnt = getInt()
		var users := getByte()
		for i in users:
			var p := DataBCPlayer.new()
			p.userId = getInt()
			p.userName = getString()
			p.userAvatar = getString()
			p.nDiamonds = getDouble()
			p.country = getShort()
			p.exp = getDouble()
			p.level = getInt()
			listPlayers.append(p)


class MG2BetResponse extends InPacket:
	var resultCode := 0
	var userId := 0
	var choose := 0
	var amount := 0.0
	var nDiamonds := 0.0

	func readData() -> void:
		resultCode = getByte()
		userId = getInt()
		choose = getByte()
		amount = getInt()
		nDiamonds = getInt()


class MG2BetGoldResponse extends InPacket:
	var resultCode := 0
	var userId := 0
	var choose := 0
	var amount := 0.0
	var nDiamonds := 0.0

	func readData() -> void:
		resultCode = getByte()
		userId = getInt()
		choose = getByte()
		amount = getDouble()
		nDiamonds = getDouble()


class MG2LeaveResponse extends InPacket:
	var userId := 0
	var reason := ""
	var nDiamonds := 0
	var gold := 0.0
	var exp := 0.0

	func readData() -> void:
		userId = getInt()
		reason = getString()
		nDiamonds = getInt()
		gold = getDouble()
		exp = getDouble()


class MG2ResetResponse extends InPacket:
	var resultCode := 0
	var userId := 0
	var nDiamonds := 0
	var gold := 0.0

	func readData() -> void:
		resultCode = getByte()
		userId = getInt()
		nDiamonds = getInt()
		gold = getDouble()


class MG2ChatResponse extends InPacket:
	var userName := ""
	var userId := 0
	var content := ""
	var isEmo := false

	func readData() -> void:
		userName = getString()
		userId = getInt()
		content = getString()
		isEmo = getBool()


class MG2ShowTitleResponse extends InPacket:
	var userName := ""
	var userId := 0
	var id := 0
	var level := 0

	func readData() -> void:
		userName = getString()
		userId = getInt()
		id = getByte()
		level = getByte()


class MG2GiftResponse extends InPacket:
	var resultCode := 0
	var fromUserId := 0
	var fromNumDiamonds := 0.0
	var toUserId := 0
	var toNumDiamonds := 0.0
	var amount := 0

	func readData() -> void:
		resultCode = getByte()
		fromUserId = getInt()
		fromNumDiamonds = getInt()
		toUserId = getInt()
		toNumDiamonds = getInt()
		amount = getInt()


class MG2GiftGoldResponse extends InPacket:
	var resultCode := 0
	var fromUserId := 0
	var fromNumDiamonds := 0.0
	var toUserId := 0
	var toNumDiamonds := 0.0
	var amount := 0

	func readData() -> void:
		resultCode = getByte()
		fromUserId = getInt()
		fromNumDiamonds = getDouble()
		toUserId = getInt()
		toNumDiamonds = getDouble()
		amount = getInt()


class MG2RewardResponse extends InPacket:
	var nDiamonds := 0

	func readData() -> void:
		nDiamonds = getInt()


## MG2ResultResponse / MG2ResultGoldResponse: ticket values are int (gem) or double (gold)
class MG2ResultResponse extends InPacket:
	var results: Array = []
	var listPlayersResults: Array = []
	var myExp := 0.0
	var myLevel := 0
	var myWinAmount := 0.0

	func getTicket() -> float:
		return getInt()

	func readData() -> void:
		var n := getByte()
		for i in n:
			results.append(getByte())
		var users := getByte()
		for i in users:
			var r := DataBCPlayer.Result.new()
			r.userId = getInt()
			r.nDiamonds = getTicket()
			r.nDiamondsWin = getTicket()
			r.exp = getDouble()
			r.level = getInt()
			listPlayersResults.append(r)
			if r.userId == UserData.currentUserId:
				myExp = r.exp
				myLevel = r.level
				myWinAmount = r.nDiamondsWin


class MG2ResultGoldResponse extends MG2ResultResponse:
	func getTicket() -> float:
		return getDouble()


class MG2StatusResponse extends InPacket:
	var zoneId := 0
	var status := 0
	var time := 0

	func readData() -> void:
		zoneId = getInt()
		status = getInt()
		time = getInt()


class MG2JoinResponse extends InPacket:
	var userId := 0
	var userName := ""
	var userAvatar := ""
	var nDiamonds := 0
	var gold := 0.0
	var country := 0
	var exp := 0.0
	var level := 0

	func readData() -> void:
		userId = getInt()
		userName = getString()
		userAvatar = getString()
		nDiamonds = getInt()
		gold = getDouble()
		country = getShort()
		exp = getDouble()
		level = getInt()


## the JS ctor clears UserEquip right after reading, so the list is always empty
class MG2EquipmentsResponse extends InPacket:
	var UserEquip: Array = []

	func readData() -> void:
		var n := getByte()
		for i in n:
			var uid := getInt()
			var size := getByte()
			var items := []
			for j in size:
				items.append(getInt())
		UserEquip = []
