## ChannelMissionData — ported from src/game/channelMission/data/channelMissionData.js
## The channel missions (MISSION_INFO), their star milestones and the quiz questions (MISSION_QUIZ_INFO).
## The milestones are plain {id, required, gifts: ItemGiftData[], claimed} dicts + the current stars (DataMilestone
## is not ported: only the mission popup, which nothing opens in the JS, shows them).
class_name ChannelMissionData
extends RefCounted

const CHANNEL := ShopConstant.CHANNEL
const MID := ChannelMissionConstants.ID

static var _instance: ChannelMissionData = null

var _missions: Array = []  # ChannelMission
var _milestones: Array = []  # {id, required, gifts, claimed}
var _milestoneCurrent := 0
var _questions: Array = []  # ChannelMissionQuestion


static func getInstance() -> ChannelMissionData:
	if _instance == null:
		_instance = ChannelMissionData.new()
	return _instance


func _init() -> void:
	reset()


func reset() -> void:
	resetInfo()
	_questions = []


func isEnabled() -> bool:
	return _missions.size() > 0


func resetInfo() -> void:
	_missions = []
	_milestones = []
	_milestoneCurrent = 0


# ──────────────────────── Milestones ────────────────────────

func addMilestone(id: int, required: int, gifts: Array, claimed: bool) -> void:
	_milestones.append({"id": id, "required": required, "gifts": gifts, "claimed": claimed})


func getMilestones() -> Array:
	return _milestones


func getMilestone(id: int):
	for m in _milestones:
		if m["id"] == id:
			return m
	return null


func setMilestoneCurrent(v: int) -> void:
	_milestoneCurrent = v


func getMilestoneCurrent() -> int:
	return _milestoneCurrent


func _milestoneCanClaim() -> bool:
	for m in _milestones:
		if not m["claimed"] and _milestoneCurrent >= int(m["required"]):
			return true
	return false


func _getRemainMilestones() -> Array:
	return _milestones.filter(func(m): return not m["claimed"])


# ──────────────────────── Missions ────────────────────────

func getMissions() -> Array:
	return _missions


func setMissions(missions: Array) -> void:
	_missions = missions
	sortMission()


func sortMission() -> void:
	_missions.sort_custom(func(a: ChannelMission, b: ChannelMission): return a.getValueSort() > b.getValueSort())


func hasRedDot() -> bool:
	for m in _missions:
		if m and m.isFinished():
			return true
	return _milestoneCanClaim()


func getMission(id: int) -> ChannelMission:
	for m in _missions:
		if m.getId() == id:
			return m
	return null


func claimMission(id: int) -> void:
	var mission := getMission(id)
	if mission:
		mission.claim()
		_milestoneCurrent += mission.getNumStar()  # DataMilestone.updateCurrent
	sortMission()


## type 0: a payment guide read (channel: ZLP / ZING / ATM), 1: the quiz done
func finishMission(type: int, channel: int) -> ChannelMission:
	var id := 0
	if type == 1:
		id = MID.QUIZ
	elif channel == CHANNEL.ZLP:
		id = MID.READ_HELP_ZLP
	elif channel == CHANNEL.ZING:
		id = MID.READ_HELP_ZING
	elif channel == CHANNEL.ATM:
		id = MID.READ_HELP_ATM
	if id > 0:
		var mission := getMission(id)
		if mission:
			mission.doCount()
			sortMission()
			return mission
	return null


# ──────────────────────── Quiz ────────────────────────

func setQuestions(questions: Array) -> void:
	_questions = questions


func getQuestions() -> Array:
	return _questions


func addQuestion(question: ChannelMissionQuestion) -> void:
	_questions.append(question)


func fakeData() -> void:
	_missions = []
	for i in 8:
		var mission := ChannelMission.new()
		mission.setId(MID.READ_HELP_ZLP + i)
		mission.status = ChannelMissionConstants.STATUS.FINISHED
		_missions.append(mission)
	sortMission()
	_questions = []
	for i in 3:
		var q := ChannelMissionQuestion.new()
		q.fakeData()
		q.setId(i + 1)
		_questions.append(q)


func isFinished() -> bool:
	return _getRemainMilestones().size() <= 0
