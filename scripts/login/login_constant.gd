## LoginConstant — ported from src/login/data/LoginConstant.js (LOGIN_CONSTANT) + LoginConfig.js (LOGIN_CONFIG)
class_name LoginConstant
extends RefCounted

const CACHE := {
	"SESSION_KEY": "SESSION_KEY",
	"FACEBOOK_ID": "KEY_SOCIAL_ID",
	"DEVICE_ID": "DEVICE_ID_KEY",
	"LOGIN_TYPE": "LOGIN_TYPE",
}

const SOCIAL_NAME := {
	"NONE": "none",
	"FACEBOOK": "facebook",
	"GOOGLE": "google",
	"APPLE": "apple",
	"VK": "vk",
	"OKRU": "okru",
	"Z_ACC": "zacc",
}

# ──────────────────────── LOGIN_CONFIG ────────────────────────

const AUTO_LOGIN_TYPE := "facebook"  # fr.portal.LoginType.FACEBOOK
const OLD_FACEBOOK_APP_ID := "795125473856445"
const FACEBOOK_IDS_URL_FORMAT := "https://graph.facebook.com/v3.2/me/ids_for_business/?access_token="


## LOGIN_CONFIG.getFacebookIDsURL
static func getFacebookIDsURL(accessToken: String) -> String:
	return FACEBOOK_IDS_URL_FORMAT + accessToken


## LOGIN_CONFIG.getAutoLoginType: no auto login on TW
static func getAutoLoginType() -> String:
	if GC.MARKET.get("countryCode", "") == "tw":
		return LoginPortal.LoginType.UNKNOWN
	return AUTO_LOGIN_TYPE
