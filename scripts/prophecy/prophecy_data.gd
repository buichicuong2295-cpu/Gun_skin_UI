## ProphecyData — ported from src/game/prophecy/data/ProphecyData.js (+ ProphecyMilestoneData.js,
## ProphecyItemBaseData.js, ProphecyRollResultData as inner classes). The daily fortune sticks: rolls left today,
## the paid rolls waiting (one per paid pack), the roll packs (price or gem), the accumulate milestones, the buffs
## a roll may give, the reward ranges, the theme / variant, the exchange currency rates.
class_name ProphecyData
extends RootEventData

const THEME := ProtoEnum.prophecy.Theme_
const ROLL_TYPE := ProtoEnum.prophecy.RollType

var _limitPerDay := 0
var _todayCnt := 0
var _gemRollCount := 0
var _currentAccumulate := 0
var _rollPacks: Dictionary = {}  # roll id -> proto RollPack (+ "_roll_id")
var _milestones: Array = []  # MilestoneData[]
var _buffs: Array = []  # FreemodeData.ItemBuff[]
var _paidPriceIds: Array = []  # int[] (one per paid roll, sorted)
var _theme: int = THEME.Basic
var _rewards: Array = []  # ItemBaseData[]
var _currencyId := 0
var _unitPriceOfCurrency := 1.0
var _variant := 0
var _currentBuffSelected := 0
var _mapCurrencyRate: Dictionary = {}  # currency id -> rate / min rate
var _defaultPriceId := 0


func _init() -> void:
	resetData()


func clearLogin() -> void:
	super()
	resetData()


func resetData() -> void:
	_gemRollCount = 0
	_limitPerDay = 0
	_todayCnt = 0
	_currentAccumulate = 0
	_milestones = []
	_buffs = []
	_rollPacks = {}
	_paidPriceIds = []
	_rewards = []
	_currencyId = 0
	_unitPriceOfCurrency = 1.0
	_mapCurrencyRate = {}
	_variant = 0
	_currentBuffSelected = 0
	_theme = THEME.Basic


## response: ica.proto.prophecy.ResponseProphecyInfo
func updateFromResponse(response: Dictionary) -> void:
	setEnabled(true)
	setEXP(float(response.get("timeEnd", 0)))
	setLimitPerDay(int(response.get("limitPerDay", 0)))
	setTodayCnt(int(response.get("todayCount", 0)))
	var milestones := []
	for m in response.get("milestones", []):
		milestones.append(MilestoneData.parseFromFlatObject(m))
	setMilestones(milestones)
	updateCurrentAccumulate(int(response.get("currentAccumulate", 0)))
	var buffs := []
	for b in response.get("buffs", []):
		if b and int(b.get("id", 0)):
			buffs.append(FreemodeData.ItemBuff.parse(b))
	setBuffs(buffs)
	setDefaultPriceId(int(response.get("defaultRollId", 0)))
	setTheme(int(response.get("theme", 0)))
	setGemRollCount(int(response.get("gemRollCount", 0)))
	setCurrencyId(int(response.get("currencyId", 0)))
	setMapCurrencyRate(response.get("mapCurrencyRate", {}))
	_unitPriceOfCurrency = float(response.get("unitPriceOfCurrency", 0))
	_variant = int(response.get("variant", 0))
	_currentBuffSelected = int(response.get("currentBuffSelected", 0))
	# the only server hint for the next cycle; 0 = no hint
	setNextCycleReadyAt(float(response.get("nextCycleReadyAt", 0)))
	setRollPacks(response.get("rollPacks", {}))
	var rewards := []
	for r in response.get("rewards", []):
		rewards.append(ItemBaseData.parseFromFlatObject(r))
	setRewards(rewards)


func getLimitPerDay() -> int: return _limitPerDay
func setLimitPerDay(v: int) -> void: _limitPerDay = v


