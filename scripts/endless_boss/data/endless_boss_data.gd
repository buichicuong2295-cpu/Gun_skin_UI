## EndlessBossData — ported from src/game/endless-boss/data/EndlessBossData.js (+ data/tutorial/EndlessBossDataTutorial.js,
## mixed in; EndlessBossTutorialStage.js as constants) Scenario, play state, secret key, inventory / shop / payment,
## server randoms, popups shown this login, streak, the rankings, other players' info.
class_name EndlessBossData
extends RefCounted

## server without ScenarioInfo.ascensionLoopMaps
const DEFAULT_ASCENSION_MAPS_IN_LOOP := 100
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
## AscensionMilestone[] granted, waiting for Home to replay them (oldest first)
var _ascensionMilestones: Array = []
## AscensionBlindBox[] of the milestones sent to open, waiting for ResponseOpenBlindBox
var _pendingAscensionBlindBoxes: Array = []
## itemID -> amount: Pearl / Flame / Energy of the milestone gifts the server already added but not flown to the HUD
## yet (the HUD subtracts them so they don't show before the milestone plays)
var _reservedAscensionCurrencies := {}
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
	_ascensionMilestones = []
	_pendingAscensionBlindBoxes = []
	_reservedAscensionCurrencies = {}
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


# ──────────────────────── Ascension (Đại hải trình) ────────────────────────

func _scenarioField(key: String, def = 0):
	if _scenarioInfo == null:
		return def
	var v = _scenarioInfo.get(key)
	return def if v == null else v


## the displayed loop "Đại hải trình N" (derived by the server); 0 = not in the ascension (legacy 200 maps)
func getAscensionLoop() -> int: return int(_scenarioField("ascensionLoop"))
## the map M INSIDE the loop (not currentMapID, the boss of the fight); 0 = not in the ascension
func getAscensionMap() -> int: return int(_scenarioField("ascensionMap"))


## the maps of a loop: the server sends loops 1..N, later loops use the last one
func getAscensionMapsInLoop(loop: int) -> int:
	var loopMaps: Array = _scenarioField("ascensionLoopMaps", [])
	if loopMaps.is_empty():
		return DEFAULT_ASCENSION_MAPS_IN_LOOP
	return int(loopMaps[mini(maxi(loop, 1), loopMaps.size()) - 1])


## "Quà màn chơi": the coral fragment milestone rewards of the next map (merged, streak applied) — ItemGiftData[]
func getMapRewards() -> Array:
	return ItemGiftData.createFromDataGifts(_scenarioField("mapRewards", []))


## the map of the next chest milestone not claimed (0 = none)
func getNextMilestoneMap() -> int: return int(_scenarioField("nextMilestoneMap"))
## the map of the last milestone passed (0 = none in this loop): the start of the lobby progress bar
func getPrevMilestoneMap() -> int: return int(_scenarioField("prevMilestoneMap"))


## the gifts of getNextMilestoneMap() (ItemGiftData[], the chest hint)
func getNextMilestoneRewards() -> Array:
	return ItemGiftData.createFromDataGifts(_scenarioField("nextMilestoneRewards", []))


func isInAscensionLoop() -> bool: return getAscensionLoop() > 0


## "Màn X" of the current scenario
func getDisplayScenarioText() -> String:
	return EndlessBossUtils.formatDisplayScenario(getCurrentScenarioID(), getAscensionLoop(), getAscensionMap())


## queue of the milestones granted (not overwritten: "Continue" plays several maps in a row, Home replays them once
## the play layer exits). The blind boxes are sent to open at once; their rewards come in resolveAscensionBlindBox().
## map: the map won (server), loop: its loop, rewards: ItemGiftData[] as granted, prevMap: the milestone before it
func addAscensionMilestone(map: int, loop: int, rewards: Array, prevMap: int) -> AscensionMilestone:
	var milestone := AscensionMilestone.new()
	milestone.map = map
	milestone.loop = loop
	milestone.prevMap = prevMap
	milestone.rewards = rewards
	var im := ItemsManager.getInstance()
	for gift in rewards:
		if not im.checkItemGroup(gift.getID(), ItemConstants.GROUP.BLIND_BOX):
			continue
		# the server opens exactly one box per request
		for i in int(gift.getAmount()):
			var box := AscensionBlindBox.new()
			box.boxId = gift.getID()
			milestone.blindBoxes.append(box)
	_ascensionMilestones.append(milestone)
	_pendingAscensionBlindBoxes.append_array(milestone.blindBoxes)
	for gift in rewards:
		_addReservedAscensionCurrency(gift.getID(), gift.getAmount())
	return milestone


## the milestone currency not flown to the HUD yet
func getReservedAscensionCurrency(itemID: int) -> float: return float(_reservedAscensionCurrencies.get(itemID, 0))


## a milestone currency reached the HUD: stop holding that part
func releaseAscensionCurrency(itemID: int, amount: float) -> void:
	_addReservedAscensionCurrency(itemID, -amount)


func hasReservedAscensionCurrencies() -> bool: return not _reservedAscensionCurrencies.is_empty()
func clearReservedAscensionCurrencies() -> void: _reservedAscensionCurrencies = {}


func _addReservedAscensionCurrency(itemID: int, delta: float) -> void:
	if not EndlessBossUtils.isCurrency(itemID):
		return
	var amount := getReservedAscensionCurrency(itemID) + delta
	if amount > 0:
		_reservedAscensionCurrencies[itemID] = amount
	else:
		_reservedAscensionCurrencies.erase(itemID)


func hasAscensionMilestones() -> bool: return not _ascensionMilestones.is_empty()


## the oldest milestone out of the queue (null when empty)
func shiftAscensionMilestone() -> AscensionMilestone:
	return _ascensionMilestones.pop_front() if hasAscensionMilestones() else null


func peekAscensionMilestone() -> AscensionMilestone:
	return _ascensionMilestones[0] if hasAscensionMilestones() else null


## FIFO match by boxId with the pending milestone boxes (the server answers in order). true = a milestone box (the
## caller doesn't show the blind box open popup)
func resolveAscensionBlindBox(boxId: int, rewards: Array) -> bool:
	for i in _pendingAscensionBlindBoxes.size():
		var box: AscensionBlindBox = _pendingAscensionBlindBoxes[i]
		if box.boxId == boxId:
			box.rewards = rewards
			_pendingAscensionBlindBoxes.remove_at(i)
			return true
	return false


## a box without a response when its milestone played: out of the pending list (a late response goes the normal
## blind box popup way instead of being swallowed)
func abandonAscensionBlindBox(box: AscensionBlindBox) -> void:
	_pendingAscensionBlindBoxes.erase(box)


func clearAscensionMilestones() -> void:
	_ascensionMilestones = []
	_pendingAscensionBlindBoxes = []
	_reservedAscensionCurrencies = {}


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


## one blind box (one box) of an ascension milestone; rewards = null until ResponseOpenBlindBox
class AscensionBlindBox extends RefCounted:
	var boxId := 0
	## ItemGiftData[] or null
	var rewards = null


## an ascension milestone granted, waiting for Home to replay it
class AscensionMilestone extends RefCounted:
	var map := 0
	var loop := 0
	var prevMap := 0
	## ItemGiftData[]
	var rewards: Array = []
	## AscensionBlindBox[]
	var blindBoxes: Array = []
