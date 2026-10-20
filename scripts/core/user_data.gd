## UserData — ported from src/game/system/logic/UserData.js (fr.UserData, cc.sys.localStorage on native)
## Values live in user://local_storage.cfg. `with_user_id` appends the logged-in user id to the key like JS.
class_name UserData
extends RefCounted

const PATH := "user://local_storage.cfg"
const SECTION := "storage"

static var _cfg: ConfigFile = null
## game.userData.getId(), set after login
static var currentUserId: int = 0


static func _store() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg


static func _key(key: String, with_user_id: bool) -> String:
	return key + str(currentUserId) if with_user_id else key


## raw stored value or null (ConfigFile.get_value errors on a missing key when the default is null)
static func _read(key: String) -> Variant:
	var cfg := _store()
	return cfg.get_value(SECTION, key) if cfg.has_section_key(SECTION, key) else null


static func getStringFromKey(key: String, default_value: String = "", with_user_id: bool = false) -> String:
	var v = _read(_key(key, with_user_id))
	return default_value if v == null else str(v)


static func setStringFromKey(key: String, value: String, with_user_id: bool = false) -> void:
	_store().set_value(SECTION, _key(key, with_user_id), value)
	_cfg.save(PATH)


static func getNumberFromKey(key: String, default_value: float = 0, with_user_id: bool = false) -> float:
	var v = _read(_key(key, with_user_id))
	if v == null or (v is String and not (v as String).is_valid_float()):
		return default_value
	return float(v)


static func setNumberFromKey(key: String, value: float, with_user_id: bool = false) -> void:
	if key == "":
		return
	_store().set_value(SECTION, _key(key, with_user_id), value)
	_cfg.save(PATH)


static func getBoolFromKey(key: String, default_value: bool = false, with_user_id: bool = false) -> bool:
	var v = _read(_key(key, with_user_id))
	return default_value if v == null else bool(v)


static func setBoolFromKey(key: String, value: bool, with_user_id: bool = false) -> void:
	_store().set_value(SECTION, _key(key, with_user_id), value)
	_cfg.save(PATH)