## the rates normalized by the smallest one
func setMapCurrencyRate(record: Dictionary) -> void:
	for currencyId in record:
		_mapCurrencyRate[int(currencyId)] = float(record[currencyId])
	if _mapCurrencyRate.is_empty():
		return
	var minValue: float = _mapCurrencyRate.values().min()
	if minValue == 0:
		return
	for key in _mapCurrencyRate:
		_mapCurrencyRate[key] = _mapCurrencyRate[key] / minValue


func getCurrencyIds() -> Array:
	return _mapCurrencyRate.keys()


func getCurrencyAmountWithAmount(amount: float, currencyId: int) -> float:
	var rate: float = _mapCurrencyRate.get(currencyId, 1.0)
	if rate == 0:
		rate = 1.0
	return amount * rate * 0.001


func getTodayCnt() -> int: return _todayCnt
func increaseTodayCnt() -> void: _todayCnt += 1
func setTodayCnt(v: int) -> void: _todayCnt = v


func getRollPacks() -> Dictionary: return _rollPacks


func setRollPacks(value: Dictionary) -> void:
	_rollPacks = {}
	var ids := value.keys()
	ids.sort()
	for packId in ids:
		var pack: Dictionary = value[packId] if value[packId] else {}
		pack["_roll_id"] = int(packId)
		_rollPacks[int(packId)] = pack
		if int(pack.get("paidCount", 0)):
			addPaidPrice(int(packId), int(pack.get("paidCount", 0)))


## proto RollPack (+ "_roll_id") or null
func getRollPack(rollId: int):
	return _rollPacks.get(rollId)


func getPaidPriceIds() -> Array: return _paidPriceIds


## the paid rolls of a pack
func addPaidPrice(price: int, paidCount: int) -> void:
	for i in paidCount:
		_paidPriceIds.append(price)
	_paidPriceIds.sort()


func getCurrentAccumulate() -> int: return _currentAccumulate
func setCurrentAccumulate(v: int) -> void: _currentAccumulate = v


## the milestones reached are claimed
func updateCurrentAccumulate(currentAccumulate: int) -> void:
	setCurrentAccumulate(currentAccumulate)
	for m in _milestones:
		if not m.isClaimed() and currentAccumulate >= m.getAccumulateRequired():
			m.setClaimed(true)


func getCurrencyId() -> int: return _currencyId
func setCurrencyId(v: int) -> void: _currencyId = v
func getMilestones() -> Array: return _milestones
func setMilestones(v: Array) -> void: _milestones = v
func getRewards() -> Array: return _rewards
func setRewards(v: Array) -> void: _rewards = v


func getReward(itemId: int) -> ItemBaseData:
	for r in _rewards:
		if r.getItemId() == itemId:
			return r
	return null


func getReward1() -> ItemBaseData:
	return _rewards[1] if _rewards.size() > 1 else null


## the rewards that are not buffs
func getItems() -> Array:
	var items := []
	for r in _rewards:
		if not getBuffInfoById(r.getItemId()):
			items.append(r)
	return items


func getBuffs() -> Array: return _buffs
func setBuffs(v: Array) -> void: _buffs = v


func getBuffInfoById(id: int) -> FreemodeData.ItemBuff:
	for b in _buffs:
		if b.getId() == id:
			return b
	return null


func getDefaultPriceId() -> int:
	return _defaultPriceId if _defaultPriceId else 1


func setDefaultPriceId(v: int) -> void: _defaultPriceId = v


## a payment of paymentGross: the paid roll of the closest pack under it
func addPaidAmount(paymentGross: float) -> void:
	var priceId = findClosestLowerPrice(paymentGross)
	if priceId:
		_paidPriceIds.append(priceId)
		_paidPriceIds.sort()


func addPaid(priceId: int) -> void:
	_paidPriceIds.append(priceId)
	_paidPriceIds.sort()


