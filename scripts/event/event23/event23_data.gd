## Event23Data — ported from src/game/event/event23/data/Event23Data.js (+ Event23Constants.js, Event23Action.js,
## Event23Quest.js, Event23Milestone.js as inner classes). Daily quests by day (an action = the same goal over the
## days, one quest per day), action points from the quests fill the milestones.
## Day indexes are 0-based (the server's day / milestone id - NormalizeDayIndex).
class_name Event23Data
extends RootEventData

## ica.protocol.event23.ClaimType / Status
const CLAIM_TYPE := {Quest = 0, Milestone = 1, All = 2}
const QUEST_STATUS := {Block = 0, Pass = 1, Done = 2}
const NORMALIZE_DAY_INDEX := 1

var _actions: Array = []  # Action[]
var _days: Array = []
var _maxDayIndex := -1
var _milestones: Array = []  # Milestone[]
var _currentDayIndex := -1
var _currentActionPoint := 0.0
var _claimedMilestoneIndex := -1


func _init() -> void:
	resetData()


func clearLogin() -> void:
	super()
	resetData()


func resetData() -> void:
	_actions = []
	_days = []
	_milestones = []
	_currentDayIndex = -1
	_currentActionPoint = 0
	_claimedMilestoneIndex = -1


func getActions() -> Array: return _actions


func setActions(value: Array) -> void:
	_actions = value
	calcDayCnt()


## the days having a quest (sorted), the last one
func calcDayCnt() -> void:
	var daySet := {}
	var maxDay := -1
	for action in _actions:
		for quest in action.getQuests():
			var day: int = quest.getDayIndex()
			maxDay = max(maxDay, day)
			daySet[day] = true
	_days = daySet.keys()
	_days.sort()
	_maxDayIndex = maxDay


func getDays() -> Array: return _days
func getCurrentDayIndex() -> int: return mini(_currentDayIndex, _maxDayIndex)
func setCurrentDayIndex(v: int) -> void: _currentDayIndex = v
func getMilestones() -> Array: return _milestones
func setMilestones(v: Array) -> void: _milestones = v
func addActionPoint(v: float) -> void: _currentActionPoint += v
func getCurrentActionPoint() -> float: return _currentActionPoint
func setCurrentActionPoint(v: float) -> void: _currentActionPoint = v
func getClaimedMilestoneIndex() -> int: return _claimedMilestoneIndex
func setClaimedMilestoneIndex(v: int) -> void: _claimedMilestoneIndex = v


func updateMilestoneState() -> void:
	for m in _milestones:
		if m.getMilestoneId() <= _claimedMilestoneIndex:
			m.setMilestoneState(QUEST_STATUS.Done)
		elif m.getActionPointToFinish() <= _currentActionPoint:
			m.setMilestoneState(QUEST_STATUS.Pass)
		else:
			m.setMilestoneState(QUEST_STATUS.Block)


func getCurrentMilestone() -> Milestone:
	for m in _milestones:
		if m.getMilestoneState() != QUEST_STATUS.Done:
			return m
	return null


func getActionsByDay(day: int) -> Array:
	return _actions.filter(func(a): return a.hasDay(day))


func canClaimChestActionPoint() -> bool:
	var m := getCurrentMilestone()
	return m != null and _currentActionPoint >= m.getActionPointToFinish()


func getActionById(actionId: int) -> Action:
	for a in _actions:
		if a.getActionId() == actionId:
			return a
	return null


func claimAction(actionId: int, day: int) -> DayQuest:
	var action := getActionById(actionId)
	if not action:
		return null
	var quest := action.getQuestToShow(day)
	if quest:
		quest.setQuestStatus(QUEST_STATUS.Done)
	return quest


## every finished quest, then the passed milestones in a row
func claimAllAction() -> void:
	for a in _actions:
		a.claimAllFinishQuests()
	for i in _milestones.size():
		var m: Milestone = _milestones[i]
		var state := m.getMilestoneState()
		if state == QUEST_STATUS.Block:
			break
		if state == QUEST_STATUS.Pass:
			_claimedMilestoneIndex = i
			m.setMilestoneState(QUEST_STATUS.Done)


