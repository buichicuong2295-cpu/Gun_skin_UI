## TutorialData — ported from src/game/tutorial_new/data/tutorialData.js (version 2 state) + the version 1 `tutorial`
## object and TutorialModule.onGameMessage of src/game/tutorial/TutorialModule.js (TUTORIAL_INFO, binary).
## inTutorial(): the player is in the tutorial (version 2 tutorialData.inTutorial() or version 1 tutorial.inTutorial()),
## other modules check it. inTutorialV2() / inTutorialV1() are the two JS checks apart.
## Registered in main.gd as a network handler: TUTORIAL_INFO (v1) is read here, the protobuf TUTORIAL_* commands go to
## TutorialNetworkHandler (tutorialNetworkHandler.js) -> TutorialManager.
## The dev / sandbox servers send no tutorial packet to new accounts (tools/scripts/probe_tutorial.gd, 2026-10-21).
class_name TutorialData
extends RootNetworkHandler

const VERSION_1 := 1
const VERSION_2 := 2

## tutorialData.action
const ACTION := {
	WELCOME_GIFT = 51,
	HINT_SHOOT = 52,
	HINT_QUEST = 53,
	HINT_DOUBLE_BULLET = 54,
	HINT_AUTO_AIM = 55,
	HINT_FOX = 56,
	HINT_CHANGE_GUN = 57,
	HINT_GOLDEN_MERMAID = 58,
	POPUP_FINISH = 59,
}

## tutorialData.config
const HINT_TIME_SHOOT := 5.0
const HINT_TIME_QUEST := 5.0

## tutorial.action (version 1)
const V1_ACTION := {HINT_SHOOT = 1, HINT_GOLD = 2, HINT_FISH = 3, CHANGE_GUN = 4, CATCH_FISH = 5, GIFT_ITEM = 6}

## tutorial.config (version 1, also read by the version 2 layer)
const V1_CONFIG := {
	STEP_TIME_HINT_SHOOT = 25, STEP_TIME_HINT_GOLD = 15, STEP_TIME_HINT_FISH = 10, STEP_TIME_CHANGE_GUN = 60,
	HINT_TIME_SHOOT = 3, HINT_TIME_GOLD = 3, HINT_TIME_FISH = 3, HINT_TIME_CATCH_FISH = 3, HINT_TIME_GUN = 3,
	DELAY_AFTER_CATCH_FISH = 6, DELAY_FISH_TALK = 10, ASSISTANT_LIMIT_LEVEL = 100, TUTORIAL_LIMIT_LEVEL = 100,
	QUEST_DELAY = 10, QUEST_SHOW_TIME = 60, QUEST_GOTO_TIME = 5, HINT_COOLDOWN = 60, HINT_LIFETIME = 5, N_HINTS = 8,
	TUT_DELAY = 1,
}

static var _inst: TutorialData = null

# version 2 (tutorialData)
var _versionTut := 0
var _isTutorial := false
var _isFinished := true
var _currentStepIndex := 0
var _curPopupShowGunInfo := 0
var _maxPopupShowGunInfo := 0
var _steps: Array = []  # TutorialStep
var _lastStepGifts: Array = []  # ItemGiftData
var _fishHasCoupon: Array = []
var _coupon: ItemGiftData = null
var _timeToShowQuickFinish := 0.0
# version 1 (tutorial)
var _v1Available := false
var _v1Finished := false
var _v1Step := 0
var _v1Steps: Array = []  # {action, value, time}
var _v1IsRunning := false


static func getInstance() -> TutorialData:
	if _inst == null:
		_inst = TutorialData.new()
	return _inst


func clearLogin() -> void:
	_isTutorial = false
	_isFinished = true
	_currentStepIndex = 0
	_versionTut = 0
	_curPopupShowGunInfo = 0
	_maxPopupShowGunInfo = 0
	_steps = []
	_lastStepGifts = []
	_fishHasCoupon = []
	_coupon = null
	_timeToShowQuickFinish = 0
	resetV1()


## tutorial.reset (TutorialModule.onDisconnect)
func resetV1() -> void:
	_v1Available = false
	_v1Finished = false
	_v1Step = 0
	_v1Steps = []
	_v1IsRunning = false


func onDisconnect() -> void:
	clearLogin()
	TutorialManager.getInstance().onDisconnect()


## GameUtils.isInTutorial: version 1 or version 2
func inTutorial() -> bool:
	return inTutorialV2() or inTutorialV1()


## tutorialData.inTutorial
func inTutorialV2() -> bool:
	return _versionTut == VERSION_2 and _isTutorial and not _isFinished


## tutorial.inTutorial (GAME_FUNCTION.TUTORIAL is on)
func inTutorialV1() -> bool:
	return _v1Available and not _v1Finished and _versionTut == VERSION_1


func canUseItemFreeMode() -> bool:
	return _currentStepIndex >= 2


