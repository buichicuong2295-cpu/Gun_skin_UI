## GC — ported subset of gc.* (src/gamemgr/GameConfig.js, src/config/ServerConfig.js)
## Server is chosen by res://config_env.json {"ServerConnect": "local|dev|sandbox|live|happy", "UserId": 123,
## "Market": "vn|br|gl|..."}
## (gitignored). Missing file -> local, same as the Cocos win simulator (ServerConfig.js). Never defaults to live.
class_name GC
extends RefCounted

const CLIENT_VERSION := 335  # 336+: the server sends the rank table with Ca Ho (id 8), 334..335 get it without; gc.CLIENT_VERSION: >= 334 the server sends membership 4037 (VIP_CONFIG.CLIENT_VERSION_MEMBER_SHIP_6) and the proto broadcast
const SERVER_INFO_EXP := 3  # minutes

const SERVER_LOCAL := 0
const SERVER_DEV := 1
const SERVER_SANDBOX := 2
const SERVER_LIVE := 3
const SERVER_HAPPY := 4
const SERVER_NAMES := {"local": SERVER_LOCAL, "dev": SERVER_DEV, "sandbox": SERVER_SANDBOX, "live": SERVER_LIVE, "happy": SERVER_HAPPY}

## gc.DEFAULT_LANGUAGE (LanguageType). Build-time market; Localization.changeLanguage updates it like JS.
static var DEFAULT_LANGUAGE: int = LangsConfig.VN
## langs_config entry of the build market (packageName, resPath, currency...)
static var MARKET: Dictionary = LangsConfig.CONFIG[LangsConfig.VN]

static var SERVER_ID: int = SERVER_LOCAL
## the server of the build (config_env.json at boot); SERVER_ID follows the cheat server change
static var ENV_SERVER_ID: int = SERVER_LOCAL
## Login-with-ID for local server (IDLoginLayer)
static var LOGIN_USER_ID: int = 0
## config_env.json "PacketLog": true -> Net writes every packet to user://packets.log (packet parity, plan §5)
static var PACKET_LOG := false
## config_env.json "PackageName": the app id of the build (android package_name / ios bundle_id, written by the CI),
## "" = the market's langs_config packageName (getPackageName)
static var PACKAGE_NAME := ""
## Enabled only in the isolated ICA Skin QA build.
static var PROTOTYPE_SERVER := ""


static func loadEnv() -> void:
	var path := "res://config_env.json"
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and SERVER_NAMES.has(data.get("ServerConnect", "")):
		SERVER_ID = SERVER_NAMES[data["ServerConnect"]]
		ENV_SERVER_ID = SERVER_ID
	if data is Dictionary:
		PROTOTYPE_SERVER = str(data.get("PrototypeServer", ""))
		LOGIN_USER_ID = int(data.get("UserId", 0))
		PACKET_LOG = bool(data.get("PacketLog", false))
		PACKAGE_NAME = str(data.get("PackageName", ""))
		setMarket(str(data.get("Market", "")))


## the build market by its country code (config_env.json "Market", written by the CI from the build folder's
## config.json "country", like the JS build's market): DEFAULT_LANGUAGE + MARKET. Unknown / empty: VN.
static func setMarket(countryCode: String) -> void:
	if countryCode == "":
		return
	for lang in LangsConfig.CONFIG:
		if LangsConfig.CONFIG[lang].get("countryCode", "") == countryCode:
			DEFAULT_LANGUAGE = lang
			MARKET = LangsConfig.CONFIG[lang]
			return
	push_warning("[GC] unknown market %s, keeping %s" % [countryCode, MARKET.get("countryCode", "")])


## fr.platformWrapper.getPackageName: the build's app id (the IAP config / validate of the server go by it)
static func getPackageName() -> String:
	return PACKAGE_NAME if PACKAGE_NAME != "" else str(MARKET.get("packageName", ""))


static func isLocal() -> bool:
	return SERVER_ID == SERVER_LOCAL


static func isLive() -> bool:
	return SERVER_ID == SERVER_LIVE


## a live release build: no id login (LoginRequest userID -1), no cheat. Not the editor on live (the Cocos win
## simulator: config_env.json only picks the server there, gc.SERVER_ID stays local, the id is sent) and not a dev
## build switched to live by the cheat
static func isLiveBuild() -> bool:
	return ENV_SERVER_ID == SERVER_LIVE and not OS.has_feature("editor")


## Godot only: a weak phone (docs/low_end_android.md): Android on a 32-bit build (Galaxy A10...) or under 3.5 GB of RAM.
## For cheaper visuals there (nothing uses it yet: half-rate spines for every plain fish did not help on the A10).
## lowEndOverride 0 / 1 forces it (tests).
static var lowEndOverride := -1
static var _lowEnd := -1


static func isLowEndDevice() -> bool:
	if lowEndOverride >= 0:
		return lowEndOverride == 1
	if _lowEnd < 0:
		var ram: int = OS.get_memory_info().get("physical", 0)
		if ram <= 0 and FileAccess.file_exists("/proc/meminfo"):  # Android: get_memory_info has no "physical"
			var m := RegEx.create_from_string("MemTotal:\\s+(\\d+) kB").search(FileAccess.get_file_as_string("/proc/meminfo"))
			ram = int(m.get_string(1)) * 1024 if m else 0
		_lowEnd = 1 if OS.get_name() == "Android" and (Engine.get_architecture_name() == "arm32" \
			or (ram > 0 and ram < 3584 * 1024 * 1024)) else 0
		print("[GC] low-end device: ", _lowEnd == 1, " (", Engine.get_architecture_name(), ", RAM ", ram / 1048576, " MB)")
	return _lowEnd == 1


## resPath "res_vn/" -> res://assets/markets/vn/<rel> (several markets share res_gl/)
static func marketPath(rel: String, lang_config: Dictionary = MARKET) -> String:
	return "res://assets/markets/%s/%s" % [lang_config["resPath"].trim_prefix("res_").trim_suffix("/"), rel]


## gc.getClientVersion: packageName.appVersion-scriptVersion
static func getClientVersion() -> String:
	return "%s.%s-%s" % [MARKET["packageName"], ProjectSettings.get_setting("application/config/version", "0"), "godot"]
