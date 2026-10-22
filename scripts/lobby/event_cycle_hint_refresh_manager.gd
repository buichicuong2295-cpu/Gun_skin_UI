## EventCycleHintRefreshManager — ported from src/game/lobby/logic/EventCycleHintRefreshManager.js
## An event whose countdown ended while the server already said when its next cycle opens (RootEventData
## nextCycleReadyAt): instead of hiding the icon, wait until that time (+ GRACE_SECONDS), ask the info again, retry
## RETRY_DELAYS_SECONDS while the answer is still the expired cycle (or no answer within RESPONSE_WAIT_SECONDS),
## then refresh the UI. One state per event (Event15 / Prophecy don't share timers); a hint that used all its retries
## is not used again (no loop on the same timestamp). Timers are SceneTree timers, cancelled through a serial.
class_name EventCycleHintRefreshManager
extends RefCounted

const GRACE_SECONDS := 2.0
const RESPONSE_WAIT_SECONDS := 10.0
const RETRY_DELAYS_SECONDS := [5.0, 10.0]

static var _instance: EventCycleHintRefreshManager = null

## eventId -> State
var _states := {}
## eventId -> the readyAt whose retries are used up
var _consumedReadyAt := {}
var _serial := 0


static func getInstance() -> EventCycleHintRefreshManager:
	if _instance == null:
		_instance = EventCycleHintRefreshManager.new()
	return _instance


class State extends RefCounted:
	var pending := true
	var readyAt := 0.0
	var retryIndex := 0
	var requestInfo: Callable = Callable()
	var refreshUi: Callable = Callable()
	## the serial of the live request / fallback timer (0 = none): a fired timer with another serial is stale
	var requestTimer := 0
	var fallbackTimer := 0


## the timers and consumed hints of one event (clear login), or of all
func reset(eventId: int = 0) -> void:
	if eventId:
		_clearState(eventId)
		_consumedReadyAt.erase(eventId)
		return
	for key in _states.keys():
		_clearState(key)
	_consumedReadyAt = {}


## the icon's countdown ended: true = the manager waits for the next cycle (the caller keeps / locks the icon),
## false = no server hint (the caller hides / refreshes as before)
func handleExpired(eventId: int, data, requestInfo: Callable, refreshUi: Callable) -> bool:
	var now := _now()
	if data == null or not data.has_method(&"shouldWaitNextCycle") or not data.shouldWaitNextCycle(now):
		return false
	var readyAt: float = data.getNextCycleReadyAt()
	if _consumedReadyAt.get(eventId) == readyAt:
		return false
	var state: State = _states.get(eventId)
	if state and state.pending:
		return true
	# first request at nextCycleReadyAt + grace (clock skew / config commit of a few seconds)
	var delay := maxf(0.0, readyAt - now + GRACE_SECONDS)
	state = State.new()
	state.readyAt = readyAt
	state.requestInfo = requestInfo
	state.refreshUi = refreshUi
	_states[eventId] = state
	_scheduleRequest(eventId, delay)
	return true


## the info response is in (data already updated): true when it belonged to a pending wait and was handled
func onInfoUpdated(eventId: int, data) -> bool:
	var state: State = _states.get(eventId)
	if state == null or not state.pending:
		return false
	state.fallbackTimer = 0
	# still the expired cycle: the server is not ready yet, limited retries
	if _isExpired(data):
		_updatePendingReadyAt(state, data)
		return _retryOrFinish(eventId)
	if data != null and data.has_method(&"shouldWaitNextCycle") and data.shouldWaitNextCycle(_now()):
		_consumeReadyAt(eventId, state.readyAt)
	var refreshUi := state.refreshUi
	# cleared before the refresh so the icon can unlock its touch inside refreshUi
	_clearState(eventId)
	if refreshUi.is_valid():
		refreshUi.call()
	return true


## the icon keeps its touch locked while this is true
func isPending(eventId: int) -> bool:
	var state: State = _states.get(eventId)
	return state != null and state.pending


func _scheduleRequest(eventId: int, delaySeconds: float) -> void:
	var state: State = _states.get(eventId)
	if state == null or not state.pending:
		return
	_serial += 1
	var serial := _serial
	state.requestTimer = serial
	_after(delaySeconds, func():
		var s: State = _states.get(eventId)
		if s and s.requestTimer == serial:
			_requestInfo(eventId))


## ask the info, a fallback retry when no answer comes
func _requestInfo(eventId: int) -> void:
	var state: State = _states.get(eventId)
	if state == null or not state.pending:
		return
	state.requestTimer = 0
	state.fallbackTimer = 0
	if state.requestInfo.is_valid():
		state.requestInfo.call()
	# (a synchronous answer may have finished the wait)
	state = _states.get(eventId)
	if state == null or not state.pending:
		return
	_serial += 1
	var serial := _serial
	state.fallbackTimer = serial
	_after(RESPONSE_WAIT_SECONDS, func():
		var s: State = _states.get(eventId)
		if s and s.fallbackTimer == serial:
			_retryOrFinish(eventId))


func _retryOrFinish(eventId: int) -> bool:
	var state: State = _states.get(eventId)
	if state == null or not state.pending:
		return false
	state.fallbackTimer = 0
	if state.retryIndex < RETRY_DELAYS_SECONDS.size():
		var delay: float = RETRY_DELAYS_SECONDS[state.retryIndex]
		state.retryIndex += 1
		_scheduleRequest(eventId, delay)
		return true
	# retries used up: the hint is consumed, the UI follows the data it has
	_consumeReadyAt(eventId, state.readyAt)
	var refreshUi := state.refreshUi
	_clearState(eventId)
	if refreshUi.is_valid():
		refreshUi.call()
	return true


## the response is still an ended event (getTimeLeft first: RootEventData counts the current exp)
func _isExpired(data) -> bool:
	if data == null:
		return false
	if data.has_method(&"getTimeLeft"):
		return data.getTimeLeft() <= 0
	if data.has_method(&"isAvailable"):
		return not data.isAvailable()
	if data.has_method(&"shouldWaitNextCycle"):
		return data.shouldWaitNextCycle(_now())
	return false


## a new hint from the server while waiting: a new retry group
func _updatePendingReadyAt(state: State, data) -> void:
	if data == null or not data.has_method(&"getNextCycleReadyAt"):
		return
	var readyAt: float = data.getNextCycleReadyAt()
	if readyAt > 0 and readyAt != state.readyAt:
		state.readyAt = readyAt
		state.retryIndex = 0


func _consumeReadyAt(eventId: int, readyAt: float) -> void:
	if readyAt > 0:
		_consumedReadyAt[eventId] = readyAt


func _clearState(eventId) -> void:
	var state: State = _states.get(eventId)
	if state == null:
		return
	state.requestTimer = 0
	state.fallbackTimer = 0
	_states.erase(eventId)


## the time RootEventData compares its exp with (JS: Date.now())
static func _now() -> float:
	return TimeUtil.now()


## setTimeout on the SceneTree (no tree: never fires, like a timer of a stopped app)
static func _after(seconds: float, cb: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.create_timer(seconds, true, false, true).timeout.connect(cb)
