## GuildRequestMessageOther — ported from src/game/guild/view/guild-message/GuildRequestMilestone.js
## (GuildRequestMessageOther) Another member's daily gift request: like mine plus the Help button (disabled once I
## helped), no time left.
class_name GuildRequestMessageOther
extends GuildRequestMessageMine


func _localize() -> void:
	super()
	_txtHelp.text = Localization.text("txt_help")


func _getCCSFile() -> String:
	return Ccs.GuildRequestMessage


func _initEvents() -> void:
	_btnHelp.pressed.connect(_onBtnHelpClicked)


func _onBtnHelpClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendHelpDailyGiftRequest(_info.getMessageID())
	_setBtnHelpEnabled(false)


func setInfo(info) -> void:
	super(info)
	if info == null:
		return
	_setBtnHelpEnabled(not info.hasMeInHelper())


func _setBtnHelpEnabled(enable: bool) -> void:
	if _btnHelp == null or _txtHelp == null:
		return
	_btnHelp.disabled = not enable
	LabelStyle.setTextColor(_txtHelp, Color("#32541F") if enable else Color("#474747"))
	LabelStyle.enableShadow(_txtHelp, Color("#A1D45E") if enable else Color("#FFFFFF"), Vector2(1, -1))


func setEnableBtnHelp(enable: bool) -> void:
	_setBtnHelpEnabled(enable)


func _setExpiredTime(time: float) -> void:
	if time <= 0:
		return
	_txtRemainTime.visible = false
