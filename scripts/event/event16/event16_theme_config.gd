## Event16ThemeConfig — src/game/event/event16/Event16ThemeConfig.js: the art / text of the current theme from
## e16_theme_config.json (the "isDefault" one until CONSTANTS EVENT16_THEME picks another).
class_name Event16ThemeConfig
extends RefCounted

const CONFIG_PATH := "res://assets/common/config/common/e16_theme_config.json"
const T := Event16Constants.THEME
## the festival fish spine per theme (FestivalFish._getSpineAtlas)
const FISH_SPINES := {T.SUMMER: "summer", T.XMAS: "xmas", T.TET: "tet", T.WOMAN: "woman", T.LABOUR: "labor",
	T.MID_AUTUMN: "mid_autumn", T.HALLOWEEN: "halloween", T.FALL: "fall", T.LOVE: "love", T.QIXI_FESTIVAL: "qixi",
	T.LAC_VIET: "lac_viet", T.BLACK_FRIDAY: "black_friday"}

var _configData: Dictionary = {}
var _theme := T.FRUIT
var _config: Dictionary = {}


func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	_configData = d if d is Dictionary else {}
	for themeId in _configData:
		if _configData[themeId].get("isDefault", false):
			_theme = int(themeId)
			break
	_config = _configData.get(str(_theme), {})


## setTheme(theme): unknown themes are ignored
func setTheme(theme: int) -> void:
	if not _configData.has(str(theme)):
		return
	_theme = theme
	_config = _configData[str(theme)]


func getTheme() -> int:
	return _theme


## the theme sheet base name: event16_sheet_<name> (res/texture/event16/...)
func getThemeName() -> String:
	return str(_config.get("themeName", "FRUIT")).to_lower()


func getEventBannerTitle() -> String: return str(_config.get("eventBannerTitle", ""))
func getCatchE16FishTitle() -> String: return str(_config.get("catchE16FishTitle", ""))
func getEventLayerTitle() -> String: return str(_config.get("eventLayerTitle", ""))
func getFishSpritePrefix() -> String: return "Tiencalehoi_"
func getEventBannerRibbon() -> String: return str(_config.get("eventBannerRibbon", "ribbon_red.png"))
func getFishNameKey() -> String: return str(_config.get("fishNameKey", ""))
func getEventTokenKey() -> String: return str(_config.get("eventTokenKey", ""))
func getEventNameKey() -> String: return str(_config.get("eventNameKey", ""))
func getFishName() -> String: return Localization.text(getFishNameKey())
func getEventTokenName() -> String: return Localization.text(getEventTokenKey())
func getEventName() -> String: return Localization.text(getEventNameKey())
func getCCSFolder() -> String: return str(_config.get("ccsFolder", "fruit"))


## the festival fish spine atlas name of the theme (Tiencalehoi_<suffix>)
func getFishSpineSuffix() -> String:
	return FISH_SPINES.get(_theme, "fruit")


## the board avatar position (FestivalFishBoard), percent of the board
func getAvatarPosPercent() -> Vector2:
	var p: Dictionary = _config.get("boardAvatarPercent", {"x": 0.5, "y": 0.8})
	return Vector2(float(p.get("x", 0.5)), float(p.get("y", 0.8)))
