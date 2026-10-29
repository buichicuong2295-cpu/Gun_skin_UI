## DailyModuleData — ported from src/game/daily/logic/DailyModuleData.js (+ DailyConstant.js, DailyOnlineReward,
## ClamInfo, DailyObject, DailyGift): free online gold, clams (open / cooldown / claim), 28-day milestones.
class_name DailyModuleData
extends RefCounted

const CLAM_TYPE_1 := 9001
## DailyConstant.ClamConfig: name + closed / opening / open images
const CLAM_CONFIG := {
	9001: {"name": "txt_clam_type_1", "images": ["clam_01_a.png", "clam_01_b.png", "clam_01_c.png"]},
	9002: {"name": "txt_clam_type_2", "images": ["clam_02_a.png", "clam_02_b.png", "clam_02_c.png"]},
	9003: {"name": "txt_clam_type_3", "images": ["clam_03_a.png", "clam_03_b.png", "clam_03_c.png"]},
	9004: {"name": "txt_clam_type_4", "images": ["clam_04_a.png", "clam_04_b.png", "clam_04_c.png"]},
	9005: {"name": "txt_clam_type_5", "images": ["clam_05_a.png", "clam_05_b.png", "clam_05_c.png"]},
	9006: {"name": "txt_clam_type_6", "images": ["clam_06_a.png", "clam_06_b.png", "clam_06_c.png"]},
}

const CLAM_OPENING := "OPENING"
const CLAM_WAITING_START := "WAITING_START"
const CLAM_READY_TO_CLAIM := "READY_TO_CLAIM"
const CLAM_DISABLE := "DISABLE"

const DAILY_UNAVAILABLE := 0
const DAILY_PASS := 1
const DAILY_RECEIVED := 2

const DAILY_REWARD_SUCCESS := 1
const CLAIM_CLAM_SUCCESS := 1
const CLAIM_ONLINE_REWARD_SUCCESS := 1
const MAX_SUPPORT_TIME := 4

static var _instance: DailyModuleData = null

var _clamInfoList: Array = []  # ClamInfo
var _dailyGifts: Array = []  # DailyObject
var _todayIndex := -1
var _dailyOnlineReward: DailyOnlineReward = null
var _isMissLastRewards := false
var _resetDailyTime := 0
var _clamBonus := 0.0
var _clamGiftId := 0
var _timeHasClamAvailableToOpen = null
var _timeClamReadyToClaim = null


static func getInstance() -> DailyModuleData:
	if _instance == null:
		_instance = DailyModuleData.new()
	return _instance


func clearOnLogin() -> void:
	_clamInfoList = []
	_dailyGifts = []
	_todayIndex = -1
	_dailyOnlineReward = null
	_isMissLastRewards = false
	_timeHasClamAvailableToOpen = null


func checkReddot() -> bool:
	for g in _dailyGifts:
		if g.getStatus() == DAILY_PASS:
			return true
	return getClamReadyToClaim() != null


## clams, or an active VIP (its daily gifts)
func haveDailyReward() -> bool:
	if haveClamInfo():
		return true
	return VipData.getInstance().hasVip()


func haveClamInfo() -> bool:
	return _clamInfoList.size() > 0


func getDailyOnlineReward() -> DailyOnlineReward:
	return _dailyOnlineReward


func setDailyOnlineReward(r: DailyOnlineReward) -> void:
	_dailyOnlineReward = r


func getDailyGiftAtIndex(index: int) -> Array:
	return _dailyGifts[index].getGifts() if index >= 0 and index < _dailyGifts.size() else []


func getTodayIndex() -> int:
	return _todayIndex


func setStatusAtIndex(index: int, state: int) -> void:
	if index >= 0 and index < _dailyGifts.size():
		_dailyGifts[index].setStatus(state)


func getResetDailyTime() -> int: return _resetDailyTime
func setResetDailyTime(v: int) -> void: _resetDailyTime = v
func getIsMissLastRewards() -> bool: return _isMissLastRewards
func setIsMissLastRewards(v: bool) -> void: _isMissLastRewards = v


func getDailyGifts() -> Array:
	return _dailyGifts


func setDailyGifts(list: Array) -> void:
	_dailyGifts = list
	_todayIndex = -1
	for i in list.size():
		if list[i].getStatus() == DAILY_UNAVAILABLE:
			_todayIndex = i
			break


