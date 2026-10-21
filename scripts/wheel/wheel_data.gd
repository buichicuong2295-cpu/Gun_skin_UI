## WheelData — ported from src/game/wheel/data/WheelData.js (+ WheelItem.js as Item, WheelSessionData.js as
## SessionData, PinballMilestoneData.js as Milestone)
## The pinball (the "wheel" feature): gems per shot, the gifts of the holes (index = hole id), the multiples, the
## accumulate milestones (gems spent) with their reset time; the session's rewards for the summary.
class_name WheelData
extends RefCounted

static var _inst: WheelData = null

var _spinCost := 0
var _spinOptions: Array = []  # int
var _items: Array = []  # Item
var _defaultMultiIndex := 1
var _multipleIndex := 0
var _milestones: Array = []  # Milestone
var _milestoneById := {}
var _currentAccumulate := 0.0
var _milestoneResetTime := 0.0
var _grandPrize: EventGrandPrizeData = null
var _sessionData: SessionData = null


static func getInstance() -> WheelData:
	if _inst == null:
		_inst = WheelData.new()
	return _inst


func _init() -> void:
	_reset()


func _reset() -> void:
	_spinOptions = []
	_items = []
	_sessionData = SessionData.new()
	_currentAccumulate = 0
	_milestoneResetTime = 0
	_milestones = []
	_milestoneById = {}
	_grandPrize = null


func clearOnLogin() -> void:
	_reset()


func getCurrentAccumulate() -> float: return _currentAccumulate


func setCurrentAccumulate(v: float) -> void:
	_currentAccumulate = v
	if _grandPrize:
		_grandPrize.setCurrentAccumulate(v)


func getMilestoneResetTime() -> float: return _milestoneResetTime
func setMilestoneResetTime(v: float) -> void: _milestoneResetTime = v


func clearSessionData() -> void:
	_sessionData.clear()


func setWheelData(spinCost: int, items: Array, spinOptions: Array) -> void:
	_spinCost = spinCost
	_items = items
	_spinOptions = spinOptions if spinOptions.size() > 0 else [1]


func getMilestones() -> Array: return _milestones


func setMilestones(v: Array) -> void:
	_milestones = v
	_milestoneById = {}
	for m in v:
		_milestoneById[m.getMilestoneId()] = m
	_grandPrize = null


func getCost() -> int: return _spinCost
func getSpinOptions() -> Array: return _spinOptions


func getMultiAtIndex(index: int) -> int:
	return int(_spinOptions[index]) if index >= 0 and index < _spinOptions.size() else 1


func getWheelItems() -> Array: return _items


func getItemWithIndex(index: int) -> Item:
	for it in _items:
		if it.getIndex() == index:
			return it
	return null


func isBigGift(winSlotId: int) -> bool:
	return winSlotId in PinballConstants.SPECIAL_HOLE_IDS


func hasRedDot() -> bool:
	return false


func onTurnSuccess(gift: Item) -> void:
	if gift == null:
		return
	if isBigGift(gift.getIndex()):
		_sessionData.setHasMostValuableReward(true)
	_sessionData.turnSuccess(gift)


func initSessionData() -> void:
	clearSessionData()
	_sessionData.setMultiplyValue(getCost())


func getSessionData() -> SessionData: return _sessionData
func getMultipleValue() -> int: return getMultiAtIndex(_multipleIndex)
func setMultipleIndex(v: int) -> void: _multipleIndex = v


func getDefaultMultiIndex() -> int:
	return mini(_defaultMultiIndex, _spinOptions.size() - 1)


func setDefaultMultiIndex(v: int) -> void: _defaultMultiIndex = v


## the gifts of the milestones reached (ids), merged
func getMilestoneRewards(milestoneIds: Array) -> Array:
	var res := []
	for id in milestoneIds:
		var m: Milestone = _milestoneById.get(int(id))
		if m:
			res.append(RewardItemData.createWithData(m.getItemId(), m.getItemAmount()))
	return StreakManager._mergeItems(res)


