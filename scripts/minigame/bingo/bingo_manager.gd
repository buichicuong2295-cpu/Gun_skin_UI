## BingoManager — ported from src/game/mini-game/menu/bingo/BingoManager.js
## Game flow of Bingo between BingoNetworkHandler and BingoScene: user info, bets (auto bet), join / leave queues
## while a result plays, chat, the resume-in-the-middle-of-a-result timing, x2 exp item.
## TODO(GĐ4): InviteFriendToBoardModule (called to a freemode room: subscribeOnAnswerAccept / joinRoom)
## TODO(GĐ6): ResourceDownloader group BINGO
class_name BingoManager
extends RefCounted

const STATUS := BingoNetworkHandler.STATUS

static var _instance: BingoManager = null

var _data: BingoData = null
var _freeModeRoomInfoBeingCall = null
var _queueJoin: Array = []
var _queueLeave: Array = []
var _status = -1
var _canBet := false
var _cmdResult: BingoNetworkHandler.BingoResultResponse = null
var _cmdResultCache: BingoNetworkHandler.BingoResultResponse = null
var _flagInterruptInWaiting := false
var _timeCacheAfterResumed := -1.0
var _betTime := 0.0
var _startTime := -1.0


static func getInstance() -> BingoManager:
	if _instance == null:
		_instance = BingoManager.new()
	return _instance


func _init() -> void:
	_data = BingoData.getInstance()


func _scene() -> BingoScene:
	return BingoScene.instance if is_instance_valid(BingoScene.instance) else null


func goToMinigame() -> void:
	var id: int = MiniGameConstants.MINIGAME_ID.BINGO
	if not MiniGameManager.canJoinMinigame(id):
		MiniGameManager.getInstance().showPopupNotEnoughResource(id)
		return
	BingoNetworkHandler.getInstance().sendBingoEnterRequest()
	_data = BingoData.getInstance()
	LevelInfoNetworkHandler.getInstance().reqLevelInfo()


func getData() -> BingoData:
	return _data


func getStatus():
	return _status


func setStatus(s: int) -> void:
	_status = s


func setCmdResult(cmd) -> void:
	_cmdResult = cmd


func getCmdResult() -> BingoNetworkHandler.BingoResultResponse:
	return _cmdResult if _cmdResult else _cmdResultCache


# ──────────────────────── User info ────────────────────────

func _updateUserInfo() -> void:
	var info := LobbyModule.getInstance().getMyUserInfo()
	_data.updateUserData(info)
	if _scene():
		_scene().updateUserData(info)
		_scene().updateUserGold(float(info.get("gold", 0)))


func _updateGold(gold: float) -> void:
	_data.user.nGold = gold
	if _scene():
		_scene().updateUserGold(gold)


func _updateListBet(listBet: Array) -> void:
	_data.updateListBetAmounts(listBet)
	if _scene():
		_scene().updateListBetAmounts(listBet)


func _updateIndexBetButton(index: int) -> void:
	_data.activeBetButton(index)
	if _scene():
		_scene()._onActiveButtonBet(index)


func _updateListPlayers(listPlayers: Array) -> void:
	_data.updateListPlayers(listPlayers)
	if _scene():
		_scene().updateListPlayers(_data.listPlayers)


# ──────────────────────── Events ────────────────────────

func _onPlayerJoinRoom(playerData: BingoData.Player) -> void:
	if not _data.onPlayerJoinRoom(playerData):
		_pushQueuePlayerJoin(playerData)
		return
	if _scene():
		_scene().updateListPlayers(_data.listPlayers)
	playerSayHi(playerData.userId)
	NotificationLayer.getInstance().notifyJoinRoom(playerData.getDisplayName(), playerData.getAvatar())


func _onUserBet() -> void:
	if not _scene():
		return
	var amount := _data.getCurrentBetAmount(false)
	if _data.user.nGold < amount:
		amount = _data.user.nGold
	if _data.user.nGold <= 0:
		DailyModule.getInstance().showGuiNotEnoughGoldInGame()
		return
	BingoNetworkHandler.getInstance().sendBingoBetRequest(amount)


func _onBetSuccess(amount: float, nGold: float, userId: int, numPlayer: int, isUser: bool) -> void:
	var layer := _scene()
	if not layer:
		return
	if isUser:
		_data.userBetBingo(amount, nGold)
		_updateGold(nGold)
		layer.doActionUserBet(amount, numPlayer)
	else:
		_data.playerBetBingo(userId, amount, nGold)
		layer.doActionPlayerBet(userId, amount)
	layer.updateListPlayers(_data.listPlayers)


## auto bet: bet again after `time` ms (random 500..1200 ms by default)
func checkUserAutoBet(time: float = 0.0) -> void:
	if time <= 0:
		time = randf() * 700 + 500
	var layer := _scene()
	if not layer or not is_instance_valid(layer.guiUser):
		return
	if getStatus() == STATUS.RESULT and _data.user.haveBet():
		return
	if layer.guiUser._isAutoBet:
		layer.get_tree().create_timer(time / 1000.0).timeout.connect(_onUserBet)


