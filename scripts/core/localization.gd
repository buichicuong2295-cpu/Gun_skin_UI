## Localization — ported from src/base/config/LanguageMgr.js (fr.Localization)
## JS `fr.Localization.text(key, mapUnit)` -> `Localization.text(key, mapUnit)`.
## Text files: res_<market>/localizeText/<langFile> -> assets/markets/<mk>/localizeText/ (tools/pipeline/build_assets.py).
## Missing key -> returns the key itself (same as getStringForKey).
## Text sheets (images with text: titles, stamps) follow the language like addTextSheet / replaceTextSheet: the build's
## sheet_text_0 / 1 / 2 / e16 frames are remapped to the language's sheet_text_*_<countryCode> (localizeTexturePath,
## used by ResMgr and BaseNode._collect). setOptionLanguage (boot) applies the cached choice ("cache_language").
## (The lang files' "img" / "sound" tables are empty in every market: the JS never reads them.)
class_name Localization
extends RefCounted

## LanguageMgr.addTextSheet mapKeyAndPrefix: res keys of the text sheets
const TEXT_SHEET_KEYS := ["sheet_text_0", "sheet_text_1", "sheet_text_2", "sheet_text_e16"]
## the UserData key of the chosen language (GuiChooseLanguage / LoginNetworkManager)
const CACHE_LANGUAGE_KEY := "cache_language"

static var _currLanguageType: int = -1
static var _currLanguage: Dictionary = {}
## fileName -> parsed json ({"text": {...}})
static var _assetLanguage: Dictionary = {}
## language of the text sheets (-1: not chosen yet -> GC.DEFAULT_LANGUAGE, like LobbyModule._firstLoadDefaultTextSheet)
static var _textSheetLanguage: int = -1
## frames folder of a build text sheet -> the current language's ("" when it is the same)
static var _textSheetFolders: Dictionary = {}
static var _localizedPathCache: Dictionary = {}


## setLanguage(langType): loads lang file of that language (cached per file)
static func setLanguage(lang_type: int) -> bool:
	if not LangsConfig.CONFIG.has(lang_type):
		lang_type = LangsConfig.VN
	if lang_type == _currLanguageType:
		return false
	var cfg: Dictionary = LangsConfig.CONFIG[lang_type]
	var file_name: String = cfg["langFile"] if cfg["langFile"] != "" else "lang_VI.json"
	_currLanguageType = lang_type
	if not _assetLanguage.has(file_name):
		var path := GC.marketPath("localizeText/" + file_name, cfg)
		if not FileAccess.file_exists(path):
			path = GC.marketPath("localizeText/" + file_name)  # the build market's copy (res_vn has lang_EN too)
		if not FileAccess.file_exists(path):
			push_error("Localization: missing %s" % path)
			return false
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		_assetLanguage[file_name] = data if data is Dictionary else {}
	_currLanguage = _assetLanguage[file_name]
	return true


## changeLanguage: gc.DEFAULT_LANGUAGE = code (then setLanguage)
static func changeLanguage(language_code: int) -> void:
	GC.DEFAULT_LANGUAGE = language_code


## setOptionLanguage (native branch): the cached language when the market lists it, else config.json defaultLang
## -> changeLanguage + setLanguage, and the text sheets of that language. Called at boot before the first screen.
static func setOptionLanguage() -> int:
	var defaultLang := getDefaultLanguage()
	var cacheLanguage := int(UserData.getNumberFromKey(CACHE_LANGUAGE_KEY, LangsConfig.NONE))
	# (portal language: no portal state in this port; JS drops it for VN anyway)
	if cacheLanguage in getListLang():
		defaultLang = cacheLanguage
	changeLanguage(defaultLang)
	setLanguage(defaultLang)
	replaceTextSheet(defaultLang)
	return defaultLang


## fr.ClientConfig.getListLang: the market's config.json listLang
static func getListLang() -> Array:
	var out := []
	var l = _clientConfig().get("listLang", [])
	if l is Array:
		for v in l:
			out.append(int(v))
	return out


## fr.ClientConfig.getDefaultLanguage: config.json defaultLang (VN when missing / 0)
static func getDefaultLanguage() -> int:
	var v = _clientConfig().get("defaultLang", LangsConfig.VN)
	return int(v) if (v is float or v is int) else LangsConfig.VN


static func _clientConfig() -> Dictionary:
	var path := GC.marketPath("config.json")
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


## replaceTextSheet / addTextSheet(language_code): the text sheets of that language's country (res
## sheet_text_*_<countryCode>); a sheet the language has none of keeps the build's
static func replaceTextSheet(language_code: int) -> void:
	_textSheetLanguage = language_code
	_textSheetFolders.clear()
	_localizedPathCache.clear()
	var cfg: Dictionary = LangsConfig.CONFIG.get(language_code, {})
	var countryCode: String = cfg.get("countryCode", "")
	var consts: Dictionary = (load("res://scripts/core/res.gd") as GDScript).get_script_constant_map()
	for key: String in TEXT_SHEET_KEYS:
		var oldSheet: String = consts.get(key, "")
		var newSheet: String = consts.get(key + "_" + countryCode, "")
		if oldSheet == "" or newSheet == "" or newSheet == oldSheet:
			continue
		_textSheetFolders[_sheetFramesFolder(oldSheet)] = _sheetFramesFolder(newSheet)


