## GuildEditPopup — ported from src/game/guild/view/guild-info/GuildEditPopup.js (layout Ccs.GuildEditPopup):
## GuildInfoPopup filled with my guild; the name is locked (grey box + "remaining time" countdown) until the next
## edit time; the edit button shows the edition fee; nothing changed = close, else GUILD_EDIT.
class_name GuildEditPopup
extends GuildInfoPopup

var _txtEditionFee: TextWithIcon = null
var _btnEdit: BaseButton
var _imgInputGuildNameDisable: Control
var _txtGuildNameEditCooldown: Label
var _endTime := 0.0
var _timer: Timer = null


func _getCCSFile() -> String:
	return Ccs.GuildEditPopup


func _localize() -> void:
	super()
	var txtEdit: Label = ui("_txtEdit")
	txtEdit.text = Localization.text("txt_edit")
	_txtTitle.text = Localization.text("txt_edit")
	TextUtils.fitTextWidth(_txtTitle, _imgPopup.size.x * 0.9)
	TextUtils.fitTextWidth(txtEdit, _btnEdit.size.x * 0.9)


func _initCCS() -> void:
	super()
	_btnEdit = ui("_btnEdit")
	_imgInputGuildNameDisable = ui("_imgInputGuildNameDisable")
	_txtGuildNameEditCooldown = ui("_txtGuildNameEditCooldown")


func _initEvents() -> void:
	super()
	_btnEdit.pressed.connect(_onBtnEditClicked)


func _initStates() -> void:
	super()
	_imgInputGuildNameDisable.mouse_filter = Control.MOUSE_FILTER_STOP


func _initComponents() -> void:
	super()
	# setLocalZOrder(1): the grey lock covers the name's edit box
	_imgInputGuildNameDisable.get_parent().move_child(_imgInputGuildNameDisable, -1)
	_initTxtCreationFee()


## the edition fee with its unit icon (28, outline #8C1C19) at (55 %, 45 %) of the button
func _initTxtCreationFee() -> void:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	var editionFee := commonInfo.getEditionFee() if commonInfo else 0.0
	var editionUnit: int = commonInfo.getCreationUnit() if commonInfo else ItemConstants.ITEM_ID.GEM
	var feeStr := MeowUtils.formatNumber(editionFee, 6, true)
	_txtEditionFee = TextWithIcon.create(feeStr, Utility.getDefaultFont(), 28, ItemUtils.getItemImageSmall(editionUnit))
	_txtEditionFee.name = "_txtEditionFee"
	_txtEditionFee.setIconScale(0.75)
	_txtEditionFee.enableOutline(Color("#8C1C19"), 2)
	_btnEdit.add_child(_txtEditionFee)
	_txtEditionFee.position = Vector2(_btnEdit.size.x * 0.55, _btnEdit.size.y * 0.55)


func _onBtnEditClicked() -> void:
	var info := getCreationInfo()
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	if not _checkResourceForProcessing(commonInfo.getEditionFee() if commonInfo else 0.0):
		return
	if not _checkEditionInfo():
		hide_popup()
		return
	GuildNetworkHandler.getInstance().sendGuildEditInfoRequest(info)


## something differs from my guild
func _checkEditionInfo() -> bool:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return false
	var check1 := _guildNameEditBox.getString() == myGuild.getGuildName()
	var check3 := _guildDescriptionEditBox.getString() == myGuild.getGuildDescription()
	var check4 := _badge == myGuild.getGuildAvatar()
	var check5 := int(_requireLevels[_indexRequireLevel]) == myGuild.getRequireLevel()
	var check6 := _locationSelectWidget.getSelectedId() == myGuild.getLocationCode()
	return not check1 or not check3 or not check4 or not check5 or not check6


func _syncMyGuildInfo() -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild:
		setGuildName(myGuild.getGuildName())
		setGuildBadge(myGuild.getGuildAvatar())
		setGuildRequireLevel(myGuild.getRequireLevel())
		setGuildDescription(myGuild.getGuildDescription())
		setLocationCode(myGuild.getLocationCode())
		syncUpdateTimeEdit(myGuild.getNextTimeToEditInfo())


func setGuildName(s: String) -> void:
	_txtGuildName.text = s
	_guildNameEditBox.setString(s)


func setGuildBadge(badge: int) -> void:
	_badge = badge
	setGuildBadgeIcon(badge)


func setGuildDescription(description: String) -> void:
	_txtGuildDescription.text = description
	_guildDescriptionEditBox.setString(description)


func setLocationCode(locationCode: String) -> void:
	_locationSelectWidget.selectOptionId(locationCode)


func setGuildRequireLevel(level: int) -> void:
	for i in _requireLevels.size():
		if int(_requireLevels[i]) == level:
			_indexRequireLevel = i
			updateLayoutRequireLevel()
			break


func _setLockEditName(isLock: bool) -> void:
	_imgInputGuildNameDisable.visible = isLock
	_txtGuildNameEditCooldown.visible = isLock
	_guildNameEditBox.setTouchEnabled(not isLock)


## time: the next edit time (s); within a day the countdown runs
func syncUpdateTimeEdit(time: float) -> void:
	var now := TimeUtil.now()
	if now > time:
		_setLockEditName(false)
		return
	_endTime = time
	var remainTime := _endTime - now
	if remainTime <= 86400:
		_timer = Timer.new()
		_timer.wait_time = 0.5
		_timer.timeout.connect(updateRemainTimeEdit)
		add_child(_timer)
		_timer.start()
	_setTextTimeEdit(remainTime)
	_setLockEditName(true)


func _setTextTimeEdit(remainTime: float) -> void:
	var s := Localization.text("offer_title_remain_time") + " " + TimeUtil.formatCountdownTime(remainTime)
	_txtGuildNameEditCooldown.text = s
	TextUtils.fitTextWidth(_txtGuildNameEditCooldown, 280)


func updateRemainTimeEdit() -> void:
	var remainTime := _endTime - TimeUtil.now()
	if remainTime > 0:
		_setTextTimeEdit(remainTime)
	else:
		if _timer:
			_timer.stop()
		_setLockEditName(false)


## onEnter
func _ready() -> void:
	super()
	_syncMyGuildInfo()
