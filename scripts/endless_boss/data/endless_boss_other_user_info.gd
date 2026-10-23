## EndlessBossOtherUserInfo — ported from src/game/endless-boss/data/rankingOtherUserInfo.js (rankingOtherUserInfo)
## Another player's gears / skins / power seen from the ranking (cached 5 minutes).
class_name EndlessBossOtherUserInfo
extends RefCounted

var _userID := -1
var _gears: Array = []
## gear type -> gear id
var _selectedGears := {}
## ItemData[]
var _skins: Array = []
var _selectedSkinIDs: Array = []
var _rebornLevel := 1
var _finishedScenarioID := 1
var _ascensionLoop := 0
var _ascensionMap := 0
var _totalPower := 0.0
var _timeExpire := 0.0


## endless_boss.OtherUserInfo
static func createFromProto(obj) -> EndlessBossOtherUserInfo:
	if not obj:
		return null
	var u := EndlessBossOtherUserInfo.new()
	u._userID = int(obj.userID)
	u._gears = obj.gears
	for gearType in obj.selectedGears:
		u._selectedGears[int(gearType)] = int(obj.selectedGears[gearType])
	u._finishedScenarioID = obj.finishedScenarioID
	u._ascensionLoop = int(obj.get("ascensionLoop", 0))
	u._ascensionMap = int(obj.get("ascensionMap", 0))
	u._totalPower = float(obj.totalPower)
	var now := Time.get_unix_time_from_system()
	for key in obj.skins:
		var exp := SystemModule.getInstance().serverTime2ClientTime(float(obj.skins[key])) - now
		u._skins.append(ItemData.create(int(key), 1, exp))
	u._selectedSkinIDs = obj.selectedSkinIDs
	u._rebornLevel = obj.rebornLevel
	return u


func getGears() -> Array: return _gears


## endless_boss.Gear[] worn
func getSelectedGears() -> Array:
	return _gears.filter(func(g): return _selectedGears.get(int(g.type)) == int(g.id))


func getSkins() -> Array: return _skins


func getSkin(skinID: int) -> ItemData:
	for s in _skins:
		if s.getId() == skinID:
			return s
	return null


func getSelectedSkinIDs() -> Array: return _selectedSkinIDs
func updateTimeExpire() -> void: _timeExpire = Time.get_unix_time_from_system()
func isExpired() -> bool: return Time.get_unix_time_from_system() - _timeExpire >= 5 * 60
func getUserID() -> int: return _userID
func getFinishedScenarioID() -> int: return _finishedScenarioID
func getAscensionLoop() -> int: return _ascensionLoop
func getAscensionMap() -> int: return _ascensionMap
## "Màn X" of the scenario this player finished
func getDisplayScenarioText() -> String:
	return EndlessBossUtils.formatDisplayScenario(_finishedScenarioID, _ascensionLoop, _ascensionMap)
func getTotalPower() -> float: return _totalPower
