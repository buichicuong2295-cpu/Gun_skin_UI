## Event37Data — ported from src/game/event/event37/data/Event37Data.js (+ EventRankingStatusBehavior via
## EventRankingData), Event37GiftData.js (inner GiftData) and Event37Const.js (BUILDING_IMAGES, GRAND_GROUP).
## Event28's train trip with a journey from the server: the price of every turn (prices), the turn count, stages
## with a landmark, the grand prize options A..D that can be changed until the grand stage is claimed, a free reset.
## Item maps (JS Map<itemId, amount>) are insertion-ordered Dictionaries.
class_name Event37Data
extends EventRankingData

const TURN_TYPE := {ONCE = 0, ALL = 1}  # ica.proto.event37.TurnType
const GRAND_GROUP := 5  # EVENT37_GRAND_GROUP: the grand prize stage (G5)
const TRAIN_DIRECTION := Event28Data.TRAIN_DIRECTION
const BUILDING_IMAGES := Event28Data.BUILDING_IMAGES  # Event37BuildingConfigs (the Event28 landmarks)

var _grandPrizeOptions: Array = []  # GiftData[]
var _tokenPerTurn: float = 0  # the next turn's price (ResponseInfo / prices[turn]); 0 = the journey is over
var _isRanking := false
var _hasReward := false
var _minUserRanking: int = 0
var _grandPrizeIndex := -1
var _grandPrize: GiftData = null
var _grandOption: int = 1  # the grand prize option chosen, 1..4 = A..D
var _lastStage: int = -1  # the stage of the last turn, -1 = none yet
var _turn: int = 0  # turns played in the journey
var _prices: Array = []  # the price of each turn L1..LN
var _gifts: Array = []  # GiftData[]


func clearLogin() -> void:
	super()
	_reset()


func _reset() -> void:
	setEnabled(false)
	_tokenPerTurn = 0
	_isRanking = false
	_hasReward = false
	_minUserRanking = 0
	_grandPrizeIndex = -1
	_grandPrize = null
	_grandOption = 1
	_lastStage = -1
	_turn = 0
	_prices = []
	_gifts = []
	_users = []


func setGrandPrizeOptions(options: Array) -> void: _grandPrizeOptions = options
func getGrandPrizeOptions() -> Array: return _grandPrizeOptions
func setTokenPerTurn(v: float) -> void: _tokenPerTurn = v
func getTokenPerTurn() -> float: return _tokenPerTurn


## quick play: turns from the next one until the tokens or the journey run out. An estimate without the refunded
## tokens (the server spends them at once, so it may go further) -> {count, cost}
func getQuickPlayInfo() -> Dictionary:
	var count := 0
	var cost := 0.0
	for i in range(_turn, _prices.size()):
		if cost + _prices[i] > _token:
			break
		cost += _prices[i]
		count += 1
	return {"count": count, "cost": cost}


func setIsRanking(v: bool) -> void: _isRanking = v
func isRanking() -> bool: return _isRanking
func setHasReward(v: bool) -> void: _hasReward = v
func hasReward() -> bool: return _hasReward
func setMinUserRanking(v: int) -> void: _minUserRanking = v
func getMinUserRanking() -> int: return _minUserRanking


func setGifts(gifts: Array) -> void:
	_gifts = gifts
	_grandPrizeIndex = -1
	for i in _gifts.size():
		if _gifts[i].isGrandGift():
			_grandPrizeIndex = i
			break
	_grandPrize = _gifts[_grandPrizeIndex] if _grandPrizeIndex > -1 else null


func getGifts() -> Array: return _gifts
func getGrandPrizeIndex() -> int: return _grandPrizeIndex
func getLastStage() -> int: return _lastStage
func setLastStage(v: int) -> void: _lastStage = v


func getLastStageIndex() -> int:
	if _lastStage < 0:
		return -1
	var index := getStageIndex(_lastStage)
	return index if index >= 0 else 0


## the stage's index on the map, -1 = none
func getStageIndex(stage: int) -> int:
	for i in _gifts.size():
		if _gifts[i].getId() == stage:
			return i
	return -1


func getGrandOption() -> int: return _grandOption


## option 1..4; applyItems: the option's rewards go onto the grand prize stage
func setGrandOption(option: int, applyItems: bool = false) -> void:
	_grandOption = option
	if not applyItems or _grandPrize == null or _grandPrizeOptions.is_empty():
		return
	for g in _grandPrizeOptions:
		if g.getId() == option:
			_grandPrize.setItems(g.getItems())
			return