func findClosestLowerPrice(targetPrice: float):
	var closestId = null
	var closestPrice := -INF
	for packId in _rollPacks:
		var price := float(_rollPacks[packId].get("price", 0))
		if price <= targetPrice and price > closestPrice:
			closestPrice = price
			closestId = packId
	return closestId


func popPaidPriceId(priceId: int) -> void:
	_paidPriceIds.erase(priceId)


## paid: roll id -> paid count
func updatePaid(paid: Dictionary) -> void:
	_paidPriceIds = []
	for priceId in paid:
		addPaidPrice(int(priceId), int(paid[priceId]))


## a milestone not claimed yet or a buff gives the item
func hasItem(itemId: int = 0) -> bool:
	if _buffs.is_empty() or _milestones.is_empty():
		return false
	for m in _milestones:
		if not m.isClaimed() and m.getItemId() == itemId:
			return true
	return getBuffInfoById(itemId) != null


func hasReddot() -> bool:
	return _paidPriceIds.size() > 0 or hasPackGem()


func hasPackGem() -> bool:
	for packId in _rollPacks:
		var pack: Dictionary = _rollPacks[packId]
		if not float(pack.get("price", 0)) and int(pack.get("gemPrice", 0)) and _gemRollCount > 0:
			return true
	return false


func hasRemainRollTimeToday() -> bool:
	return _todayCnt < _limitPerDay


func getTheme() -> int: return _theme
func setTheme(v: int) -> void: _theme = v
func getGemRollCount() -> int: return _gemRollCount
func setGemRollCount(v: int) -> void: _gemRollCount = v
func getVariant() -> int: return _variant
func getCurrentBuffSelected() -> int: return _currentBuffSelected
func setCurrentBuffSelected(v: int) -> void: _currentBuffSelected = v


# ──────────────────────── ProphecyMilestoneData ────────────────────────

class MilestoneData extends RefCounted:
	var _milestoneId := 0
	var _itemId := 0
	var _itemAmount := 0.0
	var _accumulateReq := 0
	var _isClaimed := false

	## flatObject: ica.proto.prophecy.Milestone
	static func parseFromFlatObject(o: Dictionary) -> MilestoneData:
		var d := MilestoneData.new()
		d._milestoneId = int(o.get("id", 0))
		d._itemId = int(o.get("itemId", 0))
		d._itemAmount = float(o.get("amount", 0))
		d._accumulateReq = int(o.get("accumulateReq", 0))
		d._isClaimed = false
		return d

	func getMilestoneId() -> int: return _milestoneId
	func getItemId() -> int: return _itemId
	func getItemAmount() -> float: return _itemAmount
	func getAccumulateRequired() -> int: return _accumulateReq
	func isClaimed() -> bool: return _isClaimed
	func setClaimed(v: bool) -> void: _isClaimed = v


# ──────────────────────── ProphecyItemBaseData ────────────────────────

## a roll reward range: the min / max amount factors (minAmountFactor / maxAmountFactor of the proto)
class ItemBaseData extends RefCounted:
	var _itemId := 0
	var _minAmount := 0.0
	var _maxAmount := 0.0

	## flatObject: ica.proto.prophecy.Reward
	static func parseFromFlatObject(o: Dictionary) -> ItemBaseData:
		var d := ItemBaseData.new()
		d._itemId = int(o.get("itemId", 0))
		d._minAmount = float(o.get("minAmountFactor", 0))
		d._maxAmount = float(o.get("maxAmountFactor", 0))
		return d

	func getItemId() -> int: return _itemId
	func getMinAmount() -> float: return _minAmount
	func getMaxAmount() -> float: return _maxAmount


# ──────────────────────── ProphecyRollResultData ────────────────────────

class RollResultData extends RefCounted:
	var milestoneRewards: Array = []  # RewardItemData[]
	var number := 0
	var rollType := 0
	var currentAccumulate := 0
	var itemRewards: Array = []  # RewardItemData[]