static func getTextSheetLanguage() -> int:
	if _textSheetLanguage < 0:
		replaceTextSheet(GC.DEFAULT_LANGUAGE)
	return _textSheetLanguage


## ".../texture/sheet/text-0-vn.png" -> ".../texture/sheet/frames/text-0-vn/" (tools/pipeline/build_ui.py layout)
static func _sheetFramesFolder(sheet: String) -> String:
	return sheet.get_base_dir() + "/frames/" + sheet.get_file().get_basename() + "/"


## a frame of a build text sheet -> the same frame in the current language's sheet (when that sheet has it); any
## other path is returned as it is
static func localizeTexturePath(path: String) -> String:
	if not path.contains("/frames/text-"):
		return path
	getTextSheetLanguage()
	if _textSheetFolders.is_empty():
		return path
	if _localizedPathCache.has(path):
		return _localizedPathCache[path]
	var out := path
	for oldFolder: String in _textSheetFolders:
		if path.begins_with(oldFolder):
			var candidate: String = _textSheetFolders[oldFolder] + path.substr(oldFolder.length())
			if ResourceLoader.exists(candidate):
				out = candidate
			break
	_localizedPathCache[path] = out
	return out


## a layout's text sheet image (BaseNode._collect): `prop` of `node` (texture / texture_normal...) follows the language;
## the layout's own frame is kept in the node meta so switching back restores it. True when it is a text sheet frame.
## An image the code loaded since (UIUtils.loadTexture: the profile's member rank name, txt_member_ship_<id>) is not
## put back to the layout's frame (it was, on entering the tree: every rank read "Ca He"): a text frame is followed
## from then on, any other image is left alone.
static func localizeNodeTexture(node: Object, prop: StringName) -> bool:
	var metaKey := StringName("localize_src_" + prop)
	var setKey := StringName("localize_set_" + prop)
	var src := ""
	if node.has_meta(metaKey):
		src = node.get_meta(metaKey)
		var now = node.get(prop)
		var nowPath := (now as Texture2D).resource_path if now is Texture2D else ""
		if nowPath != node.get_meta(setKey, nowPath):
			if not nowPath.contains("/frames/text-"):
				return true
			src = ResMgr.getFrameSourcePath(nowPath.get_file().trim_suffix(".tres"), nowPath)
			node.set_meta(metaKey, src)
	else:
		var tex = node.get(prop)
		if not tex is Texture2D or not (tex as Texture2D).resource_path.contains("/frames/text-"):
			return false
		src = (tex as Texture2D).resource_path
		node.set_meta(metaKey, src)
	var target := localizeTexturePath(src)
	var cur = node.get(prop)
	if cur is Texture2D and (cur as Texture2D).resource_path == target:
		node.set_meta(setKey, target)
		return true
	var newTex := load(target) as Texture2D
	if newTex:
		node.set(prop, newTex)
		node.set_meta(setKey, target)
	return true


static func reloadLocalizeFile() -> void:
	var current := _currLanguageType
	_currLanguageType = -1
	_assetLanguage.clear()
	setLanguage(current)


static func getStringForKey(key: String) -> String:
	if _currLanguageType < 0:
		setLanguage(GC.DEFAULT_LANGUAGE)
	var texts: Dictionary = _currLanguage.get("text", {})
	var value = texts.get(key, "")
	return value if value is String and value != "" else key


## fr.Localization.text
static func text(key: Variant, map_unit: Dictionary = {}) -> String:
	if not key is String and not key is StringName:
		return "UNDEFINED"
	var s := getStringForKey(str(key))
	if map_unit.is_empty() or GC.DEFAULT_LANGUAGE != LangsConfig.RU:
		return s
	return addRuUnit(s, map_unit)


## addRuUnit (RU plural units). NOTE: like the JS loop, only the first key of map_unit is applied.
static func addRuUnit(s: String, map_unit: Dictionary) -> String:
	if GC.DEFAULT_LANGUAGE != LangsConfig.RU:
		return s
	for k in map_unit:
		var value := int(map_unit[k])
		var last_digit := value % 10
		if last_digit == 1 and value % 100 != 11:
			return s.replace(k, RU_UNIT[k][1])
		if last_digit > 1 and last_digit < 5 and value % 100 != 10 + last_digit:
			return s.replace(k, RU_UNIT[k][2])
		return s.replace(k, RU_UNIT[k][5])
	return s


const RU_UNIT := {
	"@ru_gold_unit@": {1: "золото", 2: "золота", 5: "золота"},
	"@ru_second_unit@": {1: "секундк", 2: "секунды", 5: "секунд"},
	"@ru_day_unit@": {1: "день", 2: "день", 5: "дней"},
	"@ru_minute_unit@": {1: "минуту", 2: "минуты", 5: "минут"},
	"@ru_time_unit@": {1: "раз", 2: "раза", 5: "раз"},
	"@ru_fish_unit@": {1: "рыбу", 2: "рыбы", 5: "рыб"},
	"@ru_boss_unit@": {1: "золотую рыбу", 2: "золотой рыбы", 5: "золотых рыб"},
	"@ru_diamond_unit@": {1: "алмаз", 2: "алмаза", 5: "алмазаов"},
	"@ru_human_unit@": {1: "человек", 2: "человека", 5: "человека"},
	"@ru_mussel_unit@": {1: "гребешка", 2: "гребешков", 5: "гребешков"},
}
