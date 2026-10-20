## PersonalRecordData — ported from src/game/profile/personal-record/data/PersonalRecordData.js
## (+ PersonalRecordMilestoneData.js as Milestone / SubAction): my records (titles) of this year with their level
## and buffs, the title shown off, records of past years (album), records got since the last look (congratulation).
class_name PersonalRecordData
extends RefCounted

static var _instance: PersonalRecordData = null

var _recordIdShowOff := 0
var _milestones: Array = []  # Milestone
var _updated := false
var _yearlyRecords := {}  # year -> Array[Milestone], in server order
var _newRecords: Array = []  # Milestone


static func getInstance() -> PersonalRecordData:
	if _instance == null:
		_instance = PersonalRecordData.new()
	return _instance


func clearOnLogin() -> void:
	_milestones = []
	_yearlyRecords = {}
	_newRecords = []


func isAvailable() -> bool:
	return _milestones.size() > 0


func isUpdated() -> bool: return _updated
func setUpdated(b: bool) -> void: _updated = b


## shown title first, then by level, then by progress (the JS stable sorts in reverse order)
func sortMilestones() -> void:
	_milestones.sort_custom(func(a: Milestone, b: Milestone) -> bool:
		var sa := a.getID() == _recordIdShowOff
		var sb := b.getID() == _recordIdShowOff
		if sa != sb:
			return sa
		if a.getLevel() != b.getLevel():
			return a.getLevel() > b.getLevel()
		return a.getAccumulatePercentage() > b.getAccumulatePercentage())


func setMilestones(m: Array) -> void: _milestones = m
func setPersonalRecordIdShowOff(id: int) -> void: _recordIdShowOff = id
func getPersonalRecordShowOff() -> int: return _recordIdShowOff


func getPersonalAttribute(type: int) -> float:
	var value := 0.0
	for m in _milestones:
		for att in m.getAttributes():
			if att["type"] == type:
				value += att["value"]
	return value


## attributes summed by type, in first-seen order
func getAttributesFromMilestones(milestones: Array) -> Array:
	var sums := {}
	for m in milestones:
		if m == null:
			continue
		for att in m.getAttributes():
			sums[att["type"]] = sums.get(att["type"], 0.0) + att["value"]
	var out := []
	for k in sums:
		out.append({"type": k, "value": sums[k]})
	return out


func getPersonalAttributes() -> Array:
	return getAttributesFromMilestones(_milestones)


func getAttributesText() -> String:
	var a := getPersonalAttributes()
	return "+0% EXP" if a.is_empty() else PersonalRecordUtils.getAttributesText(a)


func getPersonalAttributesForYear(year: int) -> Array:
	return getAttributesFromMilestones(getAllRecordOfYear(year))


func getAttributesTextForYear(year: int) -> String:
	var a := getPersonalAttributesForYear(year)
	return "+0% EXP" if a.is_empty() else PersonalRecordUtils.getAttributesText(a)


func getMilestone(id: int) -> Milestone:
	for m in _milestones:
		if m and m.getID() == id:
			return m
	return null


func getMilestones() -> Array:
	return _milestones


func getListUserMilestones() -> Array:
	return _milestones.filter(func(m): return m and m.getLevel() > 0)


func hasTitle() -> bool:
	return getListUserMilestones().size() > 0


## red dot until the panel was opened once (PERSONAL_RECORD_FIRST_JOIN_<userId>) when a record gives buffs
func checkReddot() -> bool:
	if getPersonalAttributes().is_empty():
		return false
	return not UserData.getBoolFromKey(_firstJoinKey(), false)


static func _firstJoinKey() -> String:
	return "PERSONAL_RECORD_FIRST_JOIN_" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


func setFirstJoin() -> void:
	UserData.setBoolFromKey(_firstJoinKey(), true)


func setYearlyRecords(y: Dictionary) -> void: _yearlyRecords = y
func getYearlyRecords() -> Dictionary: return _yearlyRecords


func getAllRecordOfYear(year: int) -> Array:
	return _yearlyRecords.get(year, [])


## year of the server time, local calendar like new Date(ms).getFullYear()
func getCurrentYear() -> int:
	var sec: int = int(SystemModule.getInstance().getTimeServer() / 1000.0) + Time.get_time_zone_from_system().get("bias", 0) * 60
	return Time.get_datetime_dict_from_unix_time(sec)["year"]


## titles reset at 0h00 on 1 January next year (DateFormatUtils "H'h'MM, dd/mm/yyyy")
func getRenewTimeText() -> String:
	return "0h00, 01/01/%d" % (getCurrentYear() + 1)


