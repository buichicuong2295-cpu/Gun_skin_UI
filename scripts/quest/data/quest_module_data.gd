## QuestModuleData — ported from src/game/quest/data/QuestModuleData.js
class_name QuestModuleData
extends RefCounted

static var _instance: QuestModuleData = null

var listQuests: Array = []  # Quest
var claimingQuestId := -111
var ticketForRenew := -1
var weekly := 0
var max1 := 0
var max2 := 0
var listGift: Array = []  # {"id", "amount"}
var remainOfRefresh := 0
var numOfRefresh := 0
var _cost := 0
var _unit: int = ItemConstants.ITEM_ID.GEM


static func getInstance() -> QuestModuleData:
	if _instance == null:
		_instance = QuestModuleData.new()
	return _instance


func reset() -> void:
	listQuests = []
	claimingQuestId = -111
	ticketForRenew = -1
	weekly = 0
	max1 = 0
	max2 = 0
	listGift = []
	_cost = 0
	_unit = ItemConstants.ITEM_ID.GEM
	remainOfRefresh = 0
	numOfRefresh = 0


func getClaimingQuestId() -> int:
	return claimingQuestId


func setClaimingQuestId(id: int) -> void:
	claimingQuestId = id


func getListQuests() -> Array:
	return listQuests


## quests not claimed yet
func getShownQuests() -> Array:
	return listQuests.filter(func(q): return q.getStatus() != QuestConstants.QUEST_STATUS.CLAIMED)


func clearListQuests() -> void:
	listQuests = []


func getIndexOfQuest(id: int) -> int:
	for i in listQuests.size():
		if listQuests[i] and listQuests[i].getId() == id:
			return i
	return -111


func getQuest(id: int) -> Quest:
	var i := getIndexOfQuest(id)
	return listQuests[i] if i >= 0 else null


## replaces a known quest (keeping its type) or appends
func updateQuest(item: Quest) -> void:
	var i := getIndexOfQuest(item.getId())
	if i >= 0:
		var t: int = listQuests[i].type
		listQuests[i] = item
		item.type = t
	else:
		listQuests.append(item)


func removeQuest(id: int) -> bool:
	var i := getIndexOfQuest(id)
	if i < 0:
		return false
	listQuests.remove_at(i)
	return true


## finished first, then special, then more rewards, then more progress
func sortListQuests() -> void:
	listQuests.sort_custom(func(a: Quest, b: Quest) -> bool:
		if a.isFinished() != b.isFinished():
			return a.isFinished()
		if a.isSpecial() != b.isSpecial():
			return a.isSpecial()
		if a.getListItems().size() != b.getListItems().size():
			return a.getListItems().size() > b.getListItems().size()
		return a.getCurrentProcess() > b.getCurrentProcess())


func hasRedDot() -> bool:
	for q in listQuests:
		if q and q.isFinished():
			return true
	return false


func setTicketForRenew(ticket: int) -> void:
	ticketForRenew = ticket


func getTicketForRenew() -> int:
	return ticketForRenew


func setDataWeekly(p_weekly: int, p_max1: int, p_max2: int) -> void:
	weekly = p_weekly
	max1 = p_max1
	max2 = p_max2


func haveIncompleteQuest() -> bool:
	for q in listQuests:
		if q and not q.isFinished():
			return true
	return false


func setListGift(gifts: Array) -> void:
	listGift = gifts


func getListGift() -> Array:
	return listGift


func setQuickFinishCost(cost: int, unit: int) -> void:
	_cost = cost
	_unit = unit


func getQuickFinishCost() -> int:
	return _cost


func getQuickFinishUnit() -> int:
	return _unit


func hasReward(itemId: int) -> bool:
	for q in listQuests:
		if q.hasItem(itemId):
			return true
	return false
