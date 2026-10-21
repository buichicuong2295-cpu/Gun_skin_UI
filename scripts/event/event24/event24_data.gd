## Event24Data — ported from src/game/event/event24/data/Event24Data.js (+ Event24Constants.js, Event24Action.js,
## Event24Quest.js (ActionStep), Event24Milestone.js, Event24MilestoneGift.js as inner classes): the "pass" event. Actions
## (event13 action quests, several steps each) give gold + action points; action points unlock milestones, each
## with a free gift and a pass gift (pass gifts need the bought pass).
class_name Event24Data
extends RootEventData

## ica.protocol.event24.Status (+ the client-only Lock / LockBright gift states)
const STATUS := {Progress = 0, Pass = 1, Done = 2, Lock = -1, LockBright = -2}
## ica.protocol.event24.MilestoneType
const MILESTONE_TYPE := {Free = 0, Pass = 1}

var _actions: Array = []  # Action[]
var _milestones: Array = []  # Milestone[]
var _currentActionPoint: float = 0
var _claimedMilestoneIds := {}  # {MILESTONE_TYPE: id}
var _isUnlockedPass := false
var _unlockPrice: float = 0


func _init() -> void:
	resetData()


func clearLogin() -> void:
	super()
	resetData()


func resetData() -> void:
	_actions = []
	_milestones = []
	_currentActionPoint = 0
	_claimedMilestoneIds = {}
	_isUnlockedPass = false


func getActions() -> Array: return _actions
func setActions(v: Array) -> void: _actions = v
func getIsUnlockedPass() -> bool: return _isUnlockedPass


func setIsUnlockedPass(v: bool, shouldUpdateMilestone: bool = false) -> void:
	_isUnlockedPass = v
	if shouldUpdateMilestone:
		updateMilestoneState()


func getMilestones() -> Array: return _milestones
func setMilestones(v: Array) -> void: _milestones = v


func updateMilestoneState() -> void:
	var claimedFreeId: int = _claimedMilestoneIds.get(MILESTONE_TYPE.Free, 0)
	var claimedPassId: int = _claimedMilestoneIds.get(MILESTONE_TYPE.Pass, 0)
	for m in _milestones:
		var id: int = m.getMilestoneId()
		var need: float = m.getActionPointToFinish()
		if id <= claimedFreeId:
			m.setGiftState(MILESTONE_TYPE.Free, STATUS.Done)
		elif need <= _currentActionPoint:
			m.setGiftState(MILESTONE_TYPE.Free, STATUS.Pass)
		else:
			m.setGiftState(MILESTONE_TYPE.Free, STATUS.Progress)
		if not _isUnlockedPass:
			m.setGiftState(MILESTONE_TYPE.Pass, STATUS.Lock)
			continue
		if id <= claimedPassId:
			m.setGiftState(MILESTONE_TYPE.Pass, STATUS.Done)
		elif need <= _currentActionPoint:
			m.setGiftState(MILESTONE_TYPE.Pass, STATUS.Pass)
		else:
			m.setGiftState(MILESTONE_TYPE.Pass, STATUS.Progress)


## the pass gifts of milestones 0..toIndex, merged (ItemUtils.mergeItems)
func getPayGifts(toIndex: int = -1) -> Array:
	if toIndex <= 0:  # JS: toIndex || length - 1
		toIndex = _milestones.size() - 1
	var gifts := []
	for i in toIndex + 1:
		for g in _milestones[i].getGifts(MILESTONE_TYPE.Pass):
			gifts.append(g.clone())
	return _mergeGifts(gifts)


## ItemUtils.mergeItems: same id -> amounts summed (first instance kept)
static func _mergeGifts(gifts: Array) -> Array:
	var out := []
	var byId := {}
	for g in gifts:
		if byId.has(g.getID()):
			byId[g.getID()].setAmount(byId[g.getID()].getAmount() + g.getAmount())
		else:
			byId[g.getID()] = g
			out.append(g)
	return out


