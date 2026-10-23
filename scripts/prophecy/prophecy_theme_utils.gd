## ProphecyThemeUtils — ported from src/game/prophecy/ProphecyThemeUtils.js. The server picks the theme (Basic /
## FortuneCookies / Aladdin): the layouts of the theme (_ccs.prophecyBasic / prophecyFortuneCookies / prophecyAladdin),
## the token, point name, poem, icon and event name. The JS theme behaviours (registerThemeBehavior) are the
## `match ProphecyThemeUtils.getTheme()` branches of the views. The sprite sheets ship with the build.
class_name ProphecyThemeUtils
extends RefCounted

const THEME := ProtoEnum.prophecy.Theme_
const CCS_DIR := "res://scenes/ccs/game/prophecy/"


static func getTheme() -> int:
	return ProphecyManager.getInstance().getData().getTheme()


static func isBasic() -> bool:
	return getTheme() != THEME.FortuneCookies and getTheme() != THEME.Aladdin


## getCCSClass(className): the layout of the current theme (basic when the theme has none)
static func getCCSFile(className: String) -> String:
	var folder := "basic"
	match getTheme():
		THEME.FortuneCookies:
			folder = "fortune-cookies"
		THEME.Aladdin:
			folder = "aladdin"
	var path := CCS_DIR + folder + "/" + className + ".tscn"
	if not ResourceLoader.exists(path):
		path = CCS_DIR + "basic/" + className + ".tscn"
	return path


static func getToken() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return "FortuneCookie_Icon.png"
		THEME.Aladdin:
			return "aladdin_icon_1.png"
	return "prophecy_icon.png"


static func getPointName() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return Localization.text("txt_fortune_cookies_point")
		THEME.Aladdin:
			return Localization.text("txt_aladdin_point")
	return Localization.text("txt_prophecy_point")


static func getBanner() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return Res.prophecy_1_banner
		THEME.Aladdin:
			return Res.prophecy_2_banner
	return Res.prophecy_0_banner


static func getImages() -> Array:
	match getTheme():
		THEME.FortuneCookies:
			return [Res.background_prophecy_fortune_cookies]
		THEME.Aladdin:
			return [Res.background_prophecy_aladdin]
	return []


static func getPoem() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return Localization.text("txt_fortune_cookies_saying_" + str(randi_range(1, 80)))
		THEME.Aladdin:
			var poem := Localization.text("txt_aladdin_saying_" + str(randi_range(1, 100)))
			return poem.replace("”", "").replace("“", "").replace("\"", "")
	return Localization.text("txt_prophecy_poem_" + str(randi_range(1, 111)))


static func getIcon() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return "FortuneCookie_Icon_1.png"
		THEME.Aladdin:
			return "aladdin_icon.png"
	return "prophecy_icon.png"


static func getEventName() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return Localization.text("txt_fortune_cookies")
		THEME.Aladdin:
			return Localization.text("txt_aladdin")
	return Localization.text("txt_prophecy")


static func getBgmFile() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return SoundEffects.soundMusic_bgm_fortune_cookie
		THEME.Aladdin:
			return SoundEffects.soundMusic_aladdin_bgm
	return SoundEffects.soundMusic_prophecy_bgm


## the Xin Xam offer icon of the layer, by theme (sheet_offer_xin_xam: event/prophecy/offer.plist)
static func getOfferIcon() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return "event/prophecy/offer/icon_bebanh.png"
		THEME.Aladdin:
			return "event/prophecy/offer/icon_chaden.png"
	return "event/prophecy/offer/icon_xinxam.png"


## the theme icon's position in the offer icon (percent of its _root)
static func getOfferIconPositionPercent() -> Vector2:
	match getTheme():
		THEME.FortuneCookies:
			return Vector2(0.48, 0.65)
		THEME.Aladdin:
			return Vector2(0.45, 0.65)
	return Vector2(0.5, 0.65)


## the offer popup's title text image, by theme
static func getOfferTitleText() -> String:
	match getTheme():
		THEME.FortuneCookies:
			return "event/prophecy/offer/txt_bebanh.png"
		THEME.Aladdin:
			return "event/prophecy/offer/txt_chaden.png"
	return "event/prophecy/offer/txt_xinxam.png"
