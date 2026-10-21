## StreakData — ported from src/game/streak/data/StreakData.js (+ StreakMilestoneInfo.js, StreakQuestInfo.js,
## StreakRestoreInfo.js, StreakWeekdayInfo.js as inner classes): current streak (days in a row the daily quest was
## done), milestone rewards by day, today's quest and the week, restore (freeze) info, cached last / last shown
## streak (lost streak and streak-up animation checks).
class_name StreakData
extends RefCounted

const CACHE_LAST_STREAK := "LAST_STREAK"
const CACHE_LAST_SHOWN_STREAK := "LAST_SHOWN_STREAK"

var _dailyQuest: QuestInfo = null
var _milestones: Array = []  # MilestoneInfo, by day
var _currentStreak := 0
var _claimedDay := 0
var _lastStreak = null
var _lastShownStreak = null
var _restoreInfo: RestoreInfo = null
var _useDiamondCnt := 0
var _lastUpdatedQuestProgress = null
var _topPercent := 0
var _dailyRewardAnimPlayed := false
var _grandPrize: EventGrandPrizeData = null  # getDataForMP (StreakMPPopup)


func reset() -> void:
	_dailyQuest = null
	_milestones = []
	_currentStreak = 0
	_claimedDay = 0
	_lastStreak = null
	_lastShownStreak = null
	_topPercent = 0
	_dailyRewardAnimPlayed = false
	_grandPrize = null


func isDailyRewardAnimPlayed() -> bool: return _dailyRewardAnimPlayed
func markDailyRewardAnimPlayed() -> void: _dailyRewardAnimPlayed = true
func getCurrentStreak() -> int: return _currentStreak
func setCurrentStreak(v: int) -> void:
	_currentStreak = v
	if _grandPrize:
		_grandPrize.setCurrentAccumulate(v)
func getMilestones() -> Array: return _milestones
func setMilestones(v: Array) -> void: _milestones = v
func getClaimedDay() -> int: return _claimedDay
func setClaimedDay(v: int) -> void: _claimedDay = v
func getDailyQuest() -> QuestInfo: return _dailyQuest
func setDailyQuest(v: QuestInfo) -> void: _dailyQuest = v
func getRestoreInfo() -> RestoreInfo: return _restoreInfo
func setRestoreInfo(v: RestoreInfo) -> void: _restoreInfo = v
func getUseDiamondCnt() -> int: return _useDiamondCnt
func setUseDiamondCnt(v: int) -> void: _useDiamondCnt = v
func getTopPercent() -> int: return _topPercent
func setTopPercent(v: int) -> void: _topPercent = v


## the 5 milestones around the current one (2 before)
func getShownMilestone() -> Array:
	var idx := -1
	for i in _milestones.size():
		if _milestones[i].getDay() <= _currentStreak:
			idx = i
	var start := maxi(idx - 2, 0)
	return _milestones.slice(start, start + 5)


func updateQuestProgress(v: int) -> void:
	if _dailyQuest:
		_dailyQuest.setCurrentValue(v)


func getLastUpdatedQuestProgress() -> int:
	if _lastUpdatedQuestProgress != null:
		return _lastUpdatedQuestProgress
	return _dailyQuest.getCurrentValue() if _dailyQuest else 0


func setLastUpdatedQuestProgress(v: int) -> void:
	_lastUpdatedQuestProgress = v


## cached per user
func getLastStreak() -> int:
	if _lastStreak == null:
		setLastStreak(int(UserData.getNumberFromKey(CACHE_LAST_STREAK, _currentStreak, true)))
	return _lastStreak


func setLastStreak(v: int) -> void:
	if v == _lastStreak:
		return
	_lastStreak = v
	UserData.setNumberFromKey(CACHE_LAST_STREAK, v, true)


func getLastShownStreak() -> int:
	if _lastShownStreak == null:
		setLastShownStreak(int(UserData.getNumberFromKey(CACHE_LAST_SHOWN_STREAK, 0, true)))
	return _lastShownStreak


func setLastShownStreak(v: int) -> void:
	if v == _lastShownStreak:
		return
	_lastShownStreak = v
	UserData.setNumberFromKey(CACHE_LAST_SHOWN_STREAK, v, true)


func updateLastShownStreakCache() -> void:
	setLastShownStreak(_currentStreak)


func setLastStreakIsCurrent() -> void:
	setLastStreak(_currentStreak)


## today's quest to claim, or a milestone reached and not claimed
func hasRedDot() -> bool:
	if _dailyQuest and _dailyQuest.canClaim():
		return true
	for m in _milestones:
		if m.getDay() > _claimedDay and m.getDay() <= _currentStreak:
			return true
	return false


## the milestones as event milestone data (id = index, accumulate = day) for StreakMPPopup; built once (as JS)
func getDataForMP() -> EventGrandPrizeData:
	if _grandPrize == null:
		var grandPrize := EventGrandPrizeData.new()
		grandPrize.setCurrentAccumulate(_currentStreak)
		var list := []
		for index in _milestones.size():
			var milestone: MilestoneInfo = _milestones[index]
			var eventMilestoneData := EventMilestoneData.new()
			eventMilestoneData.setID(index)
			eventMilestoneData.setGifts(milestone.getRewards().map(func(e): return EventGiftData.createWithData(e.getID(), e.getAmount())))
			eventMilestoneData.setAccumulate(milestone.getDay())
			list.append(eventMilestoneData)
		grandPrize.setMilestones(list)
		_grandPrize = grandPrize
	return _grandPrize


