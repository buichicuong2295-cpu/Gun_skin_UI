## Facebook / Google login (LoginManager.loginFacebook / loginGoogle -> SocialLogin -> LoginPortal session key ->
## connectAndLogin), offline: fake plugin singletons (SocialLogin.setPlugins), the portal HTTP stubbed
## (LoginPortal.httpGetHook), the connect + handshake + LOGIN replaced (LoginManager.connectHook) and the LOGIN packet
## built by LoginNetworkManager.buildLoginRequest.
## Checks: SDK success -> session key -> the LOGIN packet carries it (+ cached, auto login next start); SDK failure /
## cancel -> the retry popup (retry = a new SDK login); session key failure -> the retry popup; no plugin -> nothing
## crashes (JS failure popup from LoginManager, "not available" from the login screen buttons); logout clears the cache;
## the live session key URLs per market (mac).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_social_login.gd
extends Node

const SK := "SK_TEST_123"

var _fail := 0
var _urls: Array = []
var _connects := 0
var _sessionKeyError := false
var _scene: Control


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


class FakeFacebook:
	extends Object
	signal login_completed(result: Dictionary)
	signal login_cancelled()
	var mode := "ok"  # ok | cancel | error | silent
	var logins := 0
	var logouts := 0
	var loggedIn := false

	func login(_permissions: Array) -> void:
		logins += 1
		match mode:
			"ok":
				loggedIn = true
				login_completed.emit({"token": "FBTOKEN", "user_id": "FBUSER"})
			"cancel":
				login_cancelled.emit()
			"error":
				login_completed.emit({"error": "boom"})

	func logout() -> void:
		logouts += 1
		loggedIn = false

	func is_logged_in() -> bool:
		return loggedIn


class FakeFirebase:
	extends Object
	signal google_login_succeeded(user_id: String, email: String, access_token: String)
	signal google_login_failed(error: String)
	var ok := true
	var inits := 0
	var logins := 0
	var logouts := 0

	func init() -> void:
		inits += 1

	func google_login() -> void:
		logins += 1
		if ok:
			google_login_succeeded.emit("GGUSER", "a@b.c", "GGTOKEN")
		else:
			google_login_failed.emit("statusCode=12501")

	func google_logout() -> void:
		logouts += 1


func _http(url: String, callback: Callable) -> void:
	_urls.append(url)
	if url.contains("service_name=getSessionKey"):
		callback.call(true, {"error": 7} if _sessionKeyError else {"error": 0, "sessionKey": SK})
	elif url.contains("ids_for_business"):
		callback.call(true, {"data": [{"id": "X1", "app": {"id": "111"}}, {"id": "OLDFB", "app": {"id": LoginConstant.OLD_FACEBOOK_APP_ID}}]})
	else:
		callback.call(false, {"error": 1})


func _popups() -> Array:
	var out: Array = []
	for c in _scene.get_children():
		if c is PopupInformWithEmo and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _lastPopupText() -> String:
	var p := _popups()
	return (p.back() as PopupInformWithEmo).labelMessage.text if p.size() > 0 else ""


func _clearPopups() -> void:
	for p in _popups():
		p.free()