func addActionPoint(v: float) -> void: _currentActionPoint += v
func getCurrentActionPoint() -> float: return _currentActionPoint
func setCurrentActionPoint(v: float) -> void: _currentActionPoint = v
func setClaimedMilestoneId(type: int, v: int) -> void: _claimedMilestoneIds[type] = v


func getMinClaimedId() -> int:
	var minId := _milestones.size()
	for key in _claimedMilestoneIds:
		if key == MILESTONE_TYPE.Pass and not _isUnlockedPass:
			continue
		var id: int = _claimedMilestoneIds[key]
		if id >= 0 and id < minId:
			minId = id
	return minId


func getUnlockPrice() -> float: return _unlockPrice
func setUnlockPrice(v: float) -> void: _unlockPrice = v


func getActionById(actionId: int) -> Action:
	for a in _actions:
		if a.getActionId() == actionId:
			return a
	return null


func claimAction(actionId: int) -> ActionStep:
	var action := getActionById(actionId)
	if not action:
		return null
	var quest := action.getQuestToShow()
	if quest:
		quest.setQuestStatus(STATUS.Done)
	return quest


func claimAllAction() -> void:
	for a in _actions:
		a.claimAllFinishQuests()


func updateActionPoint(v: float) -> void:
	_currentActionPoint = v
	updateMilestoneState()


func claimMilestone(type: int, milestoneId: int) -> void:
	_claimedMilestoneIds[type] = milestoneId
	updateMilestoneState()


func hasReddot() -> bool:
	return hasFinishedActionOrMilestone()


func hasFinishedActionOrMilestone() -> bool:
	return hasFinishedMilestone() or hasFinishedAction()


func hasFinishedMilestone() -> bool:
	return _milestones.any(func(m): return m.hasFinishedGift())


func hasFinishedAction() -> bool:
	return _actions.any(func(a): return a.isFinished())


func getMaxLevel() -> int:
	return _milestones.size()


func updateActionAmount(actionId: int, newAmount: float) -> void:
	var action := getActionById(actionId)
	if action:
		action.updateCurrentAmount(newAmount)


func isAvailableWithPrice(price: float) -> bool:
	return _unlockPrice <= price


# ──────────────────────── Event24Quest (one step of an action) ────────────────────────

class ActionStep extends RefCounted:
	var _currentAmount: float = 0
	var _amountToFinish: float = 0
	var _goldReward: float = 0
	var _actionPointReward: float = 0
	var _questStatus := 0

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
			setQuestStatus(STATUS.Pass)

	## flat event24.QuestMilestone {require, gold, actionPoint, status}
	static func createFromFlatObject(o: Dictionary) -> ActionStep:
		var q := ActionStep.new()
		q.setAmountToFinish(float(o.get("require", 0)))
		q.setGoldReward(float(o.get("gold", 0)))
		q.setActionPointReward(float(o.get("actionPoint", 0)))
		q.setQuestStatus(int(o.get("status", 0)))
		return q


# ──────────────────────── Event24Action ────────────────────────