class MilestoneInfo extends RefCounted:
	var _day := 0
	var _rewards: Array = []  # RewardItemData

	func getDay() -> int: return _day
	func setDay(v: int) -> void: _day = v
	func getRewards() -> Array: return _rewards
	func setRewards(v: Array) -> void: _rewards = v

	static func fromProto(o: Dictionary) -> MilestoneInfo:
		var m := MilestoneInfo.new()
		m.setDay(int(o.get("day", 0)))
		m.setRewards(RewardItemData.createFromProtoObjectArr(o.get("rewards", [])))
		return m


## StreakWeekdayInfo.Status
const WEEKDAY_COMPLETED := 0
const WEEKDAY_MISSED := 1
const WEEKDAY_FREEZE := 2


class WeekdayInfo extends RefCounted:
	var _reward: RewardItemData = null
	var _status := 0

	func getReward() -> RewardItemData: return _reward
	func setReward(v: RewardItemData) -> void: _reward = v
	func getStatus() -> int: return _status
	func setStatus(v: int) -> void: _status = v
	func isCompleted() -> bool: return _status == StreakData.WEEKDAY_COMPLETED
	func isMissed() -> bool: return _status == StreakData.WEEKDAY_MISSED
	func isFreeze() -> bool: return _status == StreakData.WEEKDAY_FREEZE

	static func fromProto(o: Dictionary) -> WeekdayInfo:
		var w := WeekdayInfo.new()
		w.setReward(RewardItemData.createFromProtoObject(o.get("reward", {}) if o.get("reward") else {}))
		w.setStatus(int(o.get("status", 0)))
		return w


class QuestInfo extends RefCounted:
	var _questAction := 0
	var _currentValue := 0
	var _targetValue := 0
	var _isClaimed := false
	var _reward: RewardItemData = null
	var _weekDays: Array = []  # WeekdayInfo
	var _currentWeekDay := 0

	func getQuestAction() -> int: return _questAction
	func setQuestAction(v: int) -> void: _questAction = v
	func getCurrentValue() -> int: return _currentValue
	func setCurrentValue(v: int) -> void: _currentValue = v
	func getTargetValue() -> int: return _targetValue
	func setTargetValue(v: int) -> void: _targetValue = v
	func isClaimed() -> bool: return _isClaimed
	func setIsClaimed(v: bool) -> void: _isClaimed = v
	func getReward() -> RewardItemData: return _reward
	func setReward(v: RewardItemData) -> void: _reward = v
	func getWeekDays() -> Array: return _weekDays
	func setWeekDays(v: Array) -> void: _weekDays = v
	func getCurrentWeekDay() -> int: return _currentWeekDay
	func setCurrentWeekDay(v: int) -> void: _currentWeekDay = v
	func isCompleted() -> bool: return _currentValue >= _targetValue
	func canClaim() -> bool: return isCompleted() and not isClaimed()

	static func fromProto(o: Dictionary) -> QuestInfo:
		var q := QuestInfo.new()
		q.setQuestAction(int(o.get("questType", 0)))
		q.setTargetValue(int(o.get("required", 0)))
		q.setCurrentValue(int(o.get("current", 0)))
		q.setIsClaimed(bool(o.get("isClaimed", false)))
		q.setReward(RewardItemData.createFromProtoObject(o.get("reward", {}) if o.get("reward") else {}))
		var days := []
		for w in o.get("weekDays", []):
			days.append(WeekdayInfo.fromProto(w))
		q.setWeekDays(days)
		q.setCurrentWeekDay(int(o.get("currentWeekDay", 0)))
		return q


class RestoreInfo extends RefCounted:
	var _requiredDiamond := 0
	var _expiredSeconds := 0
	var _checkpointStreak := 0
	var _missedDays := 0

	func getRequiredDiamond() -> int: return _requiredDiamond
	func setRequiredDiamond(v: int) -> void: _requiredDiamond = v
	func getExpiredSeconds() -> int: return _expiredSeconds
	func setExpiredSeconds(v: int) -> void: _expiredSeconds = v
	func getCheckpointStreak() -> int: return _checkpointStreak
	func setCheckpointStreak(v: int) -> void: _checkpointStreak = v
	func getMissedDays() -> int: return _missedDays
	func setMissedDays(v: int) -> void: _missedDays = v

	static func fromProto(o) -> RestoreInfo:
		var r := RestoreInfo.new()
		if o is Dictionary:
			r.setRequiredDiamond(int(o.get("requiredDiamond", 0)))
			r.setExpiredSeconds(int(o.get("expiredSeconds", 0)))
			r.setCheckpointStreak(int(o.get("checkpointStreak", 0)))
			r.setMissedDays(int(o.get("missedDays", 0)))
		return r