func getTitlesDescriptionForYear(year: int) -> String:
	var records := getAllRecordOfYear(year)
	if records.is_empty():
		return Localization.text("TXT_RECORD_EMPTY").replace("{year}", str(year))
	var s := Localization.text("txt_total") + ": " + str(records.size())
	var count := {1: 0, 2: 0, 3: 0}
	for r in records:
		count[PersonalRecordUtils.getMedalLevel(r.getLevel())] += 1
	for medal in [3, 2, 1]:
		if count[medal] > 0:
			s += ", " + Localization.text("TXT_RECORD_MEDAL_LEVEL_%d" % medal) + ": " + str(count[medal])
	return s


## keeps the highest level per record
func addNewRecords(title: Milestone) -> void:
	for i in _newRecords.size():
		if _newRecords[i].getID() != title.getID():
			continue
		if title.getLevel() > _newRecords[i].getLevel():
			_newRecords[i] = title
		return
	_newRecords.append(title)


func clearNewRecords() -> void: _newRecords = []
func getNewRecords() -> Array: return _newRecords


func getAttributesTextNewRecords() -> String:
	var a := getAttributesFromMilestones(_newRecords)
	return "+0% EXP" if a.is_empty() else PersonalRecordUtils.getAttributesText(a)


class SubAction extends RefCounted:
	var _id := 0
	var _currentAccumulate := 0.0
	var _nextAccumulate := 1.0

	func getID() -> int: return _id
	func setID(v: int) -> void: _id = v
	func getCurrentAccumulate() -> float: return _currentAccumulate
	func setCurrentAccumulate(v: float) -> void: _currentAccumulate = v
	func getNextAccumulate() -> float: return _nextAccumulate
	func setNextAccumulate(v: float) -> void: _nextAccumulate = v

	func getDescriptionText() -> String:
		return Localization.text("txt_personal_record_des_" + str(_id)).replace("@num@", str(int(_nextAccumulate)))


class Milestone extends RefCounted:
	var _id := 0
	var _level := 0
	var _maxLevel := 0
	var _currentAccumulate := 0.0
	var _nextAccumulate := 1.0
	var _attributes: Array = []  # {type, value}
	var _subsAction: Array = []  # SubAction

	func getID() -> int: return _id
	func setID(v: int) -> void: _id = v
	func getLevel() -> int: return _level
	func setLevel(v: int) -> void: _level = v
	func getMaxLevel() -> int: return _maxLevel
	func setMaxLevel(v: int) -> void: _maxLevel = v
	func getCurrentAccumulate() -> float: return _currentAccumulate
	func setCurrentAccumulate(v: float) -> void: _currentAccumulate = v
	func getNextAccumulate() -> float: return _nextAccumulate
	func setNextAccumulate(v: float) -> void: _nextAccumulate = v
	func getAttributes() -> Array: return _attributes
	func setAttributes(v: Array) -> void: _attributes = v
	func getSubActions() -> Array: return _subsAction
	func setSubActions(v: Array) -> void: _subsAction = v

	func isLock() -> bool: return _level <= 0
	func isMaxLevel() -> bool: return _level >= _maxLevel

	func getAccumulatePercentage() -> float:
		if isMaxLevel():
			return 100.0
		return _currentAccumulate * 100.0 / _nextAccumulate if _nextAccumulate != 0 else 0.0

	func getAttributesText() -> String:
		if _level <= 0:
			return "+0% EXP"
		return PersonalRecordUtils.getAttributesText(_attributes)

	func getRecordTitleText() -> String:
		return Localization.text("txt_personal_record_title_" + str(_id))

	## "Unlock: <goal>" / "Upgrade: <goal>" / "Max"
	func getDescriptionText() -> String:
		if isMaxLevel():
			return Localization.text("txt_max")
		var state := Localization.text("txt_unlock") if isLock() else Localization.text("txt_upgrade")
		return state + ": " + Localization.text("txt_personal_record_des_" + str(_id)) \
			.replace("@num@", MeowUtils.formatNumber(_nextAccumulate, 13, true))

	func getAlbumDescriptionText() -> String:
		return Localization.text("txt_personal_record_des_" + str(_id)) \
			.replace("@num@", MeowUtils.formatNumber(_currentAccumulate, 13, true))

	func getKeyCache() -> String:
		return str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)) + "personal_record_" + str(_id)

	func canNotify1stLogin() -> bool:
		var last := UserData.getNumberFromKey(getKeyCache(), 1)
		return _currentAccumulate > last and _currentAccumulate > 1 and not isMaxLevel()

	func saveNotify1stLogin() -> void:
		UserData.setNumberFromKey(getKeyCache(), _currentAccumulate)
