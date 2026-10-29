## FreemodeData — src/game/room/logic/data/FreemodeData.js: the item collector milestones of the session
## (MilestoneData per item, the accumulated score) and the items collected in this session.
## The buff items in use (ItemBuff, from PROPHECY_USE_BUFF), the auto-use ones and the buffs that exclude each other.
class_name FreemodeData
extends RefCounted

static var _inst: FreemodeData = null

var _milestones: Array = []  # MilestoneData
var _milestoneScore := 0.0
var _collectedItems: Array = []  # {id, amount}
var _caughtFish: Array = []  # {id, amount}: the counted bosses caught this session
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
func resetSessionData() -> void:
	_caughtFish = []
	_collectedItems = []
	_achievementFinished = []
	_activatingBuffs = {}
	PopupRuleManager.clearSession()


func getCaughtFish(id: int) -> Variant:
	for f in _caughtFish:
		if f["id"] == id:
			return f
	return null


func catchFish(id: int, amount: float = 1) -> void:
	var f = getCaughtFish(id)
	if f:
		f["amount"] += amount
	else:
		_caughtFish.append({"id": id, "amount": amount})


func getAllCaughtFish() -> Array: return _caughtFish


func getCollectedItem(id: int) -> Variant:
	for it in _collectedItems:
		if it["id"] == id:
			return it
	return null


## collectItem(id, amount); EVENT_27_TOKEN / EVENT_32_TOKEN (event 32 = event 27's Samurai theme) -> Event27Data.earnToken
func collectItem(id: int, amount: float = 1) -> void:
	var it = getCollectedItem(id)
	if it:
		it["amount"] += amount
	else:
		_collectedItems.append({"id": id, "amount": amount})
	match id:
		ItemConstants.ITEM_ID.EVENT_27_TOKEN, ItemConstants.ITEM_ID.EVENT_32_TOKEN:
			Event27Manager.getInstance().getData().earnToken(amount)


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


# ──────────────────────── Buff items (ItemBuffData) ────────────────────────

## ItemBuffData.parseFromFlatObject(common.Buff): id, type, effect1 / 2, duration, amount left, expiredSecond (local s)
class ItemBuff extends RefCounted:
	var id := 0
	var type := 0
	var effect1 := 0.0
	var effect2 := 0.0
	var effect2New: Array = []
	var duration := 0.0
	var amount := 0.0
	var expiredSecond := 0.0

	static func parse(d: Dictionary) -> ItemBuff:
		var b := ItemBuff.new()
		b.id = int(d.get("id", 0))
		b.type = int(d.get("type", 0))
		b.effect1 = float(d.get("effect1", 0))
		b.effect2 = float(d.get("effect2", 0))
		b.effect2New = d.get("effect2New", [])
		b.duration = float(d.get("duration", 0))
		b.amount = float(d.get("amount", 0))
		b.expiredSecond = float(d.get("expiredSecond", 0))
		return b

	func getId() -> int: return id
	func getDuration() -> float: return duration
	func getEffect1() -> float: return effect1
	func getEffect2() -> float: return effect2
	func isExpired() -> bool: return expiredSecond <= Time.get_unix_time_from_system()


const _I := ItemConstants.ITEM_ID
## _initConflictsItemConfig: [group A, group B] — a buff of one group excludes the other group
var _conflictItemConfig := [
	[[_I.BUFF_FISH_PRIZE], [_I.BUFF_TURTLE_PRIZE, _I.BUFF_ELEMENTAL_DRAGON_PRIZE, _I.BUFF_KYLIN_PRIZE, _I.BUFF_GOLDEN_CARP_PRIZE,
		_I.BUFF_TURTLE_PRIZE2, _I.BUFF_MERMAID, _I.BUFF_KYLIN_PRIZE2, _I.BUFF_GOLDEN_CARP_PRIZE2, _I.BUFF_PEGASUS, _I.BUFF_CAT,
		_I.BUFF_SEA_KING, _I.BUFF_OCTOPUS_MERMAID, _I.BUFF_FROG, _I.BUFF_DRAGON_PRIZE, _I.BUFF_DRAGON_PRIZE2]],
	[[_I.BUFF_DRAGON_PRIZE], [_I.BUFF_DRAGON_PRIZE2]],
	[[_I.BUFF_KYLIN_PRIZE], [_I.BUFF_KYLIN_PRIZE2]],
	[[_I.BUFF_GOLDEN_CARP_PRIZE], [_I.BUFF_GOLDEN_CARP_PRIZE2]],
	[[_I.BUFF_TURTLE_PRIZE], [_I.BUFF_TURTLE_PRIZE2]],
]
var _activatingBuffs: Dictionary = {}  # buff item id -> ItemBuff
var _isAutoUseBuffs: Dictionary = {}  # buff item id -> true


## getBuffInfo(buffItemId): the buff in use (null when none or expired)
func getBuffInfo(buffItemId: int) -> ItemBuff:
	var b: ItemBuff = _activatingBuffs.get(buffItemId)
	return b if b and not b.isExpired() else null


func isUsingBuffs(buffIds) -> bool:
	for id in (buffIds if buffIds is Array else [buffIds]):
		if getBuffInfo(id) != null:
			return true
	return false


func addBuffInfo(b: ItemBuff) -> void:
	_activatingBuffs[b.getId()] = b


func removeBuffInfo(buffId: int) -> void:
	_activatingBuffs.erase(buffId)


func setBuffAutoUseState(buffId: int, state: bool) -> void:
	if state:
		_isAutoUseBuffs[buffId] = true
	else:
		_isAutoUseBuffs.erase(buffId)


func _conflictsOf(buffId: int) -> Array:
	var res := []
	for cfg in _conflictItemConfig:
		if cfg[0].has(buffId):
			res.append_array(cfg[1])
		elif cfg[1].has(buffId):
			res.append_array(cfg[0])
	return res


## hasConflictBuffsAutoUse: a buff excluding this one is on auto use (the first conflicting group only, like the JS)
func hasConflictBuffsAutoUse(buffId: int) -> bool:
	for id in _conflictsOf(buffId):
		if _isAutoUseBuffs.has(id):
			return true
	return false


func hasConflictBuffUsing(buffId: int) -> bool:
	for id in _conflictsOf(buffId):
		if isUsingBuffs(id):
			return true
	return false


func getConflictBuffIdsWith(buffId: int) -> Array:
	var res := []
	for id in _conflictsOf(buffId):
		if not res.has(id):
			res.append(id)
	return res



# ──────────────────────── Achievements of the session (the summary popup) ────────────────────────

var _achievementFinished: Array = []  # {icon, description}


## achievementFinished({icon, description}): AchievementNetworkHandler.onAchievementFinish (once per icon)
func achievementFinished(item: Dictionary) -> void:
	for a in _achievementFinished:
		if a.get("icon") == item.get("icon"):
			return
	_achievementFinished.append(item)


func getAllAchievementFinished() -> Array:
	return _achievementFinished