## the milestones as an event grand prize (the milestone popup)
func getGrandPrize() -> EventGrandPrizeData:
	if _grandPrize == null:
		var gp := EventGrandPrizeData.new()
		gp.setCurrentAccumulate(_currentAccumulate)
		var list := []
		for m in _milestones:
			var em := EventMilestoneData.new()
			em.setID(m.getMilestoneId())
			em.setGifts([EventGiftData.createWithData(m.getItemId(), m.getItemAmount())])
			em.setAccumulate(m.getAccumulateRequired())
			list.append(em)
		gp.setMilestones(list)
		_grandPrize = gp
	return _grandPrize


## WheelItem: the gift of a hole
class Item extends RefCounted:
	var _index := 0
	var _itemId := 0
	var _amount := 0.0
	var _name := ""

	func _init(index: int = 0, itemId: int = 0, amount: float = 0, name: String = "") -> void:
		_index = index
		_itemId = itemId
		_amount = amount
		_name = name

	func getIndex() -> int: return _index
	func getItemId() -> int: return _itemId
	func getAmount() -> float: return _amount
	func setAmount(v: float) -> void: _amount = v
	func getName() -> String: return ""

	func clone() -> Item:
		return Item.new(_index, _itemId, _amount, _name)


## WheelSessionData: what this visit won (the summary popup)
class SessionData extends RefCounted:
	var _rewards: Array = []
	var _playCount := 0
	var _waitingSpentGems: Array = []
	var _tokenSpent := 0.0
	var _multiplyValue := 1.0
	var _hasMostValuableReward := false

	func getPlayCount() -> int: return _playCount

	func addWaitingSpentGem(multiple: int) -> void:
		_waitingSpentGems.append(_multiplyValue * multiple)

	func getTokenSpent() -> float: return _tokenSpent

	func _spentGem() -> void:
		if _waitingSpentGems.size() > 0:
			_tokenSpent += _waitingSpentGems.pop_back()

	func getMultiplyValue() -> float: return _multiplyValue
	func setMultiplyValue(v: float) -> void: _multiplyValue = v
	func hasMostValuableReward() -> bool: return _hasMostValuableReward
	func setHasMostValuableReward(v: bool) -> void: _hasMostValuableReward = v

	func turnSuccess(gift: Item) -> void:
		var multiple := WheelData.getInstance().getMultipleValue()
		_playCount += multiple
		_rewards.append(RewardItemData.createWithData(gift.getItemId(), gift.getAmount() * multiple))
		_spentGem()

	func getRewards() -> Array:
		return StreakManager._mergeItems(_rewards)

	func clear() -> void:
		_tokenSpent = 0
		_multiplyValue = 1
		_hasMostValuableReward = false
		_rewards = []
		_playCount = 0
		_waitingSpentGems = []

	## GAME_FUNCTION.USE_PINBALL_SUMMARY is false in the client: never
	func shouldShowSummaryPopup() -> bool:
		return false


## PinballMilestoneData: gems to spend for a gift
class Milestone extends RefCounted:
	var _milestoneId := 0
	var _itemId := 0
	var _itemAmount := 0.0
	var _accumulateReq := 0.0

	static func createFromProtoObject(o: Dictionary) -> Milestone:
		var m := Milestone.new()
		m._milestoneId = int(o.get("ID", 0))
		var gifts: Array = o.get("gifts", [])
		if gifts.size() > 0:
			m._itemId = int(gifts[0].get("itemId", 0))
			m._itemAmount = float(gifts[0].get("amount", 0))
		m._accumulateReq = float(o.get("milestone", 0))
		return m

	func getMilestoneId() -> int: return _milestoneId
	func getItemId() -> int: return _itemId
	func getItemAmount() -> float: return _itemAmount
	func getAccumulateRequired() -> float: return _accumulateReq
