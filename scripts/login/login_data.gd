## LoginData — ported from src/login/data/LoginData.js
## The session key from the portal (or the cache), the login type (fr.portal.LoginType string), the social tokens used to
## request the session key, the user id of the test (ID) login. cache() / loadCache() keep the last login in UserData.
class_name LoginData
extends RefCounted

static var _instance: LoginData = null

var _sessionKey := ""  # session key from the portal (1 FB -> 1 user id across the apps)
var _facebookID := ""  # users of the old Facebook app (KEY_SOCIAL_ID)
var _loginType: String = LoginPortal.LoginType.UNKNOWN
var _userID := -1  # test login only (not live)
var _facebookToken := ""
var _googleToken := ""


static func getInstance() -> LoginData:
	if _instance == null:
		_instance = LoginData.new()
	return _instance


func setSessionKey(sessionKey: String) -> void:
	_sessionKey = sessionKey


func getSessionKey() -> String:
	return _sessionKey


func setFacebookID(facebookID: String) -> void:
	_facebookID = facebookID


func getFacebookID() -> String:
	return _facebookID


func setLoginType(loginType: String) -> void:
	_loginType = loginType


func getLoginType() -> String:
	return _loginType


func isFacebook() -> bool:
	return _loginType == LoginPortal.LoginType.FACEBOOK


func isGuest() -> bool:
	return _loginType == LoginPortal.LoginType.GUEST


func setUserID(id: int) -> void:
	_userID = id


func getUserID() -> int:
	return _userID


func setFacebookToken(facebookToken: String) -> void:
	_facebookToken = facebookToken


func getFacebookToken() -> String:
	return _facebookToken


func setGoogleToken(token: String) -> void:
	_googleToken = token


func getGoogleToken() -> String:
	return _googleToken


## the "social" param of the portal session key request (VK / OK.RU are not ported)
func getSocialName() -> String:
	match _loginType:
		LoginPortal.LoginType.FACEBOOK:
			return LoginConstant.SOCIAL_NAME["FACEBOOK"]
		LoginPortal.LoginType.GOOGLE:
			return LoginConstant.SOCIAL_NAME["GOOGLE"]
	return LoginConstant.SOCIAL_NAME["NONE"]


func getAccessToken() -> String:
	match _loginType:
		LoginPortal.LoginType.FACEBOOK:
			return _facebookToken
		LoginPortal.LoginType.GOOGLE:
			return _googleToken
	return ""


func clear() -> void:
	_sessionKey = ""
	_facebookID = ""
	_loginType = LoginPortal.LoginType.UNKNOWN
	_userID = -1


func loadCache() -> void:
	_sessionKey = UserData.getStringFromKey(LoginConstant.CACHE["SESSION_KEY"], "")
	_facebookID = UserData.getStringFromKey(LoginConstant.CACHE["FACEBOOK_ID"], "")
	_loginType = UserData.getStringFromKey(LoginConstant.CACHE["LOGIN_TYPE"], LoginPortal.LoginType.UNKNOWN)


func cache() -> void:
	UserData.setStringFromKey(LoginConstant.CACHE["SESSION_KEY"], _sessionKey)
	UserData.setStringFromKey(LoginConstant.CACHE["FACEBOOK_ID"], _facebookID)
	UserData.setStringFromKey(LoginConstant.CACHE["LOGIN_TYPE"], _loginType)
