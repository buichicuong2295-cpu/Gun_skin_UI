## TutorialData — the tutorial state (src/game/tutorial_new/data/tutorialData.js + the version 1 `tutorial` object of
## src/game/tutorial/TutorialModule.js), filled from TUTORIAL_INFO_NEW (version 2, protobuf) / TUTORIAL_INFO (version 1).
## inTutorial(): the player is in the tutorial (version 2, or version 1 not finished) — other modules check it.
## The tutorial flow itself (TutorialLayerVersion2, quests, rewards) is NOT ported: the dev server sends no tutorial
## packet to new accounts (tools/scripts/probe_tutorial.gd, 2026-10-21) and the JS lobby no longer asks
## (MenuLayer popupConfirm commented out).
class_name TutorialData
extends RootNetworkHandler

const VERSION_1 := 1
const VERSION_2 := 2

static var _inst: TutorialData = null

var _versionTut := 0
var _isTutorial := false
var _isFinished := true
var _currentStepIndex := 0
var _steps: Array = []
var _timeToShowQuickFinish := 0.0
var _v1Available := false


static func getInstance() -> TutorialData:
	if _inst == null:
		_inst = TutorialData.new()
	return _inst


func clearLogin() -> void:
	_versionTut = 0
	_isTutorial = false
	_isFinished = true
	_currentStepIndex = 0
	_steps = []
	_timeToShowQuickFinish = 0
	_v1Available = false


func onDisconnect() -> void:
	clearLogin()


## version 2 in progress, or version 1 available and not finished (tutorial.inTutorial)
func inTutorial() -> bool:
	if _versionTut == VERSION_2:
		return _isTutorial and not _isFinished
	if _versionTut == VERSION_1:
		return _v1Available and not _isFinished
	return false


func canUseItemFreeMode() -> bool:
	return _currentStepIndex >= 2


func getVersionTut() -> int: return _versionTut
func isTutorial() -> bool: return _isTutorial
func isFinished() -> bool: return _isFinished
func getCurrentStepIndex() -> int: return _currentStepIndex
func getSteps() -> Array: return _steps


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.TUTORIAL_INFO_NEW:
			onInfoResponse(Proto.decode("tutorial.ResponseTutorialInfo", InPacket.new(data).getFlatBuffer()))
			return true
		ProtoCmd.TUTORIAL_FINISH:
			_isFinished = true
			return true
		PacketId.TUTORIAL_INFO:
			var p := InPacket.new(data)
			var available := p.getBool()
			var finished := p.getBool()
			onInfoResponseV1(available, finished, p.getInt() if available and not finished else 0)
			return true
	return false


## tutorialManager.onInfoResponse (ResponseTutorialInfo)
func onInfoResponse(r: Dictionary) -> void:
	_versionTut = VERSION_2
	_currentStepIndex = int(r.get("currentStepIndex", 0))
	_isTutorial = bool(r.get("isTutorial", false))
	_isFinished = bool(r.get("isFinished", true))
	_steps = r.get("steps", [])
	_timeToShowQuickFinish = SystemModule.getInstance().serverTime2ClientTime(float(r.get("timeToShowQuickFinish", 0)))


## TutorialModule.onTutorialInfoResponse (version 1): current step = the last finished one + 1
func onInfoResponseV1(available: bool, finished: bool, step: int) -> void:
	_versionTut = VERSION_1
	_v1Available = available
	_isFinished = finished
	_currentStepIndex = step + 1 if available and not finished else 0