func run() -> int:
	# popups go to the current scene
	_scene = Control.new()
	get_tree().root.add_child.call_deferred(_scene)
	await get_tree().process_frame
	get_tree().current_scene = _scene
	var keys := [LoginConstant.CACHE["SESSION_KEY"], LoginConstant.CACHE["FACEBOOK_ID"], LoginConstant.CACHE["LOGIN_TYPE"]]
	var saved := keys.map(func(k): return UserData.getStringFromKey(k, ""))
	var savedServer := GC.SERVER_ID
	var savedMarket := GC.MARKET
	LoginPortal.httpGetHook = _http
	var lm := LoginManager.getInstance()
	lm.connectHook = func(): _connects += 1
	GC.SERVER_ID = GC.SERVER_SANDBOX
	GC.MARKET = LangsConfig.CONFIG[LangsConfig.VN]
	var fb := FakeFacebook.new()
	var fire := FakeFirebase.new()
	SocialLogin.getInstance().setPlugins(fb, fire)

	# ── Facebook success -> session key -> LOGIN packet
	LoginData.getInstance().clear()
	lm.loginFacebook()
	var data := LoginData.getInstance()
	_check("facebook: one SDK login (%d)" % fb.logins, fb.logins == 1)
	_check("facebook: session key url (%s)" % [_urls], _urls.size() >= 1 and _urls[0].contains("social=facebook")
		and _urls[0].contains("accessToken=FBTOKEN") and _urls[0].begins_with("https://login.zingplay.com/?service_name=getSessionKey&gameId=202"))
	_check("facebook (VN / sandbox): old facebook ids requested", _urls.size() == 2 and _urls[1].contains("ids_for_business/?access_token=FBTOKEN"))
	_check("facebook: old facebook id (%s)" % data.getFacebookID(), data.getFacebookID() == "OLDFB")
	_check("facebook: session key %s, type %s" % [data.getSessionKey(), data.getLoginType()],
		data.getSessionKey() == SK and data.getLoginType() == LoginPortal.LoginType.FACEBOOK)
	_check("facebook: connectAndLogin once (%d)" % _connects, _connects == 1)
	var req := LoginNetworkManager.getInstance().buildLoginRequest()
	req.putData()
	_check("LOGIN packet: sessionKey field", req.sessionKey == SK and not req.isGuest and req.userID == -1)
	_check("LOGIN packet: bytes carry the session key", _find(req.getData(), SK.to_utf8_buffer()) >= 0)
	_check("guild web view session key", LoginNetworkManager.getInstance().sessionKey == SK)
	_check("no popup on success (%d)" % _popups().size(), _popups().is_empty())

	# a second Facebook login while the SDK still has a session: logout first, login 100 ms later
	_urls.clear()
	fb.loggedIn = true
	var before := fb.logins
	lm.loginFacebook()
	_check("facebook relogin: SDK logout first", fb.logouts == 1 and fb.logins == before)
	await get_tree().create_timer(0.3).timeout
	_check("facebook relogin: then login (%d)" % fb.logins, fb.logins == before + 1 and _connects == 2)

	# ── Google success
	_urls.clear()
	lm.loginGoogle()
	_check("google: firebase init once + one login", fire.inits == 1 and fire.logins == 1)
	_check("google: session key url (%s)" % [_urls], _urls.size() == 1 and _urls[0].contains("social=google")
		and _urls[0].contains("accessToken=GGTOKEN"))
	_check("google: session key + type", data.getSessionKey() == SK and data.getLoginType() == LoginPortal.LoginType.GOOGLE)
	_check("google: connectAndLogin (%d)" % _connects, _connects == 3)
	lm.loginGoogle()
	_check("google: init not repeated", fire.inits == 1 and fire.logins == 2)

	# ── SDK failures -> retry popup
	_clearPopups()
	var c0 := _connects
	fb.mode = "cancel"
	fb.loggedIn = false  # no old SDK session: the login dialog right away
	lm.loginFacebook()
	_check("facebook cancel: retry popup (%s)" % _lastPopupText(), _popups().size() == 1 and _lastPopupText().contains("Login Facebook failed"))
	_check("facebook cancel: no connect", _connects == c0)
	before = fb.logins
	(_popups()[0] as PopupInformWithEmo).onBtnOkClicked()
	_check("facebook retry: a new SDK login", fb.logins == before + 1)
	_clearPopups()
	fb.mode = "error"
	lm.loginFacebook()
	_check("facebook error result: retry popup", _lastPopupText().contains("Login Facebook failed"))
	_clearPopups()
	fire.ok = false
	lm.loginGoogle()
	_check("google failure: retry popup (%s)" % _lastPopupText(), _lastPopupText().contains("Login Google failed") and _connects == c0)
	before = fire.logins
	(_popups()[0] as PopupInformWithEmo).onBtnOkClicked()
	_check("google retry: a new SDK login", fire.logins == before + 1)
	_clearPopups()
	fire.ok = true
	fb.mode = "ok"

	# ── session key failure -> retry popup
	_sessionKeyError = true
	lm.loginGoogle()
	_check("session key failure: retry popup (%s)" % _lastPopupText(), _lastPopupText().contains("Request session key failed") and _connects == c0)
	_sessionKeyError = false
	_clearPopups()

	# ── SDK that never answers: fails after the timeout (callback only once)
	fb.mode = "silent"
	var results: Array = []
	SocialLogin.getInstance().loginTimeoutSec = 0.05
	SocialLogin.getInstance().facebookLogin(func(ok, _d): results.append(ok))
	_check("silent SDK: no answer yet", results.is_empty())
	await get_tree().create_timer(0.2).timeout
	fb.login_cancelled.emit()  # a late SDK answer is ignored
	_check("silent SDK: one failure callback after the timeout (%s)" % [results], results == [false])
	SocialLogin.getInstance().loginTimeoutSec = SocialLogin.LOGIN_TIMEOUT_SEC
	fb.mode = "ok"

	# ── no plugin (desktop / editor): graceful
	SocialLogin.getInstance().setPlugins(null, null)
	c0 = _connects
	lm.loginFacebook()
	lm.loginGoogle()
	_check("no plugin: JS failure popups, no connect (%d)" % _popups().size(), _popups().size() == 2 and _connects == c0)
	_clearPopups()
	_check("no plugin: hasFacebook / hasGoogle false", not SocialLogin.getInstance().hasFacebook() and not SocialLogin.getInstance().hasGoogle())
	LoginData.getInstance().clear()
	LoginData.getInstance().cache()
	lm._didStart = false
	var scene := LoginScene.new()
	_scene.add_child(scene)
	await get_tree().process_frame
	_check("login screen: autoLogin without cache -> popup, no connect", scene._ccs.visible and _connects == c0 and lm.getLoginLayer() == scene)
	scene._onBtnFacebookClicked()
	scene._onBtnGoogleClicked()
	_check("login screen buttons without plugin: 'not available' (%s)" % _lastPopupText(),
		_popups().size() == 2 and _lastPopupText() == Localization.text("not_yet_available"))
	_clearPopups()
	scene.free()

	# ── cached login: the next app start logs in with the cached session key
	SocialLogin.getInstance().setPlugins(fb, fire)
	LoginData.getInstance().setSessionKey("SK_CACHED")
	LoginData.getInstance().setLoginType(LoginPortal.LoginType.GOOGLE)
	LoginData.getInstance().cache()
	LoginData.getInstance().clear()
	lm._didStart = false
	c0 = _connects
	_check("start(): auto login", lm.start() and _connects == c0 + 1)
	_check("... with the cached session key", LoginNetworkManager.getInstance().buildLoginRequest().sessionKey == "SK_CACHED"
		and LoginData.getInstance().getLoginType() == LoginPortal.LoginType.GOOGLE)
	_check("start() only once", not lm.start() and _connects == c0 + 1)

	# ── live session key URLs (Localizer.getSessionKeyRequestUrl)
	GC.SERVER_ID = GC.SERVER_LIVE
	var dev := "DEV1"
	var vn := LoginPortal.getSessionKeyRequestUrl("facebook", "T", dev, LoginPortal.SECRET_KEY)
	_check("live VN: login.zingplay.com gameId 202, no mac", vn == "https://login.zingplay.com/?service_name=getSessionKey&gameId=202&distribution=vng&clientInfo=ica&social=facebook&accessToken=T&deviceId=DEV1")
	GC.MARKET = LangsConfig.CONFIG[LangsConfig.BR]
	var mac := ("google" + "T" + "ica" + dev + "ica" + LoginPortal.SECRET_KEY).md5_text()
	_check("live BR: brazil-login gameId ica + mac", LoginPortal.getSessionKeyRequestUrl("google", "T", dev, LoginPortal.SECRET_KEY)
		== "https://brazil-login.zingplay.com/?service_name=getSessionKey&gameId=ica&distribution=vng&clientInfo=ica&social=google&accessToken=T&deviceId=DEV1&mac=" + mac)
	GC.MARKET = LangsConfig.CONFIG[LangsConfig.PT]
	_check("live PT: login-global", LoginPortal.getSessionKeyRequestUrl("google", "T", dev, LoginPortal.SECRET_KEY).begins_with("https://login-global.zingplay.com/?service_name=getSessionKey&gameId=ica"))
	GC.MARKET = LangsConfig.CONFIG[LangsConfig.TW]
	_check("TW: no auto login type", LoginConstant.getAutoLoginType() == LoginPortal.LoginType.UNKNOWN)
	GC.MARKET = LangsConfig.CONFIG[LangsConfig.VN]
	_check("VN: auto login type facebook", LoginConstant.getAutoLoginType() == LoginPortal.LoginType.FACEBOOK)
	GC.SERVER_ID = GC.SERVER_SANDBOX

	# ── logout: the cache cleared, the SDK sessions closed, the login popup without auto login
	var fbOut := fb.logouts
	var ggOut := fire.logouts
	c0 = _connects
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOGIN, func(): return LoginScene.new())  # main.gd does it in the game
	lm.logout()
	var shown: LoginScene = null
	for i in 300:
		await get_tree().process_frame
		shown = lm.getLoginLayer() as LoginScene
		if shown and shown.is_node_ready():
			break
	_check("logout: the login screen with the login popup", shown != null and shown._ccs.visible)
	_check("logout: SDK logouts", fb.logouts == fbOut + 1 and fire.logouts == ggOut + 1)
	_check("logout: cache cleared", UserData.getStringFromKey(LoginConstant.CACHE["SESSION_KEY"], "x") == ""
		and UserData.getStringFromKey(LoginConstant.CACHE["LOGIN_TYPE"], "") == LoginPortal.LoginType.UNKNOWN)
	_check("logout: no auto login (%d)" % _connects, _connects == c0)

	# restore
	for i in keys.size():
		UserData.setStringFromKey(keys[i], saved[i])
	GC.SERVER_ID = savedServer
	GC.MARKET = savedMarket
	LoginPortal.httpGetHook = Callable()
	lm.connectHook = Callable()
	SocialLogin.getInstance().setPlugins(null, null)
	SocialLogin.getInstance()._resolved = false
	LoginData.getInstance().clear()
	fb.free()
	fire.free()
	return _fail


func _find(hay: PackedByteArray, needle: PackedByteArray) -> int:
	for i in hay.size() - needle.size() + 1:
		if hay.slice(i, i + needle.size()) == needle:
			return i
	return -1
