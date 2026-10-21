## EndlessBossData — ported from src/game/endless-boss/data/EndlessBossData.js (+ data/tutorial/EndlessBossDataTutorial.js,
## mixed in; EndlessBossTutorialStage.js as constants) Scenario, play state, secret key, inventory / shop / payment,
## server randoms, popups shown this login, streak, the rankings, other players' info.
class_name EndlessBossData
extends RefCounted

## EndlessBossData.PopupType
const PopupType := {ForgotEquip = 1, Stronger = 2}
## EndlessBossTutorialStage
const TutorialStage := {UNKOWN = 0, UNLOCK = 1, INTRODUCTION = 2, REWARDS_SKIN = 3, PLAY_NOW_GUIDE = 4, MOVEMENT_GUIDE = 5,
	BOSS_GUIDE = 6, POWER_UP = 7, END_GAME = 8}
## EndlessBossTutorialStep
const TutorialStep := {STEP_1 = 1, STEP_2 = 2, STEP_3 = 3, STEP_4 = 4, STEP_5 = 5, STEP_6 = 6}

## endless_boss.ScenarioInfo
var _scenarioInfo = null
var _isPlayInProgress := false
var _lastPlayResultType := 0
var _secretKey := ""
var _inventory: EndlessBossInventoryData = null
var _shop: EndlessBossShopData = null
var _payment: EndlessBossPaymentData = null
var _randomData: EndlessBossRandomData = null
var _shownPopups := {}
## endless_boss.StreakInfo
var _streakInfo = null
## common.RankingType -> RankingDataBehavior
var _rankings := {}
## user id -> EndlessBossOtherUserInfo
var _otherUserInfo := {}
# EndlessBossDataTutorial
var _finished := false
var _stepsFinished: Array = []


func _init() -> void:
	initOnLogin()


func initOnLogin() -> void:
	_scenarioInfo = null
	_isPlayInProgress = false
	_lastPlayResultType = 0
	_secretKey = ""
	_inventory = EndlessBossInventoryData.new()
	_shop = EndlessBossShopData.new(_inventory)
	_payment = EndlessBossPaymentData.new()
	_randomData = EndlessBossRandomData.new()
	_shownPopups = {}
	_rankings = {}
	_otherUserInfo = {}
	_finished = false
	_stepsFinished = []


func getRankingData(type: int) -> RankingDataBehavior: return _rankings.get(type)
func getAllRankingData() -> Array: return _rankings.values()


func addRankingData(type: int) -> RankingDataBehavior:
	if _rankings.has(type):
		return null
	var rankingData := RankingDataBehavior.new()
	rankingData.setType(type)
	_rankings[type] = rankingData
	return rankingData


func setScenarioInfo(v) -> void: _scenarioInfo = v
func getScenarioInfo(): return _scenarioInfo
func getCurrentMapID() -> int: return int(_scenarioInfo.currentMapID) if _scenarioInfo else 0
func getCurrentScenarioID() -> int: return int(_scenarioInfo.currentScenarioID) if _scenarioInfo else 0
func getFinishedScenarioID() -> int: return int(_scenarioInfo.finishedScenarioID) if _scenarioInfo else 0
func getScenarioRecommendedPower() -> float: return float(_scenarioInfo.recommendedPower) if _scenarioInfo else 0.0
func isPlayInProgress() -> bool: return _isPlayInProgress
func setPlayInProgress(v: bool) -> void: _isPlayInProgress = v
func getLastPlayResultType() -> int: return _lastPlayResultType
func setLastPlayResultType(v: int) -> void: _lastPlayResultType = v
func getSecretKey() -> String: return _secretKey
func setSecretKey(v: String) -> void: _secretKey = v
func setStreakInfo(v) -> void: _streakInfo = v
func getStreakInfo(): return _streakInfo
func getInventory() -> EndlessBossInventoryData: return _inventory
func getShop() -> EndlessBossShopData: return _shop
func getPayment() -> EndlessBossPaymentData: return _payment
func setRandomConfig(randomConfig) -> void: _randomData.setRandomConfig(randomConfig)
func addRandomConfig(randomConfig) -> void: _randomData.addRandomConfig(randomConfig)
func pollCriticalHit(actorType: int, key: int) -> bool: return _randomData.pollCriticalHit(actorType, key)
func hasShownPopup(type: int) -> bool: return _shownPopups.has(type)
func addShownPopup(type: int) -> void: _shownPopups[type] = true


func addOtherUserInfo(userInfo: EndlessBossOtherUserInfo) -> void:
	if not userInfo:
		return
	_otherUserInfo[userInfo.getUserID()] = userInfo
	userInfo.updateTimeExpire()


func getOtherUserInfo(userID: int) -> EndlessBossOtherUserInfo:
	var userInfo: EndlessBossOtherUserInfo = _otherUserInfo.get(userID)
	if userInfo and not userInfo.isExpired():
		return userInfo
	return null


# ──────────────────────── EndlessBossDataTutorial ────────────────────────

func setTutorialFinished(v: bool) -> void: _finished = v
func isTutorialFinished() -> bool: return _finished
func setStepsFinished(steps: Array) -> void: _stepsFinished = steps
func getStepsFinished() -> Array: return _stepsFinished


func addStepFinish(stageID: int) -> void:
	if not stepIsFinished(stageID):
		_stepsFinished.append(stageID)


func stepIsFinished(step: int) -> bool: return step in _stepsFinished


func getStepFinished() -> int:
	if _stepsFinished.is_empty():
		return TutorialStage.UNLOCK
	return _stepsFinished[-1]
