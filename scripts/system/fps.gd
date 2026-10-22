## FPS — ported from src/base/FPS.js (the free-mode frame rate setting: 60, or 30 when "battery saving" is on)
## Only the saved setting is kept here; the room applying FREE_MODE_FPS (RoomScene.js setAnimationInterval) is a TODO
## of the room port.
class_name FPS
extends RefCounted

const DEFAULT_FPS := 60
const LOBBY_FPS := 60
const DISPLAY_STATS_KEY := "DISPLAY_STATS_SETTING"
const SETTING_KEY := "FPS_FREE_MODE_SETTING"

static var FREE_MODE_FPS: int = DEFAULT_FPS
static var _loaded := false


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
