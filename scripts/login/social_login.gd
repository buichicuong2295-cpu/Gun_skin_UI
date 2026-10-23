## SocialLogin — the native SDKs behind fr.facebook / fr.google (src/wrapper/Facebook.js, Google.js), over the plugin
## singletons of addons/GodotFacebook ("GodotFacebook") and addons/zps_firebase ("zps_firebase", Google Sign-In), the
## same plugins as the m3 Godot client (src/autoload/social_login_service.gd there).
## - facebookLogin(callback(isSuccess: bool, data: {"accessToken", "userID"}))   (fr.facebook.login)
## - googleLogin(callback(isSuccess: bool, token: String, id: String))          (fr.google.login)
## No singleton (desktop / editor / tests): the callback fails right away, nothing else happens.
## A native SDK that never answers (dialog dismissed by the OS) fails after LOGIN_TIMEOUT_SEC.
## Tests inject fakes with setPlugins(facebook, firebase) (null = no plugin).
class_name SocialLogin
extends RefCounted

const FACEBOOK_SINGLETON := "GodotFacebook"
const FIREBASE_SINGLETON := "zps_firebase"
const FACEBOOK_PERMISSIONS := ["public_profile"]
const LOGIN_TIMEOUT_SEC := 90.0
const RELOGIN_DELAY_SEC := 0.1  # fr.facebook.login: logout, then login 100 ms later

static var _inst: SocialLogin = null

## seconds before a login the SDK never answered fails (tests shorten it)
var loginTimeoutSec := LOGIN_TIMEOUT_SEC
var _resolved := false
var _facebook: Object = null
var _firebase: Object = null
var _firebaseInited := false
var _fbCallback: Callable = Callable()
var _ggCallback: Callable = Callable()
var _fbAttempt := 0
var _ggAttempt := 0


static func getInstance() -> SocialLogin:
	if _inst == null:
		_inst = SocialLogin.new()
	return _inst


## tests: fake plugin objects (null = no plugin); the singletons are not looked up any more
func setPlugins(facebook: Object, firebase: Object) -> void:
	_disconnectPlugins()
	_facebook = facebook
	_firebase = firebase
	_firebaseInited = false
	_fbCallback = Callable()
	_ggCallback = Callable()
	_resolved = true
	_connectPlugins()


func _resolvePlugins() -> void:
	if _resolved:
		return
	_resolved = true
	if Engine.has_singleton(FACEBOOK_SINGLETON):
		_facebook = Engine.get_singleton(FACEBOOK_SINGLETON)
	if Engine.has_singleton(FIREBASE_SINGLETON):
		_firebase = Engine.get_singleton(FIREBASE_SINGLETON)
	_connectPlugins()
	print("[SocialLogin] plugins facebook=%s google=%s" % [_facebook != null, _firebase != null])


func _connectPlugins() -> void:
	if _facebook != null:
		_facebook.connect("login_completed", _onFacebookCompleted)
		_facebook.connect("login_cancelled", _onFacebookCancelled)
	if _firebase != null:
		_firebase.connect("google_login_succeeded", _onGoogleSucceeded)
		_firebase.connect("google_login_failed", _onGoogleFailed)


func _disconnectPlugins() -> void:
	if is_instance_valid(_facebook):
		if _facebook.is_connected("login_completed", _onFacebookCompleted):
			_facebook.disconnect("login_completed", _onFacebookCompleted)
		if _facebook.is_connected("login_cancelled", _onFacebookCancelled):
			_facebook.disconnect("login_cancelled", _onFacebookCancelled)
	if is_instance_valid(_firebase):
		if _firebase.is_connected("google_login_succeeded", _onGoogleSucceeded):
			_firebase.disconnect("google_login_succeeded", _onGoogleSucceeded)
		if _firebase.is_connected("google_login_failed", _onGoogleFailed):
			_firebase.disconnect("google_login_failed", _onGoogleFailed)


func hasFacebook() -> bool:
	_resolvePlugins()
	return _facebook != null


func hasGoogle() -> bool:
	_resolvePlugins()
	return _firebase != null


# ──────────────────────── Facebook (fr.facebook) ────────────────────────

## fr.facebook.login: an old native session is logged out first, then the login dialog (a fresh token every time)
func facebookLogin(callback: Callable) -> void:
	_resolvePlugins()
	if _facebook == null:
		callback.call(false, {})
		return
	_fbCallback = callback
	_fbAttempt += 1
	_startTimeout(true, _fbAttempt)
	if _facebook.is_logged_in():
		_facebook.logout()
		var attempt := _fbAttempt
		_after(RELOGIN_DELAY_SEC, func():
			if attempt == _fbAttempt and _fbCallback.is_valid():
				_facebook.login(FACEBOOK_PERMISSIONS))
	else:
		_facebook.login(FACEBOOK_PERMISSIONS)


func facebookLogout() -> void:
	_resolvePlugins()
	if _facebook != null:
		_facebook.logout()


## login_completed({"token", "user_id", ...}); an error result has no token
func _onFacebookCompleted(result: Dictionary) -> void:
	var token := str(result.get("token", ""))
	if token.is_empty():
		_finishFacebook(false, {})
	else:
		_finishFacebook(true, {"accessToken": token, "userID": str(result.get("user_id", ""))})


func _onFacebookCancelled() -> void:
	_finishFacebook(false, {})


func _finishFacebook(isSuccess: bool, data: Dictionary) -> void:
	var cb := _fbCallback
	_fbCallback = Callable()
	_fbAttempt += 1
	if cb.is_valid():
		cb.call(isSuccess, data)


# ──────────────────────── Google (fr.google, zps_firebase) ────────────────────────

## fr.google.login: Google Sign-In of zps_firebase (an OAuth access token, as the Cocos UserGoogle plugin)
func googleLogin(callback: Callable) -> void:
	_resolvePlugins()
	if _firebase == null:
		callback.call(false, "", "")
		return
	if not _firebaseInited:
		_firebaseInited = true
		_firebase.init()  # google_login() never calls back before the SDK is configured
	_ggCallback = callback
	_ggAttempt += 1
	_startTimeout(false, _ggAttempt)
	_firebase.google_login()


func googleLogout() -> void:
	_resolvePlugins()
	if _firebase != null:
		_firebase.google_logout()


func _onGoogleSucceeded(userId: String, _email: String, accessToken: String) -> void:
	if accessToken.is_empty():
		_finishGoogle(false, "", userId)
	else:
		_finishGoogle(true, accessToken, userId)


func _onGoogleFailed(error: String) -> void:
	print("[SocialLogin] google login failed: ", error)
	_finishGoogle(false, "", "")


func _finishGoogle(isSuccess: bool, token: String, id: String) -> void:
	var cb := _ggCallback
	_ggCallback = Callable()
	_ggAttempt += 1
	if cb.is_valid():
		cb.call(isSuccess, token, id)


# ──────────────────────── timeout ────────────────────────

func _startTimeout(isFacebook: bool, attempt: int) -> void:
	_after(loginTimeoutSec, func():
		if isFacebook and attempt == _fbAttempt:
			_finishFacebook(false, {})
		elif not isFacebook and attempt == _ggAttempt:
			_finishGoogle(false, "", ""))


func _after(sec: float, f: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.create_timer(sec).timeout.connect(f)
