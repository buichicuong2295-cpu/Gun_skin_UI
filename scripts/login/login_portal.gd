## LoginPortal — ported from src/wrapper/Portal.js (fr.portal) + game.Localizer.getSessionKeyRequestUrl
## (src/game/localize/Localizer.js): the portal session key of a social access token over HTTP GET
## (login.zingplay.com / login-global / brazil-login ?service_name=getSessionKey), answer JSON {"error": 0, "sessionKey": ...}.
## Tests replace the HTTP call with httpGetHook (Callable(url: String, callback: Callable(isSuccess: bool, json: Variant))).
class_name LoginPortal
extends RefCounted

## fr.portal.LoginType
class LoginType:
	const UNKNOWN := "unknown"
	const FACEBOOK := "facebook"
	const ZALO := "zalo"
	const GOOGLE := "google"
	const ZINGME := "zingme"
	const ZACCOUNT := "zaccount"
	const ZPACCOUNT := "zpaccount"
	const GUEST := "guest"
	const APPLE := "apple"
	const VK := "vk"
	const OKRU := "ok"
	const LINE := "line"

const SUCCESS := 0
const GAME_ID := "202"
const DISTRIBUTION := "vng"
const CLIENT_INFO := "ica"
const TIMEOUT_REQ_SESSION_KEY := 12  # s
const SECRET_KEY := "6PPduq@=_@bCB^7H"

## test injection: replaces the HTTP GET of requestSessionKeyFromPortal / httpGetJSON
static var httpGetHook: Callable = Callable()


## fr.platformWrapper.getDeviceID (the LOGIN packet sends the same id)
static func getDeviceID() -> String:
	return OS.get_unique_id()


## gc.ORIGINAL_MARKET: the build market (GC.MARKET) as its LanguageType
static func _originalMarket() -> int:
	var code: String = GC.MARKET.get("countryCode", "")
	for lang in LangsConfig.CONFIG:
		if LangsConfig.CONFIG[lang].get("countryCode", "") == code:
			return lang
	return LangsConfig.VN


static func _mac(social: String, accessToken: String, deviceId: String, gameId: String, secretKey: String) -> String:
	return (social + accessToken + CLIENT_INFO + deviceId + gameId + secretKey).md5_text()


## game.localizer.getSessionKeyRequestUrl (Localizer(gc.ORIGINAL_MARKET))
static func getSessionKeyRequestUrl(social: String, accessToken: String, deviceId: String, secretKey: String) -> String:
	var market := _originalMarket()
	var params := "&distribution=" + DISTRIBUTION + "&clientInfo=" + CLIENT_INFO + "&social=" + social \
			+ "&accessToken=" + accessToken + "&deviceId=" + deviceId
	if market == LangsConfig.RU and (social == LoginConstant.SOCIAL_NAME["VK"] or social == LoginConstant.SOCIAL_NAME["OKRU"]):
		return "https://login-global.zingplay.com/?service_name=getSessionKey&gameId=202" + params \
				+ "&mac=" + _mac(social, accessToken, deviceId, "202", secretKey)
	if not GC.isLive():
		return "https://login.zingplay.com/?service_name=getSessionKey&gameId=202" + params
	match market:
		LangsConfig.AR, LangsConfig.PT:
			return "https://login-global.zingplay.com/?service_name=getSessionKey&gameId=ica" + params \
					+ "&mac=" + _mac(social, accessToken, deviceId, "ica", secretKey)
		LangsConfig.BR, LangsConfig.MX, LangsConfig.US, LangsConfig.CL, LangsConfig.ES, LangsConfig.PE, LangsConfig.CO:
			return "https://brazil-login.zingplay.com/?service_name=getSessionKey&gameId=ica" + params \
					+ "&mac=" + _mac(social, accessToken, deviceId, "ica", secretKey)
	return "https://login.zingplay.com/?service_name=getSessionKey&gameId=202" + params


## fr.portal.requestSessionKeyFromPortal(social, accessToken, callback(isSuccess, data)): data["sessionKey"] on success;
## a timeout (12 s), a non-200 answer or a bad body -> callback(false, {"error": 1})
static func requestSessionKeyFromPortal(social: String, accessToken: String, callback: Callable) -> void:
	var url := getSessionKeyRequestUrl(social, accessToken, getDeviceID(), SECRET_KEY)
	print("[Login] <requestSessionKeyFromPortal> social = ", social)
	var onResponse := func(isSuccess: bool, data: Variant) -> void:
		if isSuccess and data is Dictionary and int(data.get("error", -1)) == SUCCESS:
			callback.call(true, data)
		else:
			callback.call(false, data if data is Dictionary else {"error": 1})
	httpGetJSON(url, onResponse, TIMEOUT_REQ_SESSION_KEY)


## NetworkUtil.httpGetJSON(url, callback(isSuccess, jsonObject))
static func httpGetJSON(url: String, callback: Callable, timeoutSec: float = 10.0) -> void:
	if httpGetHook.is_valid():
		httpGetHook.call(url, callback)
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		callback.call(false, {"error": 1})
		return
	var http := HTTPRequest.new()
	http.timeout = timeoutSec
	tree.root.add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			callback.call(false, {"error": 1})
			return
		var json = JSON.parse_string(body.get_string_from_utf8())
		callback.call(json != null, json if json != null else {"error": 1}))
	if http.request(url) != OK:
		http.queue_free()
		callback.call(false, {"error": 1})


## fr.portal.logout: the SDK of the current login type
static func logout() -> void:
	match LoginData.getInstance().getLoginType():
		LoginType.FACEBOOK:
			SocialLogin.getInstance().facebookLogout()
		LoginType.GOOGLE:
			SocialLogin.getInstance().googleLogout()
