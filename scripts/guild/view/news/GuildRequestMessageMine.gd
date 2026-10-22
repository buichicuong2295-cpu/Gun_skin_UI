## GuildRequestMessageMine — ported from src/game/guild/view/guild-message/GuildRequestMilestone.js
## (GuildRequestMessageMine; GuildRequestMessageOther is GuildRequestMessageOther.gd)
## My daily gift request: sender, time, helpers' avatars, progress helpers / slots, the time left until it expires
## (end of the day), expired stamp.
class_name GuildRequestMessageMine
extends GuildMessageMilestone

var _pnl: Control = null
var _nodeHelper: Control = null
var _txtUserName: Label = null
var _txtRequestGift: Label = null
var _imgProgressBar: Control = null
var _progressBar: Range = null
var _txtProgress: Label = null
var _btnHelp: BaseButton = null
var _txtHelp: Label = null
var _pnlExpired: Control = null
var _imgExpired: Control = null
var _txtExpired: Label = null
var _txtRemainTime: Label = null
var _expiredTime := 0.0
var _helperAvatars: Array = []


func _getCCSFile() -> String:
	return Ccs.GuildRequestMessageMine


func _localize() -> void:
	_txtExpired.text = Localization.text("txt_expired")
	_txtRequestGift.text = Localization.text("txt_member_request_gift")
	TextUtils.fitTextWidth(_txtExpired, _imgExpired.size.x)


func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_pnl = ui("_pnl")
	_nodeHelper = ui("_nodeHelper")
	_txtUserName = ui("_txtUserName")
	_txtRequestGift = ui("_txtRequestGift")
	_imgProgressBar = ui("_imgProgressBar")
	_progressBar = ui("_progressBar") as Range
	_txtProgress = ui("_txtProgress")
	_btnHelp = _nodes.get("_btnHelp") as BaseButton
	_txtHelp = _nodes.get("_txtHelp") as Label
	_pnlExpired = _nodes.get("_pnlExpired")
	_imgExpired = _nodes.get("_imgExpired")
	_txtExpired = _nodes.get("_txtExpired")
	_txtRemainTime = _nodes.get("_txtRemainTime")
	_bindCommon()
	_initAvatar()


func _initData() -> void:
	super()
	_expiredTime = 0.0
	_helperAvatars = []


func setInfo(info) -> void:
	if info == null:
		return
	_info = info
	var userId: int = info.getUserID()
	_txtTime.text = info.getTimeMessageString()
	_txtUserName.text = Localization.text("txt_you") if GuildUtils.isMe(userId) else info.getUserName()
	_updateProgress()
	_setUserInfo(userId)
	_setHelpers(info.getHelpers())
	_setExpired(info.getTime(), info.isExpire())


## helpers: {userId, userName}
func _setHelpers(helpers: Array) -> void:
	_helperAvatars = []
	for c in _nodeHelper.get_children():
		c.queue_free()
	for h in helpers:
		_createHelper(int(h.get("userId", 0)))
	_layoutHelpers()


func _createHelper(userId: int) -> void:
	var avatar := Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	avatar.setUserID(userId)
	avatar.adaptWithSize(40, 40)
	_nodeHelper.add_child(avatar)
	_helperAvatars.append(avatar)
	var avatarUrl := AvatarModule.getInstance().checkAndSendAvatarReq(userId)
	if avatarUrl != "":
		avatar.updateAvatar(avatarUrl)


## right to left from _nodeHelper, 45 px apart
func _layoutHelpers() -> void:
	var dx := 45.0
	for i in _helperAvatars.size():
		(_helperAvatars[i] as Control).position = Vector2(-dx * i, 0)


func getMilestoneSize() -> Vector2:
	return _pnl.size


func addHelper(userId: int) -> void:
	_createHelper(userId)
	_layoutHelpers()
	_updateProgress()
	_setBtnHelpEnabled(_info != null and not _info.hasMeInHelper())


func _updateProgress() -> void:
	if _info == null:
		return
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	var nHelper: int = _info.getHelpers().size()
	var nSlot: int = commonInfo.getNumberEachRequestGift() if commonInfo else 1
	nSlot = maxi(nSlot, 1)
	if _progressBar:
		_progressBar.value = clampf(nHelper * 100.0 / nSlot, 0, 100) * _progressBar.max_value / 100.0
	_txtProgress.text = "%d/%d" % [nHelper, nSlot]


## time (seconds): the request expires at the end of its (local) day
func _setExpired(time: float, isExpired: bool) -> void:
	var timeZoneOffset := -float(Time.get_time_zone_from_system()["bias"]) * 60  # JS getTimezoneOffset() * 60
	var expiredTime := time - fmod(time, 86400.0) + 86400 + timeZoneOffset
	_setExpiredState(isExpired)
	if not isExpired:
		_setExpiredTime(expiredTime)


func _setExpiredState(isExpired: bool) -> void:
	if _btnHelp:
		_btnHelp.visible = not isExpired
	if _pnlExpired:
		_pnlExpired.visible = isExpired
	if _imgExpired:
		_imgExpired.visible = isExpired
	if _txtRemainTime and isExpired:
		_txtRemainTime.visible = false


func _setExpiredTime(time: float) -> void:
	if time <= 0:
		return
	var timeLeft := time - TimeUtil.now()
	if timeLeft > 0:
		_expiredTime = time
		_updateTimeLeft()
		GuildMessageMilestone.scheduleOn(self, "timeLeft", _updateTimeLeft, 0.5)
	else:
		_txtRemainTime.visible = false


func _updateTimeLeft() -> void:
	var remainTime := _expiredTime - TimeUtil.now()
	if remainTime <= 0:
		_txtRemainTime.visible = false
		GuildMessageMilestone.unscheduleOn(self, "timeLeft")
		_setExpiredState(true)
		return
	_txtRemainTime.visible = true
	_txtRemainTime.text = Localization.text("TXT_TIME_LEFT") + "\n" + TimeUtil.formatCountdownTime(remainTime)
