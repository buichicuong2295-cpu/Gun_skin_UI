## Localization — ported from src/base/config/LanguageMgr.js (fr.Localization)
## JS `fr.Localization.text(key, mapUnit)` -> `Localization.text(key, mapUnit)`.
## Text files: res_<market>/localizeText/<langFile> -> assets/markets/<mk>/localizeText/ (tools/pipeline/build_assets.py).
## Missing key -> returns the key itself (same as getStringForKey).
## Text sheets swapped per language (addTextSheet: sheet_text_0_<cc>...) are handled by the resource layer, not here.
class_name Localization
extends RefCounted

static var _currLanguageType: int = -1
static var _currLanguage: Dictionary = {}
## fileName -> parsed json ({"text": {...}})
static var _assetLanguage: Dictionary = {}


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