class Action extends RefCounted:
	var _actionId := 0
	var _currentAmount: float = 0
	var _quests: Array = []  # ActionStep[]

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
	func setQuests(v: Array) -> void: _quests = v

	func getState() -> int:
		if isClaimed():
			return STATUS.Done
		if isFinished():
			return STATUS.Pass
		return STATUS.Progress

	func isClaimed() -> bool:
		return not _quests.any(func(q): return q.getQuestStatus() != STATUS.Done)

	## the first step not done (the last one when all are done)
	func getQuestToShow() -> ActionStep:
		var result: ActionStep = _quests[0] if not _quests.is_empty() else null
		for q in _quests:
			result = q
			if q.getQuestStatus() != STATUS.Done:
				break
		return result

	## a step finished but not claimed
	func isFinished() -> bool:
		return _quests.any(func(q): return q.getQuestStatus() == STATUS.Pass)

	func getPercent() -> float:
		var q := getQuestToShow()
		return q.getPercent() if q else 0.0

	func getMilestoneToFinish() -> float:
		var q := getQuestToShow()
		return q.getAmountToFinish() if q else 0.0

	func getGoldReward() -> float:
		var q := getQuestToShow()
		return q.getGoldReward() if q else 0.0

	func getActionPointReward() -> float:
		var q := getQuestToShow()
		return q.getActionPointReward() if q else 0.0

	func claimAllFinishQuests() -> void:
		for q in _quests:
			if q.getQuestStatus() == STATUS.Pass:
				q.setQuestStatus(STATUS.Done)

	## flat event24.ActionStep {id, current, milestones}
	static func createFromFlatObject(o: Dictionary) -> Action:
		var a := Action.new()
		a.setActionId(int(o.get("id", 0)))
		var quests := []
		for q in o.get("milestones", []):
			quests.append(ActionStep.createFromFlatObject(q))
		a.setQuests(quests)
		a.setCurrentAmount(float(o.get("current", 0)))
		return a


# ──────────────────────── Event24MilestoneGift ────────────────────────

class MilestoneGift extends RewardItemData:
	var _status := 0

	func getStatus() -> int: return _status
	func setStatus(v: int) -> void: _status = v

	func clone() -> MilestoneGift:
		var g := MilestoneGift.new()
		g.setID(getID())
		g.setAmount(getAmount())
		g.setStatus(getStatus())
		return g

	## common.DataGift {itemId, amount}
	static func createFromFlatObject(o: Dictionary) -> MilestoneGift:
		var g := MilestoneGift.new()
		g.setID(int(o.get("itemId", 0)))
		g.setAmount(float(o.get("amount", 0)))
		return g


# ──────────────────────── Event24Milestone ────────────────────────

class Milestone extends RefCounted:
	var _milestoneId := -1
	var _actionPointToFinish: float = 0
	var _rewards := {}  # {MILESTONE_TYPE: MilestoneGift[]}

	func getMilestoneId() -> int: return _milestoneId
	func setMilestoneId(v: int) -> void: _milestoneId = v
	func getActionPointToFinish() -> float: return _actionPointToFinish
	func setActionPointToFinish(v: float) -> void: _actionPointToFinish = v
	func setGifts(type: int, gifts: Array) -> void: _rewards[type] = gifts
	func getGifts(type: int) -> Array: return _rewards.get(type, [])

	func setGiftState(type: int, state: int) -> void:
		for g in getGifts(type):
			g.setStatus(state)

	func getFreeGiftState() -> int:
		var gifts := getGifts(MILESTONE_TYPE.Free)
		return gifts[0].getStatus() if not gifts.is_empty() else STATUS.Progress

	func getGiftState(type: int) -> int:
		var gifts := getGifts(type)
		return gifts[0].getStatus() if not gifts.is_empty() else STATUS.Progress

	func _hasFinishedGiftType(type: int) -> bool:
		return getGifts(type).any(func(g): return g.getStatus() == STATUS.Pass)

	func hasFinishedGift() -> bool:
		return _hasFinishedGiftType(MILESTONE_TYPE.Free) or _hasFinishedGiftType(MILESTONE_TYPE.Pass)

	## flat event24.Milestone {id, require, freeGifts, passGifts}
	static func createFromFlatObject(o: Dictionary) -> Milestone:
		var m := Milestone.new()
		m.setMilestoneId(int(o.get("id", 0)))
		m.setActionPointToFinish(float(o.get("require", 0)))
		var free := []
		for g in o.get("freeGifts", []):
			free.append(MilestoneGift.createFromFlatObject(g))
		var paid := []
		for g in o.get("passGifts", []):
			paid.append(MilestoneGift.createFromFlatObject(g))
		m.setGifts(MILESTONE_TYPE.Free, free)
		m.setGifts(MILESTONE_TYPE.Pass, paid)
		return m