func getGrandPrize() -> GiftData:
	return _grandPrize


## the grand prize can still change: G5 of the journey not claimed and more than one option
func canChangeGrandPrize() -> bool:
	return _grandPrize != null and not _grandPrize.isClaimed() and _grandPrizeOptions.size() > 1


func getTurn() -> int: return _turn


func setTurn(v: int) -> void:
	_turn = v
	_tokenPerTurn = getPrice(v + 1)


func isJourneyStarted() -> bool:
	return _turn > 0


## at the end (turn == the turn count, free reset) or every stage claimed -> the reset layer
func isJourneyEnded() -> bool:
	if _prices.size() > 0 and _turn >= _prices.size():
		return true
	for gift in _gifts:
		if not gift.isClaimed():
			return false
	return true


## set before setTurn (the next turn's price)
func setPrices(v: Array) -> void:
	_prices = []
	for p in v:
		_prices.append(float(p))


## turn: 1-based
func getPrice(turn: int) -> float:
	return _prices[turn - 1] if turn >= 1 and turn <= _prices.size() else 0.0


func getRankingUsers() -> Array: return _users
func setRankingUsers(v: Array) -> void: _users = v
func hasRanking() -> bool: return _users.size() > 0


func isAvailable() -> bool:
	return isEnabled() and (getTimeLeft() > 0 or isRanking())


func hasReddot() -> bool:
	# tokenPerRound 0: at the end, the reset is free
	return _tokenPerTurn <= 0 or _token >= _tokenPerTurn


func hasItem(itemId: int = 0) -> bool:
	for gift in _gifts:
		if gift and gift.getItems().has(itemId):
			return true
	return _grandPrize != null and _grandPrize.getItems().has(itemId)


# ──────────────────────── Event37GiftData ────────────────────────

class GiftData extends RefCounted:
	var _id := 0
	var _group := 0
	var _status := 0
	var _items := {}  # {itemId: amount}
	var _isComplete := false
	var _isGrandGift := false
	var _landmarkId := 0

	func _init(id: int = 0, group: int = 0, items: Dictionary = {}, isComplete: bool = false, isGrandGift: bool = false) -> void:
		_id = id
		_group = group
		_items = items
		_isComplete = isComplete
		_isGrandGift = isGrandGift

	func setStatus(s: int) -> void: _status = s
	func getStatus() -> int: return _status
	func setGroup(g: int) -> void: _group = g
	func getGroup() -> int: return _group
	func getId() -> int: return _id
	func setId(id: int) -> void: _id = id
	func getItemAmount(itemId: int): return _items.get(itemId)
	func claim() -> void: _isComplete = true
	func setItems(items: Dictionary) -> void: _items = items
	func getItems() -> Dictionary: return _items
	func isClaimed() -> bool: return _isComplete
	func isSpecial() -> bool: return _group > 2
	func reset() -> void: _isComplete = false
	func hasItem(itemId: int) -> bool: return _items.has(itemId)
	func isGrandGift() -> bool: return _isGrandGift
	func getLandmarkId() -> int: return _landmarkId
	func setLandmarkId(v: int) -> void: _landmarkId = v

	## sort: group, then id
	func compareTo(another: GiftData) -> int:
		if not another:
			return 1
		if _group == another._group:
			return _id - another._id
		return _group - another._group

	## common.DataGift[] -> {itemId: amount} (amounts of one item added up)
	static func createItemMap(rewards: Array) -> Dictionary:
		var items := {}
		for r in rewards:
			var id := int(r.get("itemId", 0))
			items[id] = items.get(id, 0.0) + float(r.get("amount", 0))
		return items

	## a stage of the map (event37.Stage), id = its number 1..N
	static func createFromStage(o: Dictionary) -> GiftData:
		var group := int(o.get("group", 0))
		var gift := GiftData.new(int(o.get("stage", 0)), group, createItemMap(o.get("rewards", [])),
			bool(o.get("isReceived", false)), group == GRAND_GROUP)
		gift.setLandmarkId(int(o.get("landmarkId", 0)))
		return gift

	## a grand prize option (event37.GrandOption), id = option 1..4 = A..D
	static func createFromGrandOption(o: Dictionary) -> GiftData:
		return GiftData.new(int(o.get("option", 0)), GRAND_GROUP, createItemMap(o.get("rewards", [])), false, true)
