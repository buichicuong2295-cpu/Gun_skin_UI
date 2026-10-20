## DataBCPlayer — ported from src/game/mini-game/menu/baucua/logic/DataBCPlayer.js (+ DataBCPlayerResult.js)
## One seat of Bầu Cua: bets on the 6 cards (nai, bầu, gà, cá, cua, tôm), gems / gold ("diamonds").
class_name DataBCPlayer
extends RefCounted

var userId := -1
var userName := ""
var userAvatar := ""
var nDiamonds := 0.0
var country := 0
var winDiamonds := 0.0
var nDiamondsBeforeWin := 0.0
var listCurrentBets: Array = [0, 0, 0, 0, 0, 0]
var exp := 0.0
var level := 0


func _init() -> void:
	reset()


func reset() -> void:
	userId = -1
	userName = ""
	userAvatar = ""
	nDiamonds = 0
	country = 0
	winDiamonds = 0
	nDiamondsBeforeWin = 0
	listCurrentBets = [0, 0, 0, 0, 0, 0]
	exp = 0
	level = 0


func setNDiamonds(value: float) -> void:
	if value >= 0:
		nDiamonds = value


func getDisplayName() -> String:
	return userName if userName != "" else str(userId)


## bet(choose, amount, nDiamonds): JS DataBCModule.userBet passes no nDiamonds (undefined) and the module sets the
## real value right after, so the "my bet" path keeps nDiamonds unchanged here
func bet(choose: int, amount: float, diamonds = null) -> void:
	if choose < 0 or choose >= listCurrentBets.size() or amount < 0 or (diamonds != null and diamonds < 0):
		return
	listCurrentBets[choose] += amount
	if diamonds != null:
		nDiamonds = diamonds


func getBetAmountForCard(cardType: int) -> float:
	if cardType < 0 or cardType >= listCurrentBets.size():
		return 0
	return listCurrentBets[cardType]


func getTotalBetDiamonds() -> float:
	var s := 0.0
	for v in listCurrentBets:
		s += v
	return s


func getDiamondsBeforeWin() -> float:
	return nDiamondsBeforeWin


func resetBetData() -> void:
	listCurrentBets = [0, 0, 0, 0, 0, 0]
	winDiamonds = 0
	nDiamondsBeforeWin = nDiamonds


func doesntBet() -> bool:
	for v in listCurrentBets:
		if v > 0:
			return false
	return true


func haveBet(card: int) -> bool:
	if card >= 0 and card < listCurrentBets.size() and listCurrentBets[card]:
		return listCurrentBets[card] > 0
	return false


func isWinAll(listResults: Array) -> bool:
	if doesntBet():
		return false
	for i in listCurrentBets.size():
		if listCurrentBets[i] > 0 and not listResults.has(i):
			return false
	return true


func isWinDoubleLose(listResults: Array) -> bool:
	if doesntBet():
		return false
	var win := 0.0
	var lose := 0.0
	for i in listCurrentBets.size():
		if listResults.has(i):
			win += listCurrentBets[i]
		else:
			lose += listCurrentBets[i]
	return win >= lose * 2


func isBet() -> bool:
	return not doesntBet()


func getAvatar() -> String: return userAvatar
func getCountry() -> int: return country
func getExp() -> float: return exp
func getLevel() -> int: return level


## DataBCPlayer.createFromProtoObj(Minigame02PlayerProfile)
static func createFromProtoObj(obj: Dictionary) -> DataBCPlayer:
	var res := DataBCPlayer.new()
	res.userId = int(obj.get("userId", 0))
	res.userName = obj.get("userName", "")
	res.userAvatar = obj.get("avatar", "")
	res.nDiamonds = float(obj.get("currency", 0))
	res.country = int(obj.get("avatarCountry", 0))
	res.exp = float(obj.get("exp", 0))
	res.level = int(obj.get("level", 0))
	return res


## DataBCPlayerResult.js
class Result extends RefCounted:
	var userId := 0
	var nDiamonds := 0.0
	var nDiamondsWin := 0.0
	var exp := 0.0
	var level := 0
