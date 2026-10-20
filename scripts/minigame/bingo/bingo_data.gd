## BingoData — ported from src/game/mini-game/menu/bingo/data/BingoData.js (+ BingoTicket.js, BingoUserData.js,
## BingoUserDataResult.js as inner classes Ticket / Player / UserResult)
## Room state of Bingo: me, the 8 seats, bet buttons, chat history, gift counters.
class_name BingoData
extends RefCounted

static var _instance: BingoData = null

var user: Player = null
var listPlayers: Array = []
var listBetAmounts: Array = []
var listChatHistory: Array = []
var listIdPlayersWin: Array = []
var betTime := -111.0
var giftCnt := -111
var indexActiveBetButton := -111
var canBet := false
var status = null
var maxGiftCnt := -111
var gemDailyReward := 0.0


static func getInstance() -> BingoData:
	if _instance == null:
		_instance = BingoData.new()
	return _instance


func _init() -> void:
	reset()


func init() -> void:
	user = Player.new()
	for i in BingoConstant.MAX_PLAYERS:
		listPlayers.append(Player.new())
	giftCnt = 0
	listBetAmounts = [1, 3, 5]


func reset() -> void:
	user = null
	listPlayers = []
	listBetAmounts = []
	listChatHistory = []
	listIdPlayersWin = []
	betTime = -111
	giftCnt = -111
	indexActiveBetButton = -111
	canBet = false
	status = null
	maxGiftCnt = -111
	init()


func resetBetData() -> void:
	if user:
		user.resetBetData()
	for p in listPlayers:
		if p:
			p.resetBetData()


# ──────────────────────── Getters ────────────────────────

func getEmptySeatIndex() -> int:
	for i in listPlayers.size():
		if listPlayers[i].userId < 0:
			return i
	return -111


func getListPlayer() -> Array:
	return listPlayers


func getPlayer(playerId: int) -> Player:
	for p in listPlayers:
		if p.userId == playerId:
			return p
	return null


func getUser() -> Player:
	return user


func getCurrentBetAmount(_unused = null) -> float:
	if indexActiveBetButton < 0 or indexActiveBetButton >= listBetAmounts.size():
		return 0.0
	return listBetAmounts[indexActiveBetButton]


func getUserTotalBetAmount() -> float:
	return user.getTotalBetAmount()


func getPlayerTotalBetAmount(playerId: int) -> float:
	var p := getPlayer(playerId)
	return p.getTotalBetAmount() if p else 0.0


func getUserGold() -> float:
	return user.nGold


func getUserWinGold() -> float:
	return user.winGold


func getUserGoldBeforeWin() -> float:
	return user.getNGoldBeforeWin()


func getListWinPlayerIds() -> Array:
	return listIdPlayersWin


func getGiftCnt() -> int:
	return giftCnt


func getGemDailyReward() -> float:
	return gemDailyReward


func getListBetAmounts() -> Array:
	return listBetAmounts


func getUserAvatar(userId: int) -> String:
	if isMe(userId):
		return str(LobbyModule.getInstance().getMyUserInfo().get("avatar", ""))
	var p := getPlayer(userId)
	return p.getAvatar() if p else ""


# ──────────────────────── Setters ────────────────────────

func updateUserData(info: Dictionary) -> void:
	user.userId = int(info.get("userId", -1))
	user.userName = str(info.get("userName", ""))
	user.userAvatar = str(info.get("avatar", ""))
	user.nGold = float(info.get("gold", 0))


func activeBetButton(index: int) -> void:
	indexActiveBetButton = index


func updateUserNumGold(nGold: float) -> void:
	user.nGold = nGold


func updateListBetAmounts(l: Array) -> void:
	listBetAmounts = l


func updateGiftCnt(n: int) -> void:
	giftCnt = n


func updateMaxGiftCnt(n: int) -> void:
	maxGiftCnt = n


## the seat order of the server list; my own entry is skipped
func updateListPlayers(l: Array) -> void:
	for i in l.size():
		if l[i] and l[i].userId != user.userId and i < listPlayers.size():
			listPlayers[i] = l[i]


func updateRemainingBetTime(time: float) -> void:
	betTime = maxf(time, 0)
	if betTime <= 0:
		canBet = false


func updateFlagCanBet(v: bool) -> void:
	canBet = v


## results: winners' ids, everyone's new gold (JS also copies a missing "winGold" field: undefined -> 0 here)
func updateBetResults(results: Array) -> void:
	listIdPlayersWin = []
	for r in results:
		if r.isWin:
			listIdPlayersWin.append(r.userId)
		if isMe(r.userId):
			user.nGold = r.nGold
			user.winGold = 0
		else:
			var p := getPlayer(r.userId)
			if p:
				p.nGold = r.nGold
				p.winGold = 0


