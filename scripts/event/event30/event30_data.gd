## Event30Data — ported from src/game/event/event30/data/Event30Data.js (+ Event30MapData, Event30ModeData,
## Event30ExchangeGiftData from Event30MapData.js / Event30ModeData.js; Event30GrandPrizeData / Event30MilestoneData
## are EventGrandPrizeData / EventMilestoneData: they add nothing but the protobuf readers)
class_name Event30Data
extends EventRankingData

var _isRanking := false
var _hasRankingReward := false
var _currentMode: int = 0
var _map: MapData = null
var _modes: Array = []  # ModeData[]
var _grandPrize: EventGrandPrizeData = null
var _minUserRanking: int = 0


func _init() -> void:
	_reset()


func clearLogin() -> void:
	super()
	_reset()


func _reset() -> void:
	setEnabled(false)
	_modes = []
	_users = []
	_currentMode = 0
	_map = null
	_grandPrize = null
	_rankIndexCache = 0


func isAvailable() -> bool:
	return isEnabled() and (getTimeLeft() > 0 or isRanking())


func setIsRanking(isRanking: bool) -> void: _isRanking = isRanking
func isRanking() -> bool: return _isRanking
func setHasRankingReward(hasReward: bool) -> void: _hasRankingReward = hasReward
func hasRankingReward() -> bool: return _hasRankingReward
func setCurrentMode(mode: int) -> void: _currentMode = mode
func getCurrentMode() -> int: return _currentMode
func setMinUserRanking(num: int) -> void: _minUserRanking = num
func getMinUserRanking() -> int: return _minUserRanking
func setMap(map: MapData) -> void: _map = map
func getMap() -> MapData: return _map
func setGrandPrize(grandPrize: EventGrandPrizeData) -> void: _grandPrize = grandPrize
func getGrandPrize() -> EventGrandPrizeData: return _grandPrize
func setModes(modes: Array) -> void: _modes = modes
func getModes() -> Array: return _modes


func setUsersRanking(users: Array) -> void:
	_users = users
	_users.sort_custom(func(a, b): return b.compareTo(a) < 0)
	updateRankStatus()


func getUsersRanking() -> Array: return _users


func hasRanking() -> bool:
	return _users.size() > 0


func hasReddot() -> bool:
	if _isRanking:
		return false  # JS returns this._hasReward, which Event30Data never sets (undefined)
	if not _modes.is_empty() and _modes[0]:
		return _token >= _modes[0].getCost()
	return _token > 0


func getCurrentCost() -> float:
	var currentModeData := getCurrentModeData()
	return currentModeData.getCost() if currentModeData else 1.0


func getCurrentModeData() -> ModeData:
	return getMode(_currentMode)


func getMode(modeId: int) -> ModeData:
	for mode in _modes:
		if mode and mode.getID() == modeId:
			return mode
	return null


func hasItem(_id: int = 0) -> bool:
	return false


func earnToken(amount: float) -> void:
	super(amount)
	var popup = Event30Manager.getInstance().getPopup()
	if popup:
		popup.setToken(_token)


func getRankKey() -> String:
	return "Event30_Ranking_Index_"


## EventGiftData[] earned by score, on a copy of the grand prize
func getMilestoneEarnGift(score: float) -> Array:
	var cloneData := EventGrandPrizeData.clone(_grandPrize)
	return cloneData.earnScore(score) if cloneData else []


func addMilestoneScore(score: float) -> void:
	_grandPrize.addScore(score)


# ──────────────────────── Event30MapData ────────────────────────

class MapData extends RefCounted:
	var nRow: int = 1
	var nCol: int = 1

	func getNRow() -> int: return nRow
	func getNCol() -> int: return nCol
	func setNRow(v: int) -> void: nRow = v
	func setNCol(v: int) -> void: nCol = v

	## ica.proto.event30.MapInfo {nRow, nColumn}
	static func createFromProtobuf(pb: Dictionary) -> MapData:
		var mapData := MapData.new()
		mapData.setNRow(int(pb.get("nRow", 0)))
		mapData.setNCol(int(pb.get("nColumn", 0)))
		return mapData


# ──────────────────────── Event30ExchangeGiftData ────────────────────────

class ExchangeGiftData extends RefCounted:
	var _id: int = 0
	var _tokens: Array = []  # ItemGiftData[]
	var _rewards: Array = []  # ItemGiftData[]

	func setID(id: int) -> void: _id = id
	func getID() -> int: return _id
	func setTokens(tokens: Array) -> void: _tokens = tokens
	func getTokens() -> Array: return _tokens
	func setRewards(rewards: Array) -> void: _rewards = rewards
	func getRewards() -> Array: return _rewards

	func getTokenIds() -> Array:
		var ids := []
		for token in _tokens:
			if token:
				ids.append(token.getID())
		return ids

	func getTokenAmount() -> float:
		var amount := 0.0
		for token in _tokens:
			if token:
				amount += token.getAmount()
		return amount

	## ica.proto.event30.ExchangeGiftInfo {id, tokens, rewards}
	static func createFromProtobuf(pb: Dictionary) -> ExchangeGiftData:
		var data := ExchangeGiftData.new()
		data.setID(int(pb.get("id", 0)))
		data.setTokens(ItemGiftData.createFromDataGifts(pb.get("tokens", [])))
		data.setRewards(ItemGiftData.createFromDataGifts(pb.get("rewards", [])))
		return data


# ──────────────────────── Event30ModeData ────────────────────────

class ModeData extends RefCounted:
	var _id: int = 0
	var _cost: float = 0
	var _exchangeGifts: Array = []  # ExchangeGiftData[]

	func setID(id: int) -> void: _id = id
	func getID() -> int: return _id
	func setCost(cost: float) -> void: _cost = cost
	func getCost() -> float: return _cost
	func setExchangeGifts(array: Array) -> void: _exchangeGifts = array
	func getExchangeGifts() -> Array: return _exchangeGifts

	func _filterByTokens(ids: Array) -> Array:
		return _exchangeGifts.filter(func(gifts):
			if not gifts:
				return false
			var tokens: Array = gifts.getTokenIds()
			for id in ids:
				if tokens.has(id):
					return true
			return false)

	func getNormalExchangeGifts() -> Array:
		return _filterByTokens(Event30Utils.getNormalTokenIds())

	func getSpecialExchangeGifts() -> Array:
		return _filterByTokens(Event30Utils.getSpecialTokenIds())

	func getExchangeGiftById(exchangeGiftId: int) -> ExchangeGiftData:
		for exchangeGift in _exchangeGifts:
			if exchangeGift and exchangeGift.getID() == exchangeGiftId:
				return exchangeGift
		return null

	## ica.proto.event30.ModeInfo {id, cost, gifts}
	static func createFromProtobuf(pb: Dictionary) -> ModeData:
		var modeData := ModeData.new()
		modeData.setID(int(pb.get("id", 0)))
		modeData.setCost(float(pb.get("cost", 0)))
		var exchangeGifts := []
		for g in pb.get("gifts", []):
			exchangeGifts.append(ExchangeGiftData.createFromProtobuf(g))
		modeData.setExchangeGifts(exchangeGifts)
		return modeData

	static func createFromProtobufArray(arr: Array) -> Array:
		var out := []
		for pb in arr:
			out.append(createFromProtobuf(pb))
		return out