func _onShowInteract(playerId: int, hud = null) -> void:
	if not _data:
		return
	var p := _data.getPlayer(playerId)
	if p and _scene():
		_scene()._showInteractMenu(playerId, p.getDisplayName(), p.userAvatar, hud)


func playerSayHi(playerId: int) -> void:
	var i := int(roundf(randf_range(1, 3)))  # Utility.random(1, 3)
	playerChat(playerId, Localization.text("txt_LatCa_welcome_" + str(i)), false)


func userChat(content: String, isEmo: bool) -> void:
	if not _scene():
		return
	_data.userChat(content, isEmo)
	_scene().userChat(content, isEmo)


func playerChat(playerId: int, content: String, isEmo: bool) -> void:
	if content.find(".png") < 0:
		isEmo = false
	if not _scene():
		return
	_data.playerChat(playerId, content, isEmo)
	_scene().playerChat(playerId, content, isEmo)


func playerShowTitle(playerId: int, id: int, level: int) -> void:
	if _scene():
		_scene().playerShowTitle(playerId, id, level)


## a bettor leaving during the result is kept until the next round (queue)
func onPlayerLeaveRoom(playerId: int) -> void:
	var layer := _scene()
	if not layer:
		return
	var playerData := _data.getPlayer(playerId)
	if _status != null and _status == STATUS.RESULT:
		if playerData and playerData.haveBet():
			_pushQueuePlayerLeave(playerId)
			return
	layer.onPlayerLeaveRoom(playerId)
	if playerData:
		NotificationLayer.getInstance().notifyLeaveRoom(playerData.getDisplayName(), playerData.getAvatar())
	_data.onPlayerLeaveRoom(playerId)
	layer.updateListPlayers(_data.listPlayers)
	var menu := layer.getInteractMenu()
	if menu and menu.getId() == playerId:
		layer._hideInteractMenu()


# ──────────────────────── Queues ────────────────────────

func _pushQueuePlayerLeave(playerId: int) -> void:
	for i in _queueJoin.size():
		if _queueJoin[i].userId == playerId:
			_queueJoin.remove_at(i)
			return
	if not _queueLeave.has(playerId):
		_queueLeave.append(playerId)


func _pushQueuePlayerJoin(playerData: BingoData.Player) -> void:
	for p in _queueJoin:
		if p.userId == playerData.userId:
			return
	_queueJoin.append(playerData)


func playerJoinWhenRestartGame() -> void:
	var q := _queueJoin
	_queueJoin = []
	for p in q:
		_onPlayerJoinRoom(p)


func kickPlayerWhenRestartGame() -> void:
	var q := _queueLeave
	_queueLeave = []
	for id in q:
		onPlayerLeaveRoom(id)


func kickFakePlayerWhenRestartGame() -> void:
	for p in _data.getListPlayer().duplicate():
		if p.isFake:
			onPlayerLeaveRoom(p.userId)


# ──────────────────────── Timer ────────────────────────

func updateFlagCanBet(canBet: bool) -> void:
	_canBet = canBet


func getCanBet() -> bool:
	return _canBet


func updateRemainingBetTime(time: float) -> void:
	if not _scene():
		return
	_data.updateRemainingBetTime(time)
	_scene().updateRemainingBetTime(time)


# ──────────────────────── Reset ────────────────────────

func resetGame() -> void:
	if _data.user:
		_data.user.resetBetData()
	for p in _data.listPlayers:
		p.resetBetData()
	setCmdResultCache(null)
	setTimeCacheAfterResumed(-1)
	BingoUtils.resetColors()
	var layer := _scene()
	if not layer:
		return
	_showPendingWinGold(layer)
	layer._reset()
	if layer.guiUser:
		layer.guiUser._newGame()
	for p in layer._listGuiPlayer:
		if p:
			p._newGame()
	BingoNetworkHandler.getInstance().sendBingoReadyRequest(BingoNetworkHandler.READY_RESET)


## late joiner: show every bettor's ticket at once
func setTokenForPlayers(listResult: Array) -> void:
	var layer := _scene()
	if not layer:
		return
	for r in listResult:
		var tokens: Array = r.ticket.getValue()
		var p := layer.getGUIPlayer(r.userId)
		if p:
			p._initListIndex(tokens.size())
			p.fastShowAllNumber(tokens)


# ──────────────────────── Interrupt (app paused / resumed) ────────────────────────

func setFlagInterruptInWaitingStatus(flag: bool) -> void:
	_flagInterruptInWaiting = flag


func getFlagInterruptInWaitingStatus() -> bool:
	return _flagInterruptInWaiting


func setTimeCacheAfterResumed(time: float) -> void:
	_timeCacheAfterResumed = time


func getTimeCachedAfterResumed() -> float:
	return _timeCacheAfterResumed


func getBetTime() -> float:
	return _betTime


func setBetTime(time: float) -> void:
	_betTime = time


