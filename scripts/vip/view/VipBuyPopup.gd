## VipBuyPopup — ported from src/game/vip/view/VipBuyPopup.js (layout Ccs.VipBuyPopup)
## "Buy VIP" suggestion (VIP room without VIP): quick buy opens the VIP popup on the room's pack. In a VIP room whose
## VIP ran out (INGAME_KICK_ROOM_VIP): setExpireState(kickTime) greys the icons and counts down to the kick, or (time
## passed) asks to extend and OK leaves the room. VipBuyPopup.showPopup() / setRoomType(RoomConstants.ROOM_TYPE.*).
class_name VipBuyPopup
extends PopupBehavior

const POPUP_NAME := "VipBuyPopup"

var _hideTime := 0.0
var _roomType := 0
var _leaveOnOK := false


static func create() -> VipBuyPopup:
	return VipBuyPopup.new()


## the popup on the current screen (one at a time), or null without VIP data
static func showPopup() -> VipBuyPopup:
	if not VipData.getInstance().isAvailable():
		PopupManager.inform(Localization.text("coming_soon_text"), "emo_7.png")  # showPopupFeatureComingSoon
		return null
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := parent.get_node_or_null(POPUP_NAME) as VipBuyPopup
	if popup == null:
		popup = VipBuyPopup.create()
		PopupManager.showLayer(popup, POPUP_NAME, parent)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.VipBuyPopup)
	_initPopup(180)
	set_process(false)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnOK") as BaseButton).pressed.connect(_onBtnOKClicked)
	(ui("_txtOK") as Label).text = Localization.text("txt_quick_buy")
	_setMessage(Localization.text("txt_buy_vip_suggest"))


func _setMessage(s: String) -> void:
	var t = ui("_txtMessage")
	if t is Label:
		t.text = s
	elif t != null and t.has_method(&"setString"):
		t.setString(s)


func _onBtnOKClicked() -> void:
	if _leaveOnOK:
		_leaveRoom()
		return
	hide_popup()
	var vipType := VipConstants.TYPE_PLATINUM if _roomType == RoomConstants.ROOM_TYPE["VIP_PLATINUM"] else VipConstants.TYPE_GOLD
	VipManager.getInstance().showPopup(vipType)


func _leaveRoom() -> void:
	hide_popup()
	if not ScreenMgr.isInFreemodeScreen() or RoomScene.instance == null:
		return
	RoomScene.instance.onBtnQuitClicked()


## the VIP ran out in a VIP room: kicked at `seconds` (count down), or already (extend / leave)
func setExpireState(seconds: float) -> void:
	for n in ["_imgVip_1", "_imgVip_2", "_imgVip_3", "_imgGlowVip_1", "_imgGlowVip_2", "_imgGlowVip_3"]:
		GameUtils.setGrayScaleEnabled(ui(n), true)
	if seconds - TimeUtil.now() > 0:
		_hideTime = seconds
		set_process(true)
		_process(0)
	else:
		ui("_btnClose").visible = false
		_setMessage(Localization.text("txt_extend_vip"))
		_leaveOnOK = true
	(ui("_txtOK") as Label).text = Localization.text("txt_ok")


func setRoomType(roomType: int) -> void:
	_roomType = roomType
	if roomType == RoomConstants.ROOM_TYPE["VIP_PLATINUM"]:
		ui("_imgVip_1").visible = false
		_place(ui("_imgVip_2"), 0.325, 0.68, -12)
		_place(ui("_imgVip_3"), 0.7, 0.68, 13)
		_setMessage(Localization.text("txt_buy_vip_suggest_2"))


## setScale(1) + setPosition(popup x %, y % Cocos) + setRotation
static func _place(img: Control, px: float, py: float, deg: float) -> void:
	img.scale = Vector2.ONE
	img.anchor_left = px
	img.anchor_right = px
	img.anchor_top = 1.0 - py
	img.anchor_bottom = 1.0 - py
	img.rotation_degrees = deg


func _process(_dt: float) -> void:
	var remain := ceili(_hideTime - TimeUtil.now())
	if remain > 0:
		_setMessage(Localization.text("txt_expire_vip").replace("@time@", getTimeLeftString(remain)))
	else:
		set_process(false)
		hide_popup()


## TimeUtil.getTimeLeftString: hours, else minutes, else seconds
static func getTimeLeftString(seconds: int) -> String:
	var hours := seconds / 3600
	var minutes := (seconds - hours * 3600) / 60
	if hours <= 0 and minutes <= 0:
		return "%d %s" % [seconds, Localization.text("second_text")]
	if hours > 0:
		return "%d %s" % [hours, Localization.text("hour_text")]
	return "%d %s" % [minutes, Localization.text("minute_text")]
