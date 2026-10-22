## Event16Data — src/game/event/event16/data/Event16Data.js (+ Event16Milestone, Event16GunRateInfo,
## Event16TokenRate): my fruits, the exchanges (milestones: fruit set -> rewards), which fruits each gun power drops,
## the drop rates per gun, the rare pity counter.
class_name Event16Data
extends RootEventData

static var _inst: Event16Data = null

var _milestones: Array = []  # Milestone (shown in reverse server order)
var _currentFruits: Dictionary = {}  # fruitId -> amount
var _fruitGunMap: Dictionary = {}  # gun value -> fruit ids
var _allFruitIds: Array = []
var _justReceivedFruit := true
var _firstTimeOpenLayer := true
var _tempFruitDropInfo: RewardItemData = null
var _remainToReceiveBestToken := 1
var _tokenRate: Array = []  # GunRateInfo
## basket mode (the server turns it on with basketLimit > 0): every gun drops the basket (EVENT16_FRUIT_BASKET), the
## server gachas fruits out of it on catch. Off: fruits by gun as before (ingameDrops)
var _basketToday := 0
var _basketLimit := 0
## the festival mermaid's prize shown in the fish library, 0 = the fish_config value
var _festivalMermaidPrize := 0.0


static func getInstance() -> Event16Data:
	if _inst == null:
		_inst = Event16Data.new()
	return _inst


func clearLogin() -> void:
	super()
	_milestones = []
	_currentFruits = {}
	_tokenRate = []
	_fruitGunMap = {}
	_allFruitIds = []
	_basketToday = 0
	_basketLimit = 0
	_festivalMermaidPrize = 0


func setFruitGunMap(m: Dictionary) -> void:
	_fruitGunMap = m
	_allFruitIds = []
	for gunValue in _fruitGunMap:
		for fruitId in _fruitGunMap[gunValue]:
			if Event16Constants.isFruitId(int(fruitId)) and not _allFruitIds.has(int(fruitId)):
				_allFruitIds.append(int(fruitId))
	_allFruitIds.sort()


func getAllFruitIds() -> Array:
	return _allFruitIds


## the fruits a gun power drops (by the festival fish)
func getFruitsWithGunId(gunValue: int) -> Array:
	return _fruitGunMap.get(gunValue, [])


## the items shown on the festival mermaid for the gun in hand. Basket mode: always the basket, nothing once today's
## baskets are all received
func getInGameDropPool(gunValue: int) -> Array:
	if not isBasketMode():
		return getFruitsWithGunId(gunValue)
	if isBasketLimitReached():
		return []
	return [ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET]


func isBasketMode() -> bool: return _basketLimit > 0


func setBasketProgress(today, limit) -> void:
	_basketToday = int(today) if today != null else 0
	_basketLimit = int(limit) if limit != null else 0


func getBasketToday() -> int: return _basketToday
## 0 = basket mode off
func getBasketLimit() -> int: return _basketLimit


func isBasketLimitReached() -> bool:
	return isBasketMode() and _basketToday >= _basketLimit


## 0 = none, use the client config
func getFestivalMermaidPrize() -> float: return _festivalMermaidPrize
func setFestivalMermaidPrize(value) -> void: _festivalMermaidPrize = float(value) if value != null else 0.0


func setMilestones(milestones: Array) -> void:
	milestones.reverse()
	_milestones = milestones


func getMilestones() -> Array:
	return _milestones


func addFruits(fruits: Dictionary) -> void:
	for fruitId in fruits:
		addFruit(int(fruitId), int(fruits[fruitId]))


func addFruit(fruitId: int, amount: int = 1) -> void:
	_currentFruits[fruitId] = int(_currentFruits.get(fruitId, 0)) + amount
	setJustReceivedFruit(true)


func minusFruit(fruitId: int, amount: int) -> bool:
	var cur := int(_currentFruits.get(fruitId, 0)) - amount
	if cur < 0:
		return false
	_currentFruits[fruitId] = cur
	return true


func getCurrentFruit() -> Dictionary:
	return _currentFruits


func getFruitAmount(fruitId: int) -> int:
	return int(_currentFruits.get(fruitId, 0))