func setVersionTut(v: int) -> void: _versionTut = v
func getVersionTut() -> int: return _versionTut
func setTimeToShowQuickFinish(t: float) -> void: _timeToShowQuickFinish = t
func getTimeToShowQuickFinish() -> float: return _timeToShowQuickFinish
func setCurPopupShowGunInfo(v: int) -> void: _curPopupShowGunInfo = v
func getCurPopupShowGunInfo() -> int: return _curPopupShowGunInfo
func setMaxPopupShowGunInfo(v: int) -> void: _maxPopupShowGunInfo = v
func getMaxPopupShowGunInfo() -> int: return _maxPopupShowGunInfo
func canShowPopupGun() -> bool: return _curPopupShowGunInfo <= _maxPopupShowGunInfo
func setIsTutorial(v: bool) -> void: _isTutorial = v
func isTutorial() -> bool: return _isTutorial
func setFinished(v: bool) -> void: _isFinished = v
func isFinished() -> bool: return _isFinished
func setCurrentStepIndex(i: int) -> void: _currentStepIndex = i
func getCurrentStepIndex() -> int: return _currentStepIndex
func setSteps(steps: Array) -> void: _steps = steps
func getSteps() -> Array: return _steps
func getLastGifts() -> Array: return _lastStepGifts
func setLastGifts(gifts: Array) -> void: _lastStepGifts = gifts
func startPlay() -> void: _currentStepIndex = 0
func setFishCoupon(fish: Array) -> void: _fishHasCoupon = fish
func getFishCoupon() -> Array: return _fishHasCoupon
func setCoupon(c: ItemGiftData) -> void: _coupon = c
func getCoupon() -> ItemGiftData: return _coupon
func fishHasCoupon(fishType: int) -> bool: return _fishHasCoupon.has(fishType)
func isFinishAllSteps() -> bool: return _currentStepIndex >= _steps.size()


func getCurrentStep() -> TutorialStep:
	if _currentStepIndex < 0 or _currentStepIndex >= _steps.size():
		return null
	return _steps[_currentStepIndex]


func getStep(actionID: int) -> TutorialStep:
	for s in _steps:
		if s.getAction() == actionID:
			return s
	return null


func updateStep(step: TutorialStep) -> void:
	if step == null:
		return
	var stepInList := getStep(step.getAction())
	if stepInList:
		stepInList.updateQuest(step.getQuest())


# version 1 (tutorial.*)
func isAvailableV1() -> bool: return _v1Available
func isFinishedV1() -> bool: return _v1Finished
func setFinishedV1(v: bool) -> void: _v1Finished = v
func getStepV1() -> int: return _v1Step
func setStepV1(s: int) -> void: _v1Step = s
func getStepsV1() -> Array: return _v1Steps
func setRunningV1(v: bool) -> void: _v1IsRunning = v


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	if id == PacketId.TUTORIAL_INFO:
		var p := InPacket.new(data)
		var available := p.getBool()
		var finished := p.getBool()
		var step := 0
		var steps := []
		if available and not finished:
			step = p.getInt()
			for i in p.getShort():
				steps.append({"action": p.getInt(), "value": p.getInt(), "time": p.getInt()})
		onInfoResponseV1(available, finished, step, steps)
		return true
	return TutorialNetworkHandler.getInstance().onGameMessage(id, data)


## the data part of tutorialManager.onInfoResponse (ResponseTutorialInfo)
func onInfoResponse(r: Dictionary) -> void:
	setVersionTut(VERSION_2)
	setCurrentStepIndex(int(r.get("currentStepIndex", 0)))
	setIsTutorial(bool(r.get("isTutorial", false)))
	setFinished(bool(r.get("isFinished", false)))
	setSteps(TutorialStep.createArrayFromObject(r.get("steps", [])))
	setTimeToShowQuickFinish(SystemModule.getInstance().serverTime2ClientTime(float(r.get("timeToShowQuickFinish", 0))))


## TutorialModule.onTutorialInfoResponse (version 1): current step = the last finished one + 1; a new player
## (step 0) goes straight to a room
func onInfoResponseV1(available: bool, finished: bool, step: int, steps: Array = []) -> void:
	_v1Available = available
	_v1Finished = finished
	_v1Step = step + 1
	_v1Steps = steps
	setVersionTut(VERSION_1)
	if available and not finished and step == 0:
		RoomModule.getInstance().sendIngameJoinRoom()
		SystemManager.showProcessing()  # IndicatorLayer.show()


## TutorialModule.sendTutorialReport(step, time) (TUTORIAL_REPORT, binary)
func sendTutorialReport(step: int, time: int) -> void:
	var p := CmdTutorialReport.new()
	p.step = step
	p.time = time
	sendPacket(p)


## TutorialModule.sendTutorialFinish
func sendTutorialFinish() -> void:
	if _versionTut == VERSION_1:
		sendTutorialReport(-111, 0)
	else:
		TutorialManager.getInstance().getNetworkHandler().sendRequestTutorialAccept(false)


## TutorialModule.checkContinueTut (version 1: the room is not joined again, the indicator shows)
func checkContinueTutV1() -> void:
	if _v1Available and not _v1Finished and _v1Step > 0 and TutorialManager.getInstance().isFinishedFirstLoadRes():
		SystemManager.showProcessing()


var _lastHintIndex := 0

## TutorialModule.getHint: HINT_1..N_HINTS, never the same twice in a row
func getHint() -> String:
	var index := randi_range(1, V1_CONFIG.N_HINTS)
	while index == _lastHintIndex:
		index = randi_range(1, V1_CONFIG.N_HINTS)
	_lastHintIndex = index
	return Localization.text("HINT_" + str(index))


## TutorialReportRequest (step, time)
class CmdTutorialReport extends OutPacket:
	var step := 0
	var time := 0

	func getId() -> int:
		return PacketId.TUTORIAL_REPORT

	func writeData() -> void:
		putInt(step)
		putInt(time)