## server time (s) the round started; server now when unknown
func getStartTime() -> float:
	return _startTime if _startTime >= 0 else BingoUtils.getServerNowSec()


func setStartTime(time: float) -> void:
	_startTime = time


func getCmdResultCache():
	return _cmdResultCache


func setCmdResultCache(cmd) -> void:
	_cmdResultCache = cmd


func onResumed(timeResume: float) -> void:
	var layer := _scene()
	if not layer:
		return
	var statusCached = layer._statusOnPaused
	if not statusCached:
		return
	if statusCached == STATUS.RESULT:
		setTimeCacheAfterResumed(-1)
	var response := _cmdResult
	if not response:
		return
	if statusCached == STATUS.RESULT:
		timeResume = _clampResumeTimeIfBetting(timeResume, response.nResult)
		if timeResume < getTimeOneGame(response.nResult):
			layer._clearListBingoNumber()
			response.time = timeResume
			layer.stopAllActions()
			layer.doActionUserJoinWhenResulting(response)
		else:
			leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)
			BingoNetworkHandler.getInstance().sendBingoLeaveRequest()
		setTimeCacheAfterResumed(-1)


func onResumedResult(timeResumed: float, response) -> void:
	timeResumed = _clampResumeTimeIfBetting(timeResumed, response.nResult)
	if timeResumed < getTimeOneGame(response.nResult):
		response.time = timeResumed
		if _scene():
			_scene().updateListPlayers(_data.listPlayers)
			_scene().doActionUserJoinWhenResulting(response)
	else:
		leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)
		BingoNetworkHandler.getInstance().sendBingoLeaveRequest()
	setTimeCacheAfterResumed(-1)


func leaveRoom(nextScreen: int) -> void:
	if nextScreen:
		_cmdResultCache = null
		setTimeCacheAfterResumed(-1)
		ScreenMgr.viewScreenById(nextScreen)


## I bet and the server is still in RESULT but the resume lands after the last number: rewind to the last number so
## the replay plays it and the win / lose effect. Otherwise, in [last number, end of round) doActionUserJoinWhenResulting
## takes the "wait" branch (ticket lit, no win effect, gold not added), and past the end the room is left before
## FINISH pays the win (MG5Data.reset loses goldWin).
func _clampResumeTimeIfBetting(timeResume: float, countNums: int) -> float:
	var lastNumberTime: float = BingoScene.TOTAL_TIME_SHOW_NUMBER + maxi(0, countNums - 1) * BingoScene.TIME_EACH_NUMBER
	if timeResume <= lastNumberTime:
		return timeResume
	if not _data.user.haveBet() or getStatus() != STATUS.RESULT:
		return timeResume
	return lastNumberTime


## FINISHED came before my win effect added the gold (resumed near the end of RESULT, the replay cut off):
## still show "+gold" and update the gold label so a win is never left unpaid on screen
func _showPendingWinGold(layer: BingoScene) -> void:
	var result := _cmdResult
	if not result or not _data.isMe(result.myWinId) or not (result.myGoldWin > 0):
		return
	var guiUser = layer.guiUser
	if not is_instance_valid(guiUser):
		return
	var goldAfterWin: float = result.myGold + result.myGoldWin
	# showWin done (_currGold set) or running (_winGoldShown set when called): nothing to do
	if guiUser._currGold >= goldAfterWin or guiUser._winGoldShown >= goldAfterWin:
		return
	guiUser.showWin(0, result.myGoldWin, goldAfterWin)


func getTimeOneGame(countNums: int) -> float:
	return BingoScene.TOTAL_TIME_SHOW_NUMBER + BingoScene.TIME_SHOW_WIN + BingoScene.TIME_EACH_NUMBER * countNums


func useX2ExpItem(result: int, userId: int, expireTime: float) -> void:
	if _scene():
		_scene().useX2ExpItem(result, userId, expireTime)


func deactivateX2ExpItem(userId: int) -> void:
	if _scene():
		_scene().deactivateX2ExpItem(userId)


func getLayer() -> BingoScene:
	return _scene()


# ──────────────────────── Called to a freemode room ────────────────────────

func onInvitationToFreemodeAnswerAccept(roomInfo, _guiInvitation = null) -> void:
	if roomInfo == null or not _data or not _data.getUser():
		return
	_freeModeRoomInfoBeingCall = roomInfo
	if not _data.getUser().haveBet():
		checkBeingCallToFreemodeRoom(true)


func checkBeingCallToFreemodeRoom(willSendLeaveRequest: bool) -> bool:
	if _freeModeRoomInfoBeingCall != null:
		if willSendLeaveRequest:
			BingoNetworkHandler.getInstance().sendBingoLeaveRequest()
		_freeModeRoomInfoBeingCall = null  # TODO(GĐ4): InviteFriendToBoardModule.joinRoom
		return true
	return false


func resetFreeModeRoomInfoBeingCall() -> void:
	_freeModeRoomInfoBeingCall = null