func setCurrentFruit(fruits: Dictionary) -> void:
	_currentFruits = fruits


## tryMultiple(milestoneId, multiple): enough fruits for that exchange x multiple
func tryMultiple(milestoneId: int, multiple: int) -> bool:
	var m := _getMilestoneDataById(milestoneId)
	if m == null:
		return false
	var required := m.getRequiredFruitInfo()
	for fruitId in required:
		if getFruitAmount(int(fruitId)) < int(required[fruitId]) * multiple:
			return false
	return true


func _getMilestoneDataById(id: int) -> Milestone:
	for m in _milestones:
		if m.getMilestoneId() == id:
			return m
	return null


func hasReddot() -> bool:
	if not _justReceivedFruit:
		return false
	for m in _milestones:
		if tryMultiple(m.getMilestoneId(), 1):
			return true
	return false


func getJustReceivedFruit() -> bool: return _justReceivedFruit
func setJustReceivedFruit(v: bool) -> void: _justReceivedFruit = v
func getFirstTimeOpenLayer() -> bool: return _firstTimeOpenLayer
func setFirstTimeOpenLayer(v: bool) -> void: _firstTimeOpenLayer = v


## the fruit drop kept for the boss board (getDropFruitInfo reads it once)
func setDropFruitInfo(dropInfo: RewardItemData) -> void:
	_tempFruitDropInfo = dropInfo


func getDropFruitInfo() -> RewardItemData:
	var d := _tempFruitDropInfo
	_tempFruitDropInfo = null
	return d


func hasItem(id: int = 0) -> bool:
	for m in _milestones:
		if m.hasItem(id):
			return true
	return false


func getRemainToReceiveBestToken() -> int: return _remainToReceiveBestToken
func setRemainToReceiveBestToken(v: int) -> void: _remainToReceiveBestToken = v
func getTokenRate() -> Array: return _tokenRate
func setTokenRate(a: Array) -> void: _tokenRate = a


## Event16Milestone: one exchange — required fruits -> rewards (RewardItemData)
class Milestone extends RefCounted:
	var _milestoneId := 0
	var _requiredFruit: Dictionary = {}
	var _rewards: Array = []

	func _init(id: int = 0) -> void:
		_milestoneId = id

	func getMilestoneId() -> int: return _milestoneId
	func setRequiredFruits(fruits: Dictionary) -> void: _requiredFruit = fruits
	func getRequiredFruitInfo() -> Dictionary: return _requiredFruit
	func setRewards(rewards: Array) -> void: _rewards = rewards
	func getRewards() -> Array: return _rewards

	func hasItem(id: int) -> bool:
		for r in _rewards:
			if r and r.getID() == id:
				return true
		return false


## Event16GunRateInfo: the fruit rates of a gun power (or a range of super mode guns with the same rates)
class GunRateInfo extends RefCounted:
	var gunPower := 0.0
	var tokenRates: Array = []  # {tokenId, rate, multiple}
	var gunMin := 0.0
	var gunMax := 0.0

	func _init(power: float = 0, rates: Array = []) -> void:
		gunPower = power
		tokenRates = rates
		gunMin = power
		gunMax = power

	func getBriefString() -> String:
		if hasGunImage():
			return MeowUtils.formatNumber(gunPower, 5, true)
		return MeowUtils.formatNumber(gunMin, 4, true) + " - " + MeowUtils.formatNumber(gunMax, 4, true)

	func hasGunImage() -> bool:
		return gunMin == gunPower and gunMax == gunPower

	func addGunPower(power: float) -> void:
		gunMax = maxf(gunMax, power)
		gunMin = minf(gunMin, power)

	func hasPowerInRange(power: float) -> bool:
		return power == gunPower or (power > gunMin and power < gunMax)

	## Event16GunRateInfo.compareRate: same fruits, each one dropping or not alike
	static func compareRate(a: Array, b: Array) -> bool:
		if a.size() != b.size():
			return false
		for i in a.size():
			if a[i]["tokenId"] != b[i]["tokenId"]:
				return false
			if (1 if a[i]["rate"] > 0 else 0) != (1 if b[i]["rate"] > 0 else 0):
				return false
		return true