## 7 of the 28 days: the week holding the first day not received yet
func get7DayGifts() -> Array:
	var n := _dailyGifts.size()
	var minPass := 0
	while minPass < n:
		var st: int = _dailyGifts[minPass].getStatus()
		if st == DAILY_PASS or st == DAILY_UNAVAILABLE:
			break
		minPass += 1
	minPass = mini(minPass, n - 1)
	var start := floori(minPass / 7.0) * 7
	return _dailyGifts.slice(start, start + 7)


func getClamReadyToClaim() -> ClamInfo:
	for c in _clamInfoList:
		if c.getState() == CLAM_READY_TO_CLAIM:
			return c
	return null


func setClamInfoList(list: Array) -> void:
	_clamInfoList = list
	var now := TimeUtil.now()
	_timeHasClamAvailableToOpen = null
	for c in list:
		if c.getState() == CLAM_WAITING_START:
			_timeHasClamAvailableToOpen = now
			break
	if getClamReadyToClaim():
		_timeClamReadyToClaim = now
	else:
		var cd := getClamCooldownTime()
		_timeClamReadyToClaim = now + cd if cd > 0 else null


func getClamInfoList() -> Array:
	return _clamInfoList


## the clam to show: ready, else opening, else the highest id
func getClamToShow() -> ClamInfo:
	if _clamInfoList.is_empty():
		return null
	for c in _clamInfoList:
		var st: String = c.getState()
		if st == CLAM_READY_TO_CLAIM or st == CLAM_OPENING:
			return c
	var best: ClamInfo = _clamInfoList[0]
	for c in _clamInfoList:
		if c.getId() > best.getId():
			best = c
	return best


func getClamCooldownTime() -> float:
	for c in _clamInfoList:
		if c.getState() == CLAM_OPENING:
			return c.getRemainTime()
	return -1


func getClamBonus() -> float: return _clamBonus
func setClamBonus(v: float) -> void: _clamBonus = v
func getClamGiftId() -> int: return _clamGiftId
func setClamGiftId(v: int) -> void: _clamGiftId = v


func canAutoClaimClam() -> bool:
	return _timeClamReadyToClaim != null and TimeUtil.now() - _timeClamReadyToClaim > 5 * 60


func canShowMascotClamReminder() -> bool:
	return _timeHasClamAvailableToOpen != null and TimeUtil.now() - _timeHasClamAvailableToOpen > 10 * 60


static func _serverNow() -> float:
	return SystemModule.getInstance().getTimeServer() / 1000.0


class DailyOnlineReward extends RefCounted:
	var _gold := 0
	var _claimTime := 0

	func _init(gold: int, claimTime: int) -> void:
		_gold = gold
		_claimTime = claimTime

	func getGold() -> int:
		return _gold

	func getRemainTime() -> float:
		return _claimTime - DailyModuleData._serverNow()

	func canClaim() -> bool:
		return getRemainTime() <= 0


class ClamInfo extends RefCounted:
	var _id := 0
	var _claimTime := 0
	var _openTimeDuration := 0
	var _index := 0
	var _state := DailyModuleData.CLAM_WAITING_START
	var _minReward := 0
	var _maxReward := 0

	func _init(id: int, claimTime: int, openDuration: int, index: int) -> void:
		_id = id
		_claimTime = claimTime
		_openTimeDuration = openDuration
		_index = index

	func getId() -> int: return _id
	func getIndex() -> int: return _index
	func getOpenTimeDuration() -> int: return _openTimeDuration
	func setState(s: String) -> void: _state = s

	func getRemainTime() -> float:
		return _claimTime - DailyModuleData._serverNow()

	## an opening clam becomes ready when its time is up
	func getState() -> String:
		if _state == DailyModuleData.CLAM_OPENING and getRemainTime() < 0:
			_state = DailyModuleData.CLAM_READY_TO_CLAIM
		return _state

	func setRangeReward(mn: int, mx: int) -> void:
		_minReward = mn
		_maxReward = mx

	func getRangeReward() -> Array:
		return [_minReward, _maxReward] if _minReward and _maxReward else []


class DailyObject extends RefCounted:
	var _index := 0
	var _status := 0
	var _gifts: Array = []  # {"itemId", "amount"}

	func _init(index: int, status: int, gifts: Array) -> void:
		_index = index
		_status = status
		_gifts = gifts

	func getStatus() -> int: return _status
	func setStatus(s: int) -> void: _status = s
	func getGifts() -> Array: return _gifts
	func getIndex() -> int: return _index
