## FPS — ported from src/base/FPS.js (the free-mode frame rate setting: 60, or 30 when "battery saving" is on)
## The room applies it (RoomScene.js onEnterTransitionDidFinish: cc.director.setAnimationInterval(1 / FREE_MODE_FPS))
## and puts the frame rate back on exit (onExit: 1 / GAME_CONFIG.MAX_FPS): applyFreemodeFPS / restoreFPS, on
## Engine.max_fps.
class_name FPS
extends RefCounted

const DEFAULT_FPS := 60
const LOBBY_FPS := 60
const DISPLAY_STATS_KEY := "DISPLAY_STATS_SETTING"
const SETTING_KEY := "FPS_FREE_MODE_SETTING"
const MAX_FPS := 60  # GAME_CONFIG.MAX_FPS

static var FREE_MODE_FPS: int = DEFAULT_FPS
static var _loaded := false
static var _savedMaxFps := -1  # Engine.max_fps before the room capped it (-1: not capped)


static func loadSetting() -> void:
	_loaded = true
	FREE_MODE_FPS = int(UserData.getNumberFromKey(SETTING_KEY, DEFAULT_FPS))


static func saveSetting() -> void:
	UserData.setNumberFromKey(SETTING_KEY, FREE_MODE_FPS)


## FPS.setFreemodeFPS(fps, save): JS `save = save || true` always saves
static func setFreemodeFPS(fps: int, _save: bool = true) -> void:
	_loaded = true
	FREE_MODE_FPS = fps
	saveSetting()


static func is60FPSFreemode() -> bool:
	if not _loaded:
		loadSetting()
	return FREE_MODE_FPS == 60


## RoomScene.onEnterTransitionDidFinish: the battery saver (FREE_MODE_FPS < 60) caps the frame rate in the room
static func applyFreemodeFPS() -> void:
	if not _loaded:
		loadSetting()
	if FREE_MODE_FPS >= MAX_FPS or FREE_MODE_FPS <= 0:
		return
	if _savedMaxFps < 0:
		_savedMaxFps = Engine.max_fps
	Engine.max_fps = FREE_MODE_FPS


## RoomScene.onExit: the frame rate the game had before the room (GAME_CONFIG.MAX_FPS in the JS)
static func restoreFPS() -> void:
	if _savedMaxFps < 0:
		return
	Engine.max_fps = _savedMaxFps
	_savedMaxFps = -1
