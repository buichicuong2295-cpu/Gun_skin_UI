## ScreenMgr (autoload) — ported from src/base/screen/ScreenMgr.js (+ MyLayer.js / GameLoop.js)
## viewScreenById(id) builds the screen registered for that id and makes it the current scene; popups are children
## of the running scene (PopupManager.getParentForPopup) so they go away with it, like cc.director.runScene.
## Screens register a factory: ScreenMgr.registerScreen(SCREEN_ID.LOBBY, func(): return LobbyScene.new())
## GameLoop: addFunction(key, callable(dt)) runs every frame; time spent in background is given back on resume
## (MyLayer.startLoop deltaTimeFrozen).
extends Node

const SCREEN_ID := {
	"LOGIN": 0, "LOBBY": 2, "BAUCUA": 4, "LATCA": 5, "BINGO": 99, "LOADING_H5": 6, "LOGIC_PHYSIC": 9, "ATW": 12,
	"WHEEL": 13, "BUBBLE_SHARK": 16, "EVENT_14": 20, "POKER": 21, "ROOM_NORMAL": 22,
	"ROOM_VIP": 23, "ROOM_VIP_ROYAL": 24, "ROOM_AQUARIUM": 25, "ROOM_DRAGON_PALACE": 26,
	"EVENT_27": 28, "EVENT_28": 29, "EVENT_37": 30, "ENDLESS_BOSS": 100,
}
const FREEMODE_SCREENS := [22, 23, 24, 25, 26]

signal screen_changed(screen_id: int)

var _previousScreenId := -1
var _currentScreenId := -1
var _nextScreenId := -1
var _factories: Dictionary = {}  # screen id -> Callable returning Node
var _current: Node = null

# GameLoop
var _loop: Array = []  # [key, Callable]
var _pausedAtMsec := 0
var _frozenDt := 0.0
var totalTime := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Android back -> ui_cancel, handled by the topmost popup (PopupBehavior) or the screen
	get_tree().quit_on_go_back = false


func registerScreen(screen_id: int, factory: Callable) -> void:
	_factories[screen_id] = factory


func hasScreen(screen_id: int) -> bool:
	return _factories.has(screen_id)


## viewScreenById(screenId, enteredCallback, drawedCallback): duplicate calls while loading the same screen are ignored
func viewScreenById(screen_id: int, entered_callback: Callable = Callable(), drawed_callback: Callable = Callable(),
		skip_load_res := false) -> void:
	if _nextScreenId == screen_id:
		return
	if not _factories.has(screen_id):
		push_error("ScreenMgr: no screen registered for id %d" % screen_id)
		return
	_nextScreenId = screen_id
	# LoaderScene: the screen's resources (ResourceManager.getResourcesForScene) behind the loading screen first;
	# nothing to load (cached, or ResourceManager off as in tests) -> the screen on the next frame, as before
	if not skip_load_res and LoaderScene.loadForScreen(screen_id, _runScene.bind(screen_id, entered_callback, drawed_callback)):
		return
	_runScene.call_deferred(screen_id, entered_callback, drawed_callback)


func goToLobby() -> void:
	viewScreenById(SCREEN_ID.LOBBY)


func _runScene(screen_id: int, entered_callback: Callable, drawed_callback: Callable) -> void:
	var scene: Node = (_factories[screen_id] as Callable).call()
	if scene == null:
		_nextScreenId = -1
		return
	if entered_callback.is_valid():
		scene.ready.connect(func(): entered_callback.call_deferred(), CONNECT_ONE_SHOT)
	if drawed_callback.is_valid():
		scene.ready.connect(func():
			await RenderingServer.frame_post_draw
			drawed_callback.call(), CONNECT_ONE_SHOT)
	get_tree().change_scene_to_node(scene)
	_current = scene
	_previousScreenId = _currentScreenId
	_currentScreenId = screen_id
	_nextScreenId = -1
	screen_changed.emit(screen_id)


func getCurrScreen() -> Node:
	return _current if is_instance_valid(_current) else null


func getCurScreenId() -> int:
	return _currentScreenId


func isCurrentScreenId(screen_id: int) -> bool:
	return screen_id == _currentScreenId


func getPreviousScreenId() -> int:
	return _previousScreenId


func resetScreenId() -> void:
	_currentScreenId = -1


func isInFreemodeScreen() -> bool:
	return FREEMODE_SCREENS.has(_currentScreenId)


# ──────────────────────── GameLoop ────────────────────────

func addFunction(key: String, fn: Callable) -> void:
	for e in _loop:
		if e[0] == key:
			return
	_loop.append([key, fn])


func removeFunction(key: String) -> void:
	_loop = _loop.filter(func(e): return e[0] != key)


func hasFunction(key: String) -> bool:
	return _loop.any(func(e): return e[0] == key)


func _process(delta: float) -> void:
	var dt := delta + _frozenDt
	_frozenDt = 0.0
	for e in _loop.duplicate():
		var fn: Callable = e[1]
		if fn.is_valid():
			fn.call(dt)
	totalTime += dt


# ──────────────────────── Pause / resume (cc.game.EVENT_HIDE / EVENT_SHOW) ────────────────────────

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			if _pausedAtMsec == 0:
				_pausedAtMsec = Time.get_ticks_msec()
				_callScreen(&"onGamePaused")
		NOTIFICATION_APPLICATION_RESUMED:
			if _pausedAtMsec > 0:
				_frozenDt = (Time.get_ticks_msec() - _pausedAtMsec) / 1000.0
				_pausedAtMsec = 0
				_callScreen(&"onGameResumed")
		NOTIFICATION_WM_GO_BACK_REQUEST:
			var ev := InputEventAction.new()
			ev.action = &"ui_cancel"
			ev.pressed = true
			Input.parse_input_event(ev)


func _callScreen(method: StringName) -> void:
	var s := getCurrScreen()
	if s and s.has_method(method):
		s.call(method)
