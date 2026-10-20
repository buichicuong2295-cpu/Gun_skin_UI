## DataBCModule — ported from src/game/mini-game/menu/baucua/logic/DataBCModule.js
## Room state of Bầu Cua: me + 8 seats, bet buttons, results, chat history, idle time, gifts.
class_name DataBCModule
extends RefCounted

const BC_MODE := BCUtils.BC_MODE
const MAX_CHAT_IN_HISTORY := 5
const N_PLAYERS := 8  # BCModule.N_PLAYERS

static var _instance: DataBCModule = null

var user: DataBCPlayer = null
var listPlayers: Array = []
var listResults: Array = []
var listBetAmounts: Array = []
var listChatHistory: Array = []
var listIdPlayersWin: Array = []
var betTime := -111.0
var giftCnt := -111
var _idelTime := -111.0
var resultType := -111
var indexActiveBetButton := -111
var flagCanBet := false
var gemDailyReward := -111.0
var _maxIdelTime := -111.0
var _popupIdleTime := -111.0
var maxGiftCnt := -111
var mode: int = BC_MODE.GEM


static func getInstance() -> DataBCModule:
	if _instance == null:
		_instance = DataBCModule.new()
	return _instance


func _init() -> void:
	reset()
	mode = BC_MODE.GEM


func init() -> void:
	user = DataBCPlayer.new()
	for i in N_PLAYERS:
		if i < listPlayers.size():
			listPlayers[i] = DataBCPlayer.new()
		else:
			listPlayers.append(DataBCPlayer.new())
	giftCnt = 0
	listResults = [-111, -111, -111]
	listBetAmounts = [1, 3, 5]
	_idelTime = 0


func reset() -> void:
	user = null
	listPlayers = []
	listResults = []
	listBetAmounts = []
	listChatHistory = []
	listIdPlayersWin = []
	betTime = -111
	giftCnt = -111
	_idelTime = -111
	resultType = -111
	indexActiveBetButton = -111
	flagCanBet = false
	gemDailyReward = -111
	_maxIdelTime = -111
	_popupIdleTime = -111
	maxGiftCnt = -111
	init()
	cheat()


func cheat() -> void:
	_maxIdelTime = 120
	_popupIdleTime = 20


func resetBetData() -> void:
	if user:
		user.resetBetData()
	for p in listPlayers:
		if p:
			p.resetBetData()


func resetIdelTime() -> void:
	_idelTime = 0


func getEmptySeatIndex() -> int:
	for i in listPlayers.size():
		if listPlayers[i].userId < 0:
			return i
	return -111


func getPlayer(playerId: int) -> DataBCPlayer:
	for p in listPlayers:
		if p.userId == playerId:
			return p
	return null


func getMostWinPlayerId() -> int:
	var mostGems := user.nDiamonds - user.nDiamondsBeforeWin
	var id := user.userId
	for p in listPlayers:
		if p and p.userId > 0:
			var nGems: float = p.nDiamonds - p.nDiamondsBeforeWin
			if nGems > mostGems:
				mostGems = nGems
				id = p.userId
	return id if mostGems > 0 else -1


func getCurrentBetAmount() -> float:
	if indexActiveBetButton < 0 or indexActiveBetButton >= listBetAmounts.size():
		return 0
	return listBetAmounts[indexActiveBetButton]


func getUserBetAmountForCard(cardType: int) -> float:
	return user.getBetAmountForCard(cardType)


func getPlayerBetAmountForCard(playerId: int, cardType: int) -> float:
	var p := getPlayer(playerId)
	return p.getBetAmountForCard(cardType) if p else 0.0


func getUserDiamonds() -> float: return user.nDiamonds
func getUserWinDiamonds() -> float: return user.winDiamonds
func getUserTotalBetDiamonds() -> float: return user.getTotalBetDiamonds()
func getUserDiamondsBeforeWin() -> float: return user.getDiamondsBeforeWin()
func getListWinPlayerIds() -> Array: return listIdPlayersWin
func getIdelTime() -> float: return _idelTime
func getMaxIdelTime() -> float: return _maxIdelTime
func getGiftCnt() -> int: return giftCnt
func getPopupIdleTime() -> float: return _popupIdleTime
func getGemDailyReward() -> float: return gemDailyReward


## updateUserData(game.userData): gem mode plays with tickets, gold mode with gold
func updateUserData(userInfo: Dictionary) -> void:
	user.userId = int(userInfo.get("userId", -1))
	user.userName = userInfo.get("userName", "")
	user.userAvatar = userInfo.get("avatar", "")
	user.nDiamonds = userInfo.get("ticket", 0) if mode == BC_MODE.GEM else userInfo.get("gold", 0)


func activeBetButton(index: int) -> void:
	indexActiveBetButton = index


func updateUserNumDiamonds(n: float) -> void:
	user.nDiamonds = n


func updateListBetAmounts(l: Array) -> void:
	listBetAmounts = l