func updatePlayerGold(id: int, gold: float) -> void:
	var p := getPlayer(id)
	if p:
		p.nGold = gold


func userBetBingo(amount: float, nGold: float) -> void:
	user.bet(amount, nGold)


func playerBetBingo(playerId: int, amount: float, nGold: float) -> void:
	var p := getPlayer(playerId)
	if p:
		p.bet(amount, nGold)


func onPlayerJoinRoom(playerData: Player) -> bool:
	var seat := getEmptySeatIndex()
	if seat < 0 or seat >= listPlayers.size():
		return false
	listPlayers[seat] = playerData
	return true


func onPlayerLeaveRoom(playerId: int) -> void:
	var p := getPlayer(playerId)
	if p:
		p.reset()


func userChat(content: String, isEmo: bool) -> void:
	if isEmo:
		return
	listChatHistory.append(user.getDisplayName() + ": " + content)
	if listChatHistory.size() > BingoConstant.MAX_CHAT_HISTORY:
		listChatHistory.pop_front()


## (the JS caps the players' lines with a missing constant: never trimmed)
func playerChat(playerId: int, content: String, isEmo: bool) -> void:
	if isEmo:
		return
	var p := getPlayer(playerId)
	if p:
		listChatHistory.append(p.getDisplayName() + ": " + content)


func isMe(id: int) -> bool:
	return user != null and user.userId == id


func canSendGift() -> bool:
	return giftCnt < maxGiftCnt


## BingoTicket: 3 numbers (shuffled on set) and which of them were called
class Ticket extends RefCounted:
	var value: Array = [0, 0, 0]
	var status: Array = [false, false, false]

	func reset() -> void:
		value = [0, 0, 0]
		status = [false, false, false]

	func setValue(v: Array) -> void:
		value = v
		BingoUtils.sortListNumberBingo(value)

	func setStatus(s: Array) -> void:
		status = s

	func getValue() -> Array:
		return value

	func getStatus() -> Array:
		return status

	func isBingo() -> bool:
		for s in status:
			if not s:
				return false
		return true

	func isWaitingBingo() -> bool:
		var count := 0
		for s in status:
			if s:
				count += 1
		return count == 2

	func detect(number: int) -> bool:
		for i in value.size():
			if value[i] == number:
				status[i] = true
				return true
		return false


## BingoUserData: a seat (or me)
class Player extends RefCounted:
	var userId := -1
	var userName := ""
	var userAvatar := ""
	var country := 0
	var nGold := 0.0
	var winGold := 0.0
	var nGoldBeforeWin := 0.0
	var currentBet := 0.0
	var exp := 0.0
	var level := 0
	var isBet := false
	var isFake := false
	var equips: Array = []
	var ticket: Ticket = Ticket.new()

	func reset() -> void:
		userId = -1
		userName = ""
		userAvatar = ""
		country = 0
		nGold = 0
		winGold = 0
		nGoldBeforeWin = 0
		currentBet = 0
		exp = 0
		level = 0
		isBet = false
		isFake = false
		equips = []
		ticket = Ticket.new()

	func setNGold(v: float) -> void:
		if v >= 0:
			nGold = v

	func setTicket(t: Ticket) -> void:
		ticket = t

	func setLevel(l: int) -> void:
		level = l

	func getTicket() -> Ticket:
		return ticket

	func getDisplayName() -> String:
		return userName if userName != "" else str(userId)

	func bet(amount: float, gold: float) -> void:
		if amount < 0 or gold < 0:
			return
		nGold = gold
		currentBet += amount
		isBet = true

	func getTotalBetAmount() -> float:
		return currentBet

	func getNGoldBeforeWin() -> float:
		return nGoldBeforeWin

	func resetBetData() -> void:
		isBet = false
		currentBet = 0
		winGold = 0
		nGoldBeforeWin = nGold
		ticket.reset()

	func getAvatar() -> String:
		return userAvatar

	func getCountry() -> int:
		return country

	func getExp() -> float:
		return exp

	func getLevel() -> int:
		return level

	func haveBet() -> bool:
		return isBet

	func detectNumber(number: int) -> bool:
		return ticket.detect(number)

	func isBingo() -> bool:
		return ticket.isBingo()

	func isWaitingBingo() -> bool:
		return ticket.isWaitingBingo()


## BingoDataUserResult (+ the ticket read with it)
class UserResult extends RefCounted:
	var userId := 0
	var nGold := 0.0
	var nGoldWin := 0.0
	var exp := 0.0
	var level := 0
	var isWin := false
	var ticket: Ticket = null
