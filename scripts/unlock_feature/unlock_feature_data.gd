## UnlockFeatureData — ported from src/game/unlockFeature/UnlockFeatureData.js (+ CONSTANTS.FEATURE_ID, Constants.js)
## Level each feature unlocks at (server packet FEATURE_LEVEL_REQUIRE, pushed after login) and the per-feature
## red dots. JS LobbyModule.onFeatureLevelResponse is UnlockFeatureNetworkHandler here (keeps lobby_module untouched).
## TODO(lobby session): FeatureConfig (iconFeature.js), enableRedDotByFeatureId, PopupUnlockFeature / IconUnlockFeature
class_name UnlockFeatureData
extends RefCounted

## CONSTANTS.FEATURE_ID
const FEATURE_ID := {
	COMMUNITY = 1, EVENT = 2, INBOX = 3, INVENTORY = 4, PEARL = 5, DAILY_GIFT = 6, WINGS_GOLDEN = 7, WINGS_BAT = 8,
	WINGS_ANGEL = 9, RAINBOW_BULLET = 10, SUN_BULLET = 11, HUD_VIP = 12, HUD_AVATAR = 13, WHEEL = 14, QUEST = 15,
	OFFER = 16, SHOP = 17, SHIELD = 18, RANKING = 19, EXP_100 = 20, HOPE_STAR = 21, BC_GOLD = 22, BC_DIAMOND = 23,
	FISH_FLIP = 24, BINGO = 25, AIM = 26, INVITE = 27, FREEZE = 28, DOUBLE_BULLET = 29, WINGS_1 = 30, WINGS_2 = 31,
	WINGS_3 = 32, REBORN = 34, SLOT3 = 35, GOURD_CRAB = 36, POKER = 37, ENDLESS_BOSS = 38, STREAK = 39, EVENT_23 = 40,
	MINIGAME = 100,
}
const MIN_LEVEL := 1
const MIN_LEVEL_SHOW_ICON := 5
const DISTANCE_LEVEL_TO_SHOW := 500
const MIN_LEVEL_SHOW_POP_UP := 0

static var _inst: UnlockFeatureData = null

## [{level, featureId}] sorted by level
var _listLevelFeature: Array = []
var _redDotFeature := {}
var _currentFeature = null
var _lastestLevel = null


static func getInstance() -> UnlockFeatureData:
	if _inst == null:
		_inst = UnlockFeatureData.new()
	return _inst


static func _myLevel() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))


static func _myLevelReborn() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("levelReborn", 0))


## getNextFeature: the next feature to unlock within DISTANCE_LEVEL_TO_SHOW levels (null after reborn)
func getNextFeature():
	if _myLevelReborn() >= 1:
		return null
	var currentLevel := _myLevel()
	var nextFeature = null
	for featureInfo in _listLevelFeature:
		if featureInfo["level"] > MIN_LEVEL_SHOW_ICON and featureInfo["level"] > currentLevel:
			if featureInfo["level"] - currentLevel <= DISTANCE_LEVEL_TO_SHOW:
				nextFeature = featureInfo
			break
	_currentFeature = nextFeature
	return nextFeature


func addFeatureRequired(featureId: int, level: int) -> void:
	for ft in _listLevelFeature:
		if ft["featureId"] == featureId:
			ft["level"] = level
			return
	_listLevelFeature.append({"level": level, "featureId": featureId})


func checkFeatureIsUnlocked() -> bool:
	return _currentFeature != null and _myLevel() >= _currentFeature["level"]


func getLevelFeatureById(featureId: int) -> int:
	for ft in _listLevelFeature:
		if ft and ft["featureId"] == featureId:
			return ft["level"]
	return -1


func setListLevelFeature(list: Array) -> void:
	for ft in list:
		addFeatureRequired(ft["featureId"], ft["level"])
	sortListLevelFeature()


func sortListLevelFeature() -> void:
	_listLevelFeature.sort_custom(func(a, b): return a["level"] < b["level"])


## getUnlockedFeatures(resetLastestLevel): features unlocked since saveCurrentLevel (QUEST excluded)
func getUnlockedFeatures(resetLastestLevel: bool = true):
	if _lastestLevel == null or _lastestLevel == 0 or _myLevelReborn() >= 1:
		return null
	var currentLevel := _myLevel()
	if currentLevel < MIN_LEVEL_SHOW_POP_UP:
		return null
	var minLevel := maxi(_lastestLevel, MIN_LEVEL_SHOW_POP_UP)
	var unlockFeatures := []
	for featureInfo in _listLevelFeature:
		if featureInfo["level"] > minLevel:
			if featureInfo["level"] <= currentLevel and featureInfo["featureId"] != FEATURE_ID.QUEST:
				unlockFeatures.append(featureInfo["featureId"])
			else:
				break
	if resetLastestLevel:
		_lastestLevel = null
	return unlockFeatures


func isFeatureUnlocked(featureId: int) -> bool:
	if _myLevelReborn() >= 1:
		return true
	return _myLevel() >= getLevelRequired(featureId)


func saveCurrentLevel() -> void:
	_lastestLevel = _myLevel()


func checkRedDotFeature(featureId: int) -> bool:
	return _redDotFeature.get(featureId, false)


func setRedDotFeature(featureId: int, value: bool) -> void:
	_redDotFeature[featureId] = value


## getLevelRequired(featureId): 1 when the server sent no level for it
func getLevelRequired(featureId: int) -> int:
	for ft in _listLevelFeature:
		if ft["featureId"] == featureId:
			return ft["level"]
	return 1
