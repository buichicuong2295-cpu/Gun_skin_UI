## RewardOpeningQueueManager — ported from src/game/item/RewardOpeningQueueManager.js
## Opening flows (blind box open / reward / combine, card chests, event 30 rewards) one at a time: enqueue({type, key,
## run(done), cancel()}); the next starts when `done` is called. clear() cancels everything (stale `done` ignored).
## TODO(GĐ3): wait for the lobby's first load (LobbyModule addLazyFunc) before starting, as the JS.
class_name RewardOpeningQueueManager
extends RefCounted

const TYPE_UNKNOWN := "unknown"
const TYPE_BLIND_BOX_OPEN := "blind_box_open"
const TYPE_BLIND_BOX_REWARD := "blind_box_reward"
const TYPE_BLIND_BOX_COMBINE := "blind_box_combine"
const TYPE_EVENT30_REWARD_FLOW := "event30_reward_flow"
const TYPE_CARD_CHEST_FLOW := "card_chest_flow"
const TYPE_PREFIX_BLIND_BOX := "blind_box"

static var _instance: RewardOpeningQueueManager = null

var _queue: Array = []  # Dictionary {type, key, run: Callable(done), cancel: Callable, version}
var _activeTask = null
var _version := 0


static func getInstance() -> RewardOpeningQueueManager:
	if _instance == null:
		_instance = RewardOpeningQueueManager.new()
	return _instance


func enqueue(task: Dictionary) -> void:
	if not (task.get("run") is Callable and (task["run"] as Callable).is_valid()):
		return
	task["type"] = task.get("type", TYPE_UNKNOWN)
	task["key"] = task.get("key", task["type"])
	task["version"] = _version
	_queue.append(task)
	_processNext()


func clear() -> void:
	var active = _activeTask
	var pending := _queue.duplicate()
	_version += 1
	_queue = []
	_activeTask = null
	if active and active.get("cancel") is Callable and (active["cancel"] as Callable).is_valid():
		active["cancel"].call()
	for t in pending:
		if t.get("cancel") is Callable and (t["cancel"] as Callable).is_valid():
			t["cancel"].call()


func isBusy() -> bool:
	return _activeTask != null or _queue.size() > 0


func hasPendingType(type: String) -> bool:
	return _queue.any(func(t): return t["type"] == type)


func removePendingType(type: String) -> int:
	var before := _queue.size()
	_queue = _queue.filter(func(t): return t["type"] != type)
	return before - _queue.size()


func hasPendingTypePrefix(prefix: String) -> bool:
	return prefix != "" and _queue.any(func(t): return (t["type"] as String).begins_with(prefix))


func _processNext() -> void:
	if _activeTask != null or _queue.is_empty():
		return
	var task: Dictionary = _queue.pop_front()
	_activeTask = task
	(task["run"] as Callable).call(_createDone(task))


func _createDone(task: Dictionary) -> Callable:
	var state := {"called": false}
	return func():
		if state["called"]:
			return
		state["called"] = true
		if task["version"] != _version:
			return
		if _activeTask == task:
			_activeTask = null
		_processNext()
