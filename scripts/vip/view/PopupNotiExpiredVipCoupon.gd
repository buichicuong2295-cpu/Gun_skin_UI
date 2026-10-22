## PopupNotiExpiredVipCoupon — ported from src/game/lobby/ui/PopupNotiExpiredVipCoupon.js (layout Ccs.PopupNotiExpireVipCoupon)
## "Your VIP coupon expires in <hh h mm m>": use now = the VIP popup. On lobby enter when a coupon ends within 4 h,
## once per user (VipManager.canShowNotiExpiredCouponPopup in JS: here canShow()).
class_name PopupNotiExpiredVipCoupon
extends PopupBehavior

const POPUP_NAME := "PopupNotiExpiredVipCoupon"
const SHOW_TIME_CACHE_KEY := "PopupNotiExpiredVipCoupon_"
const MAX_SHOW_TIME := 1
const MAX_REMAIN_HOUR := 4


static func showPopup(callback := Callable()) -> PopupNotiExpiredVipCoupon:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := PopupNotiExpiredVipCoupon.new()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.show_popup()
	popup.setHideCallback(callback)
	return popup


## VipManager.canShowNotiExpiredCouponPopup: a coupon ends within MAX_REMAIN_HOUR, shown less than MAX_SHOW_TIME times
static func canShow() -> bool:
	var near := ItemVipCoupon.getInstance().getNearestExpireCoupon(VipConstants.TYPE_NONE) - TimeUtil.now()
	if near > MAX_REMAIN_HOUR * 3600 or near <= 0:
		return false
	var key := SHOW_TIME_CACHE_KEY + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	var count := int(UserData.getNumberFromKey(key, 0))
	if count < MAX_SHOW_TIME:
		UserData.setNumberFromKey(key, count + 1)
		return true
	return false


func _init() -> void:
	super()
	syncAllChild(Ccs.PopupNotiExpireVipCoupon)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnOK") as BaseButton).pressed.connect(_onBtnPayClicked)
	var ok := ui("_txtOK") as Label
	ok.text = Localization.text(ok.text)


func _onBtnPayClicked() -> void:
	VipManager.getInstance().showPopup()


## TimeUtil.toHHMM: "hh<hour_text> mm<minute_text>"
static func toHHMM(seconds: float) -> String:
	if seconds <= 0:
		return "00:00:00"
	var minute := int(seconds / 60) % 60
	var hour := int(seconds / 3600)
	return "%02d%s %02d%s" % [hour, Localization.text("hour_text"), minute, Localization.text("minute_text")]


func setTime(remainTime: float) -> void:
	var s := "<font size=30 outline=#562F1F,2 color=#FFFFFF>" + Localization.text("txt_noti_expire_coupon") + "</font>"
	s = s.replace("{1}", "<font outline=#562F1F,2 size=32 color=#FCCE00 > {1} </font>") \
		.replace("{1}", Localization.text("txt_item_vip_coupon")) \
		.replace("{2}", "<font outline=#562F1F,2 size=32 color=#FCCE00 > {2} </font>") \
		.replace("{2}", toHHMM(remainTime))
	var t = ui("_txtMessage")
	if t is Label:
		t = HtmlText.createFromText(t, true)
	if t and t.has_method(&"setString"):
		t.setString(s)
