## DataLatCa — ported from src/game/mini-game/menu/LatCa/logic/ (LatCaConstants.js, LatCaUtils.js, DataLatCaPlayer.js,
## DataLatCaPlayerResult.js, DataLatCaModule.js). Lật Cá ("bi-a lật số", MINIGAME3, always gold mode).
## DataLatCa.getInstance() is DataLatCaModule; DataLatCa.Player / Result are the player classes.
class_name DataLatCa
extends RefCounted

## LatCa_MODE
const MODE := {GOLD = 1, GEM = 2}
const MAX_CHAT_IN_HISTORY := 5
const N_PLAYERS := 8

static var _instance: DataLatCa = null

var user: Player = null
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
var goldActiveBetButton := -111.0
var flagCanBet := false
var gemDailyReward := -111.0
var _maxIdelTime := -111.0
var _popupIdleTime := -111.0
var maxGiftCnt := -111
var mode: int = MODE.GEM


static func getInstance() -> DataLatCa:
	if _instance == null:
		_instance = DataLatCa.new()
	return _instance


# ──────────────────────── LatCaUtils ────────────────────────

static func getIconNameByMode(m: int) -> String:
	return "common_gold.png" if m == MODE.GOLD else "common_diamond.png"


static func getIconNameInteractByMode(m: int) -> String:
	return "common_small_ring.png" if m == MODE.GOLD else "common_diamond.png"


static func getGiftNameByMode(m: int) -> String:
	return Localization.text("txt_item_ring" if m == MODE.GOLD else "txt_item_gem")


static func reloadTextureByMode(image: Control, m: int) -> void:
	if image:
		BCUtils.reloadTextureByIcon(image, getIconNameByMode(m))


# ──────────────────────── DataLatCaModule ────────────────────────

func _init() -> void:
	reset()
	mode = MODE.GEM


func init() -> void:
	user = Player.new()
	for i in N_PLAYERS:
		if i < listPlayers.size():
			listPlayers[i] = Player.new()
		else:
			listPlayers.append(Player.new())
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
	goldActiveBetButton = -111
	flagCanBet = false
	gemDailyReward = -111
	_maxIdelTime = -111
	_popupIdleTime = -111
	maxGiftCnt = -111
	init()
	_maxIdelTime = 120  # cheat()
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


func getPlayer(playerId: int) -> Player:
	for p in listPlayers:
		if p.userId == playerId:
			return p
	return null


## getCurrentBetAmount(flag): the remembered "last bet" of button 2 wins unless flag
func getCurrentBetAmount(flag: bool = false) -> float:
	if not flag and goldActiveBetButton > 0:
		return goldActiveBetButton
	if indexActiveBetButton < 0 or indexActiveBetButton >= listBetAmounts.size():
		return 0
	return listBetAmounts[indexActiveBetButton]


func getUserTotalBetAmount() -> float: return user.getTotalBetAmount()
func getUserDiamonds() -> float: return user.nDiamonds
func getUserDiamondsBeforeWin() -> float: return user.getDiamondsBeforeWin()
func getIdelTime() -> float: return _idelTime
func getMaxIdelTime() -> float: return _maxIdelTime
func getGiftCnt() -> int: return giftCnt
func getPopupIdleTime() -> float: return _popupIdleTime
func getGemDailyReward() -> float: return gemDailyReward


func updateUserData(info: Dictionary) -> void:
	user.userId = int(info.get("userId", -1))
	user.userName = info.get("userName", "")
	user.userAvatar = info.get("avatar", "")
	user.nGold = info.get("gold", 0)


func activeBetButton(index: int, gold: float) -> void:
	indexActiveBetButton = index
	goldActiveBetButton = gold


func updateUserNumDiamonds(n: float) -> void:
	user.nDiamonds = n


func updateListBetAmounts(l: Array) -> void:
	listBetAmounts = l


func updateGiftCnt(n: int) -> void:
	giftCnt = n


func updateMaxGiftCnt(n: int) -> void:
	maxGiftCnt = n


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


func setGemDailyReward(v: float) -> void:
	gemDailyReward = v


func userBetLatCa(amount: float, _nGold: float) -> void:
	user.bet(amount)


func playerBetLatCa(playerId: int, amount: float, nGold: float) -> void:
	var p := getPlayer(playerId)
	if p:
		p.bet(amount, nGold)


func onPlayerJoinRoom(playerData: Player) -> void:
	# the server may send JOIN for someone already in the ENTER list (joined while I entered): update that seat
	for i in listPlayers.size():
		var old = listPlayers[i]
		if old and old.userId == playerData.userId:
			playerData.setIsBet(old.isBet())
			listPlayers[i] = playerData
			playerData.nDiamondsBeforeWin = playerData.nDiamonds
			return
	var seat := getEmptySeatIndex()
	if seat < 0 or seat >= listPlayers.size():
		return
	listPlayers[seat] = playerData
	playerData.nDiamondsBeforeWin = playerData.nDiamonds


func onPlayerLeaveRoom(playerId: int) -> void:
	var p := getPlayer(playerId)
	if p:
		p.reset()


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


func isIdelTooLong() -> bool:
	return getIdelTime() >= getMaxIdelTime()


func canSendGift() -> bool:
	return giftCnt < maxGiftCnt


func setMode(m: int) -> void:
	mode = m


func getMode() -> int:
	return mode


func getUserIds() -> Array:
	return listPlayers.filter(func(p): return p.userId > 0).map(func(p): return p.userId)


## DataLatCaPlayer.js — the JS mixes nGold (set on join / enter) and nDiamonds (reset / bet); both are kept
class Player extends RefCounted:
	var userId := -1
	var userName := ""
	var userAvatar := ""
	var nGold := 0.0
	var nDiamonds := 0.0
	var winGold := 0.0
	var winDiamonds := 0.0
	var nGoldBeforeWin := 0.0
	var nDiamondsBeforeWin := 0.0
	var currentBet := 0.0
	var country := 0
	var exp := 0.0
	var level := 0
	var _isBet := false

	## reset(): clears the seat (the JS resets nDiamonds, not nGold)
	func reset() -> void:
		userId = -1
		userName = ""
		userAvatar = ""
		nDiamonds = 0
		winDiamonds = 0
		nDiamondsBeforeWin = 0
		currentBet = 0
		country = 0
		exp = 0
		level = 0
		_isBet = false

	func setNDiamonds(v: float) -> void:
		if v >= 0:
			nDiamonds = v

	func getDisplayName() -> String:
		return userName if userName != "" else str(userId)

	func bet(amount: float, diamonds: float = 0.0) -> void:
		nDiamonds = diamonds
		currentBet += amount
		_isBet = true

	func getTotalBetAmount() -> float: return currentBet
	func getDiamondsBeforeWin() -> float: return nDiamondsBeforeWin

	func resetBetData() -> void:
		currentBet = 0
		winDiamonds = 0
		nDiamondsBeforeWin = nDiamonds
		_isBet = false

	func getAvatar() -> String: return userAvatar
	func getCountry() -> int: return country
	func getExp() -> float: return exp
	func getLevel() -> int: return level
	func isBet() -> bool: return _isBet
	func getUserId() -> int: return userId
	func setIsBet(v: bool) -> void: _isBet = v


## DataLatCaPlayerResult.js: card = the number (fish) of the player's ball, -1 = no bet
class Result extends RefCounted:
	var userId := 0
	var card := 0
	var exp := 0.0
	var level := 0

	func _init(u: int = 0, c: int = 0, e: float = 0.0, l: int = 0) -> void:
		userId = u
		card = c
		exp = e
		level = l