func updateActionPoint(actionPoint: float) -> void:
	_currentActionPoint = actionPoint
	updateMilestoneState()


func claimMilestone(milestoneIndex: int) -> void:
	_claimedMilestoneIndex = milestoneIndex
	updateMilestoneState()


func hasReddot() -> bool:
	return hasFinishedActionOrMilestone()


func hasFinishedActionOrMilestone() -> bool:
	return hasFinishedMilestone() or hasFinishedAction()


func hasFinishedMilestone() -> bool:
	return _milestones.any(func(m): return m.getMilestoneState() == QUEST_STATUS.Pass)


func hasFinishedAction() -> bool:
	for day in range(0, _currentDayIndex + 1):
		for a in _actions:
			if a.isFinished(day):
				return true
	return false


func hasFinishedActionInDay(day: int) -> bool:
	return _actions.any(func(a): return a.isFinished(day))


func isLocked(day: int) -> bool:
	return day > _currentDayIndex


func updateActionAmount(actionId: int, newAmount: float) -> void:
	var action := getActionById(actionId)
	if action:
		action.updateCurrentAmount(newAmount)


# ──────────────────────── Event23Quest ────────────────────────

class DayQuest extends RefCounted:
	var _dayIndex := 0
	var _currentAmount := 0.0
	var _amountToFinish := 0.0
	var _goldReward := 0.0
	var _actionPointReward := 0.0
	var _questStatus := 0

	func getDayIndex() -> int: return _dayIndex
	func setDayIndex(v: int) -> void: _dayIndex = v
	func getCurrentAmount() -> float: return _currentAmount
	func setCurrentAmount(v: float) -> void: _currentAmount = v
	func getAmountToFinish() -> float: return _amountToFinish
	func setAmountToFinish(v: float) -> void: _amountToFinish = v
	func getGoldReward() -> float: return _goldReward
	func setGoldReward(v: float) -> void: _goldReward = v
	func getActionPointReward() -> float: return _actionPointReward
	func setActionPointReward(v: float) -> void: _actionPointReward = v
	func getQuestStatus() -> int: return _questStatus
	func setQuestStatus(v: int) -> void: _questStatus = v

	func getPercent() -> float:
		return _currentAmount / _amountToFinish * 100 if _amountToFinish != 0 else 0.0

	func updateCurrentAmount(v: float) -> void:
		setCurrentAmount(v)
		if _currentAmount > _amountToFinish:
			setQuestStatus(Event23Data.QUEST_STATUS.Pass)

	## ica.protocol.event23.QuestDetail {day, require, gold, actionPoint, status}
	static func createFromFlatObject(obj: Dictionary) -> DayQuest:
		var q := DayQuest.new()
		q.setDayIndex(int(obj.get("day", 0)) - Event23Data.NORMALIZE_DAY_INDEX)
		q.setAmountToFinish(float(obj.get("require", 0)))
		q.setGoldReward(float(obj.get("gold", 0)))
		q.setActionPointReward(float(obj.get("actionPoint", 0)))
		q.setQuestStatus(int(obj.get("status", 0)))
		return q


# ──────────────────────── Event23Action ────────────────────────

