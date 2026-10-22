## GuildQuestData — ported from src/game/guild/data/GuildQuestData.js
## My guild quests: the list, the one I'm doing, daily count / limit, refresh time, offer coupons left, extra rewards.
class_name GuildQuestData
extends RefCounted

var _quests: Array = []  # GuildQuestItemData
var _doingQuest: GuildQuestItemData = null
var _limitPerDay := 0
var _dailyCount := 0
var _refreshTime := 0.0
var _remainAvailableOfferCoupon := 0
var _extraRewards: Array = []  # ica.proto.common.DataGift dicts


func getQuests() -> Array: return _quests
func setQuests(value: Array) -> void: _quests = value


func getQuestById(questId: int) -> GuildQuestItemData:
	for q in _quests:
		if q.getQuestId() == questId:
			return q
	return null


func updateQuestProgress(questId: int, currentProgress: float) -> GuildQuestItemData:
	var quest := getQuestById(questId)
	if quest:
		quest.setCurrentProgress(currentProgress)
	return quest


func claimQuest() -> GuildQuestItemData:
	if _doingQuest == null:
		return null
	var current := _doingQuest
	_doingQuest = null
	return popQuestById(current.getQuestId())


func getDoingQuest() -> GuildQuestItemData: return _doingQuest
func setDoingQuest(value: GuildQuestItemData) -> void: _doingQuest = value


func startDoingQuest(questId: int, expiredTime: float) -> GuildQuestItemData:
	_dailyCount += 1
	var quest := getQuestById(questId)
	if quest == null:
		return null
	quest.setExpiredTime(expiredTime)
	_doingQuest = quest
	return quest


func cancelQuest() -> GuildQuestItemData:
	if _doingQuest == null:
		return null
	var current := _doingQuest
	_doingQuest = null
	return popQuestById(current.getQuestId())


func popQuestById(questId: int) -> GuildQuestItemData:
	for i in _quests.size():
		if _quests[i].getQuestId() == questId:
			var q: GuildQuestItemData = _quests[i]
			_quests.remove_at(i)
			return q
	return null


func getLimitPerDay() -> int: return _limitPerDay
func setLimitPerDay(value: int) -> void: _limitPerDay = value
func getDailyCount() -> int: return _dailyCount
func setDailyCount(value: int) -> void: _dailyCount = value
func getRefreshTime() -> float: return _refreshTime
func setRefreshTime(value: float) -> void: _refreshTime = value


func hasCompletedQuest() -> bool:
	return _quests.any(func(q): return q.isCompleted())


func hasAvailableQuest() -> bool:
	return _quests.size() > 0 and _dailyCount < _limitPerDay


func clearQuests() -> void:
	_doingQuest = null
	_quests = []


func getRemainAvailableOfferCoupon() -> int: return _remainAvailableOfferCoupon
func setRemainAvailableOfferCoupon(value: int) -> void: _remainAvailableOfferCoupon = value


func decreaseRemainAvailableOfferCoupon() -> void:
	if _remainAvailableOfferCoupon > 0:
		_remainAvailableOfferCoupon -= 1


func getExtraRewards() -> Array: return _extraRewards
func setExtraRewards(value: Array) -> void: _extraRewards = value
