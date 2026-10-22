## Event25Data — ported from src/game/event/event25/data/Event25Data.js (+ Event25Milestone.js as the inner
## Milestone, Event25Constant.js): "consecutive top-up". One milestone per day: a free reward, then paid rewards
## unlocked by a purchase per day (the first locked paid milestone shows as Purchase while today is not done).
class_name Event25Data
extends RootEventData

## ica.protocol.event25.MSStatus (+ the client-only NONE / Purchase)
const MS_STATUS := {Locked = 0, Unlocked = 1, Claimed = 2, NONE = -2, Purchase = -1}
## ica.protocol.event25.MSRewardType
const MS_REWARD_TYPE := {Free = 0, Paid = 1}
const GIFT_NUM_TYPE := {UNIT = 0, ITEM = 1}

static var _instance: Event25Data = null

var _isFinishedToday := false
var _minTransactionValPerDay: float = 0
var _milestoneList: Array = []  # Milestone[]


static func getInstance() -> Event25Data:
	if _instance == null:
		_instance = Event25Data.new()
	return _instance


func clearLogin() -> void:
	super()
	_milestoneList = []
	_isFinishedToday = false
	_minTransactionValPerDay = 0


func claimMilestone(id: int) -> void:
	var m := getMilestone(id)
	if m:
		m.claim()


func getMilestone(id: int) -> Milestone:
	for m in _milestoneList:
		if m.getID() == id:
			return m
	return null


func getRemainTime() -> float:
	return maxf(_exp - SystemModule.getInstance().getTimeServer() / 1000.0, 0)


func hasReddot() -> bool:
	return _milestoneList.any(func(m): return m.isAvailableClaim())


func setFinishedToday(v: bool) -> void: _isFinishedToday = v
func setMinTransactionValue(v: float) -> void: _minTransactionValPerDay = v
func getMinTransactionValue() -> float: return _minTransactionValPerDay


func isTransactionReady() -> bool:
	return isAvailable() and not _isFinishedToday


func setMilestones(milestones: Array) -> void:
	_milestoneList = milestones
	if not _isFinishedToday:
		for m in _milestoneList:
			if m.getRewardType() == MS_REWARD_TYPE.Paid and m.getStatus() == MS_STATUS.Locked:
				m.setStatus(MS_STATUS.Purchase)
				break


func getMilestones() -> Array: return _milestoneList


## the first Paid milestone in the Purchase state (setMilestones sets exactly one Locked + Paid a day); the reward
## type is checked again in case Purchase was set elsewhere. For the "first pay + continuous pay" token of the
## payment UIs (Event15Utils._getEvent25MilestoneTokens)
func getNextPayMilestone():
	for m in _milestoneList:
		if m.getRewardType() == MS_REWARD_TYPE.Paid and m.isPurchase():
			return m
	return null


func getAvgBonusPercentage() -> int:
	if _milestoneList.is_empty():
		return 0
	var total := 0.0
	for m in _milestoneList:
		total += m.getBonusPercentage()
	return ceili(total / _milestoneList.size() - 100)


## (JS checks item.type on RewardItemData, which is never set: always false)
func haveItem(_id: int) -> bool:
	return false


func hasItem(id: int = 0) -> bool:
	return haveItem(id)


func isClaimedAll() -> bool:
	return _milestoneList.all(func(m): return m.isClaimed())


func isUnlockedFullMilestone() -> bool:
	return _milestoneList.all(func(m): return m.isUnlocked())


func isAvailable() -> bool:
	return isEnabled() and getTimeLeft() > 0 and not isClaimedAll()


func canPurchaseToday() -> bool:
	return not _isFinishedToday


# ──────────────────────── Event25Milestone ────────────────────────

class Milestone extends RefCounted:
	var _id := -1
	var _day := 0
	var _payValue: float = 0
	var _gifts: Array = []  # RewardItemData[]
	var _status := 0
	var _bonusPercentage: float = 0
	var _rewardType := 0

	func setID(v: int) -> void: _id = v
	func getID() -> int: return _id
	func setDay(v: int) -> void: _day = v
	func getDay() -> int: return _day
	func setPayValue(v: float) -> void: _payValue = v
	func getPayValue() -> float: return _payValue
	func setGifts(v: Array) -> void: _gifts = v
	func getGifts() -> Array: return _gifts
	func getGiftAt(i: int): return _gifts[i] if i < _gifts.size() else null
	func claim() -> void: _status = MS_STATUS.Claimed
	func isClaimed() -> bool: return _status == MS_STATUS.Claimed
	func isAvailableClaim() -> bool: return _status == MS_STATUS.Unlocked
	func isPurchase() -> bool: return _status == MS_STATUS.Purchase
	func isUnlocked() -> bool: return isClaimed() or isAvailableClaim()
	func setStatus(v: int) -> void: _status = v
	func getStatus() -> int: return _status
	func setRewardType(v: int) -> void: _rewardType = v
	func getRewardType() -> int: return _rewardType
	func setBonusPercentage(v: float) -> void: _bonusPercentage = v
	func getBonusPercentage() -> float: return _bonusPercentage

	## flat event25.Milestone {id, status, gifts, bonusPercent, day, rewardType}
	static func createFromFlatObject(o: Dictionary) -> Milestone:
		var m := Milestone.new()
		m.setID(int(o.get("id", 0)))
		m.setStatus(int(o.get("status", 0)))
		m.setGifts(RewardItemData.createFromProtoObjectArr(o.get("gifts", [])))
		m.setBonusPercentage(float(o.get("bonusPercent", 0)))
		m.setDay(int(o.get("day", 0)))
		m.setRewardType(int(o.get("rewardType", 0)))
		return m