func updateGiftCnt(n: int) -> void:
	giftCnt = n


func updateMaxGiftCnt(n: int) -> void:
	maxGiftCnt = n


## seats keep their index; my own entry is skipped
func updateListPlayers(l: Array) -> void:
	for i in l.size():
		if i < listPlayers.size() and l[i] and l[i].userId != user.userId:
			listPlayers[i] = l[i]


func updateRemainingBetTime(time: float) -> void:
	betTime = maxf(time, 0)
	if betTime <= 0:
		flagCanBet = false


func updateFlagCanBet(canBet: bool) -> void:
	flagCanBet = canBet


func updateListResults(l: Array) -> void:
	listResults = preprocessListResults(l)
	resultType = computeResultType(listResults)


func updateBetResults(listPlayersResults: Array) -> void:
	listIdPlayersWin = []
	for r in listPlayersResults:
		if r.nDiamondsWin > 0:
			listIdPlayersWin.append(r.userId)
		if isMe(r.userId):
			user.nDiamondsBeforeWin = user.nDiamonds
			user.nDiamonds = r.nDiamonds
			user.winDiamonds = r.nDiamondsWin
		else:
			var p := getPlayer(r.userId)
			if p:
				p.nDiamondsBeforeWin = p.nDiamonds
				p.nDiamonds = r.nDiamonds
				p.winDiamonds = r.nDiamondsWin


func updatePlayerDiamonds(id: int, diamond: float) -> void:
	var p := getPlayer(id)
	if p:
		p.nDiamonds = diamond


func setIdelTime(v: float) -> void: _idelTime = v
func setMaxIdelTime(v: float) -> void: _maxIdelTime = v
func addIdelTime(v: float) -> void: _idelTime += v
func setPopupIdleTime(v: float) -> void: _popupIdleTime = v
func setGemDailyReward(v: float) -> void: gemDailyReward = v


func userBet(choose: int, amount: float, _nDiamonds: float) -> void:
	user.bet(choose, amount)


func playerBet(playerId: int, choose: int, amount: float, nDiamonds: float) -> void:
	var p := getPlayer(playerId)
	if p:
		p.bet(choose, amount, nDiamonds)


func onPlayerJoinRoom(playerData: DataBCPlayer) -> void:
	var seat := getEmptySeatIndex()
	if seat < 0 or seat >= listPlayers.size():
		return
	listPlayers[seat] = playerData
	playerData.nDiamondsBeforeWin = playerData.nDiamonds


func onPlayerLeaveRoom(playerId: int) -> void:
	var p := getPlayer(playerId)
	if p:
		p.reset()


func userResetBet(nDiamonds: float) -> void:
	if user:
		user.resetBetData()
		user.setNDiamonds(nDiamonds)


func playerResetBet(playerId: int, nDiamonds: float) -> void:
	var p := getPlayer(playerId)
	if p:
		p.resetBetData()
		p.setNDiamonds(nDiamonds)


func userChat(content: String, isEmo: bool) -> void:
	if isEmo:
		return
	listChatHistory.append(user.getDisplayName() + ": " + content)
	if listChatHistory.size() > MAX_CHAT_IN_HISTORY:
		listChatHistory.pop_front()


func playerChat(playerId: int, content: String, isEmo: bool) -> void:
	if isEmo:
		return
	var p := getPlayer(playerId)
	if p:
		listChatHistory.append(p.getDisplayName() + ": " + content)
		if listChatHistory.size() > MAX_CHAT_IN_HISTORY:
			listChatHistory.pop_front()


func isMe(id: int) -> bool:
	return user.userId == id


## [1, 0, 2, 0, 0, 0] (count per card) -> [0, 2, 2] (which card each ball shows), sorted, pair last
func preprocessListResults(l: Array) -> Array:
	var out := []
	for i in l.size():
		for j in int(l[i]):
			out.append(i)
	return sortListResult(out)


func sortListResult(l: Array) -> Array:
	if l.size() != 3:
		return []
	l.sort()
	if l[0] != l[1] and l[1] == l[2]:
		l.reverse()
	return l


## 3 = x3, 2 = x2, 1 = x1
func computeResultType(l: Array) -> int:
	if l.size() != 3:
		return -111
	if l[0] == l[1] and l[0] == l[2]:
		return 3
	if l[0] == l[1] or l[0] == l[2] or l[1] == l[2]:
		return 2
	return 1


func isUserLoseAll() -> bool:
	if user.doesntBet():
		return false
	for r in listResults:
		if user.haveBet(r):
			return false
	return true


func isUserWinAll() -> bool:
	return user.isWinAll(listResults)


func isUserWinDoubleLose() -> bool:
	return user.isWinDoubleLose(listResults)


func isIdelTooLong() -> bool:
	return getIdelTime() >= getMaxIdelTime()


func canSendGift() -> bool:
	return giftCnt < maxGiftCnt


func setMode(m: int) -> void:
	mode = m


func getMode() -> int:
	return mode
