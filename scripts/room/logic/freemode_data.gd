## FreemodeData — src/game/room/logic/data/FreemodeData.js: the item collector milestones of the session
## (MilestoneData per item, the accumulated score) and the items collected in this session.
## TODO(GĐ2): caught fish / achievements of the session summary, activating buffs, conflict item config
class_name FreemodeData
extends RefCounted

static var _inst: FreemodeData = null

var _milestones: Array = []  # MilestoneData
var _milestoneScore := 0.0
var _collectedItems: Array = []  # {id, amount}
var _removeTimers: Dictionary = {}  # itemID -> SceneTreeTimer


static func getInstance() -> FreemodeData:
	if _inst == null:
		_inst = FreemodeData.new()
	return _inst


## addMilestone(itemID, scores, expiredAt): expiredAt (unix seconds) removes it then
func addMilestone(itemID: int, scores: Array, expiredAt: float = 0) -> void:
	var m := getMilestone(itemID)
	if m:
		m.setScores(scores)
	else:
		_milestones.append(MilestoneData.new(itemID, scores))
	_scheduleMilestoneRemoval(itemID, expiredAt)


func removeMilestone(itemID: int) -> void:
	_removeTimers.erase(itemID)
	_milestones = _milestones.filter(func(m): return m.getItemID() != itemID)
	if RoomScene.instance:
		RoomScene.instance.removeItemCollectMilestone(itemID)


func _scheduleMilestoneRemoval(itemID: int, expiredAt: float) -> void:
	_removeTimers.erase(itemID)
	if expiredAt <= 0:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var t := tree.create_timer(maxf(0, expiredAt - Time.get_unix_time_from_system()))
	_removeTimers[itemID] = t
	t.timeout.connect(func():
		if _removeTimers.get(itemID) == t:
			removeMilestone(itemID))


func getMilestones() -> Array: return _milestones


func getMilestone(itemID: int) -> MilestoneData:
	for m in _milestones:
		if m.getItemID() == itemID:
			return m
	return null


func setMilestoneScore(score: float) -> void: _milestoneScore = score
func getMilestoneScore() -> float: return _milestoneScore


## clearOnLogin (RoomModule keeps the session count)
func clearOnLogin() -> void:
	_removeTimers.clear()
	_milestones = []
	_milestoneScore = 0
	resetSessionData()


## resetSessionData: before entering free mode or login
## TODO(GĐ2): PopupRuleManager.clearSession
func resetSessionData() -> void:
	_collectedItems = []


func getCollectedItem(id: int) -> Variant:
	for it in _collectedItems:
		if it["id"] == id:
			return it
	return null


## collectItem(id, amount)
## TODO(GĐ3): EVENT_27_TOKEN / EVENT_32_TOKEN -> Event27Manager earnToken
func collectItem(id: int, amount: float = 1) -> void:
	var it = getCollectedItem(id)
	if it:
		it["amount"] += amount
	else:
		_collectedItems.append({"id": id, "amount": amount})


func getCollectedItems() -> Array: return _collectedItems


## MilestoneData — src/game/room/logic/data/MilestoneData.js: the scores where the item is reached
class MilestoneData:
	var _itemID := 0
	var _scores: Array = []

	func _init(itemID: int, scores: Array) -> void:
		_itemID = itemID
		_scores = scores

	func setScores(scores: Array) -> void: _scores = scores
	func getItemID() -> int: return _itemID
	func getScores() -> Array: return _scores

	## score / milestone score for each milestone (a 0 milestone = reached)
	func getPercents(score: float) -> Array:
		var out := []
		for s in _scores:
			out.append(1.0 if not s else score / float(s))
		return out