class Action extends RefCounted:
	var _actionId := 0
	var _currentAmount := 0.0
	var _quests: Array = []  # DayQuest[]
	var _questsByDay := {}

	func getActionId() -> int: return _actionId
	func setActionId(v: int) -> void: _actionId = v
	func getCurrentAmount() -> float: return _currentAmount

	func setCurrentAmount(v: float) -> void:
		_currentAmount = v
		for q in _quests:
			q.setCurrentAmount(v)

	func updateCurrentAmount(v: float) -> void:
		_currentAmount = v
		for q in _quests:
			q.updateCurrentAmount(v)

	func getQuests() -> Array: return _quests

	func setQuests(v: Array) -> void:
		_quests = v
		_questsByDay = {}
		for q in _quests:
			var day: int = q.getDayIndex()
			if not _questsByDay.has(day):
				_questsByDay[day] = []
			_questsByDay[day].append(q)

	func hasDay(day: int) -> bool:
		return _questsByDay.has(day)

	func _questsOf(day: int) -> Array:
		return _questsByDay.get(day, _quests)

	## a future day is blocked; claimed -> Done; a finished quest -> Pass
	func getState(day: int) -> int:
		var currentDay := Event23Manager.getInstance().getData().getCurrentDayIndex()
		if day > currentDay:
			return Event23Data.QUEST_STATUS.Block
		if isClaimed(day):
			return Event23Data.QUEST_STATUS.Done
		if isFinished(day):
			return Event23Data.QUEST_STATUS.Pass
		return Event23Data.QUEST_STATUS.Block

	func isClaimed(day: int) -> bool:
		return _questsOf(day).all(func(q): return q.getQuestStatus() == Event23Data.QUEST_STATUS.Done)

	## the first quest not done (the last one when every quest is done)
	func getQuestToShow(day: int) -> DayQuest:
		var quests := _questsOf(day)
		var result: DayQuest = quests[0] if not quests.is_empty() else null
		for q in quests:
			result = q
			if q.getQuestStatus() != Event23Data.QUEST_STATUS.Done:
				break
		return result

	## a quest finished but not claimed
	func isFinished(day: int) -> bool:
		return _questsOf(day).any(func(q): return q.getQuestStatus() == Event23Data.QUEST_STATUS.Pass)

	func getPercent(day: int) -> float:
		var q := getQuestToShow(day)
		return q.getPercent() if q else 0.0

	func getMilestoneToFinish(day: int) -> float:
		var q := getQuestToShow(day)
		return q.getAmountToFinish() if q else 0.0

	func getGoldReward(day: int) -> float:
		var q := getQuestToShow(day)
		return q.getGoldReward() if q else 0.0

	func getActionPointReward(day: int) -> float:
		var q := getQuestToShow(day)
		return q.getActionPointReward() if q else 0.0

	func claimAllFinishQuests() -> void:
		for q in _quests:
			if q.getQuestStatus() == Event23Data.QUEST_STATUS.Pass:
				q.setQuestStatus(Event23Data.QUEST_STATUS.Done)

	## ica.protocol.event23.DailyQuest {id, current, quests}
	static func createFromFlatObject(obj: Dictionary) -> Action:
		var a := Action.new()
		a.setActionId(int(obj.get("id", 0)))
		var quests := []
		for q in obj.get("quests", []):
			quests.append(DayQuest.createFromFlatObject(q))
		a.setQuests(quests)
		a.setCurrentAmount(float(obj.get("current", 0)))
		return a


# ──────────────────────── Event23Milestone ────────────────────────

class Milestone extends RefCounted:
	var _milestoneId := 0
	var _actionPointToFinish := 0.0
	var _milestoneGifts: Array = []  # RewardItemData[]
	var _milestoneState: int = Event23Data.QUEST_STATUS.Block

	func getMilestoneId() -> int: return _milestoneId
	func setMilestoneId(v: int) -> void: _milestoneId = v
	func getActionPointToFinish() -> float: return _actionPointToFinish
	func setActionPointToFinish(v: float) -> void: _actionPointToFinish = v
	func getMilestoneGifts() -> Array: return _milestoneGifts
	func setMilestoneGifts(v: Array) -> void: _milestoneGifts = v
	func getMilestoneState() -> int: return _milestoneState
	func setMilestoneState(v: int) -> void: _milestoneState = v

	## ica.protocol.event23.Milestone {id, require, gifts}
	static func createFromFlatObject(obj: Dictionary) -> Milestone:
		var m := Milestone.new()
		m.setMilestoneId(int(obj.get("id", 0)) - Event23Data.NORMALIZE_DAY_INDEX)
		m.setActionPointToFinish(float(obj.get("require", 0)))
		m.setMilestoneGifts(RewardItemData.createFromFlatObjectArr(obj.get("gifts", [])))
		return m
