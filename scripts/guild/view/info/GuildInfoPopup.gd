## GuildInfoPopup — ported from src/game/guild/view/guild-info/GuildInfoPopup.js (+ GuildNameCreationEditBoxDelegate /
## GuildDescriptionCreationEditBoxDelegate as inner classes): the base of the create / edit popups: name (edit box,
## bad words filtered, "* error" under it), badge (GuildChooseBadgePopup), description, required level (< / > over
## the common info's levels), province (GuildLocationSelectWidget, opens upward). Registered as the manager's
## creation popup while open (onGuildNameError / hide_popup from the network).
## GuildInfoPopup.showPopup(TYPE.CREATION | TYPE.EDITION).
class_name GuildInfoPopup
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const TYPE := {CREATION = 1, EDITION = 2}
const POPUP_NAME := "GuildInfoPopup"
const EDIT_FONT_SIZE := 20
const EDIT_FONT_COLOR := Color("#9A6A44")

var _locationSelectWidget: GuildLocationSelectWidget = null
var _guildNameEditBoxDelegate = null  # GuildNameCreationEditBoxDelegate
var _guildDescriptionEditBoxDelegate = null  # GuildDescriptionCreationEditBoxDelegate
var _requireLevels: Array = []
var _indexRequireLevel := 0
var _badge := 1
var _type: int = TYPE.CREATION
var _guildNameEditBox: GuildEditBox = null
var _guildDescriptionEditBox: GuildEditBox = null
var _chooseBadgePopup = null  # GuildChooseBadgePopup

var _imgPopup: Control
var _txtTitle: Label
var _txtGuildName: Label
var _txtGuildNameError: Label
var _imgGuildBadge: Control
var _btnBrowseGuildBadge: BaseButton
var _imgInputGuildName: Control
var _imgInputGuildDescription: Control
var _txtGuildDescription: Label
var _txtGuildRequireLevel: Label
var _btnGuildRequireLevelNext: BaseButton
var _btnGuildRequireLevelPrev: BaseButton
var _nodeLocationWidget: Control


static func create(type: int) -> GuildInfoPopup:
	return GuildCreatePopup.new() if type == TYPE.CREATION else GuildEditPopup.new()


static func showPopup(type: int) -> GuildInfoPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := GuildInfoPopup.create(type)
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	_init_()
	_localize()


func _getCCSFile() -> String:
	return ""


func _init_() -> void:
	_initCCS()
	_initPopup()
	_initData()
	_initComponents()
	_initEvents()
	_initStates()
	_initLocationWidgets()


func _localize() -> void:
	(ui("_txtBrowseGuildBadge") as Label).text = Localization.text("TXT_CREATE_SHORTCUT_2").replace(":", "")
	(ui("_txtGuildNameTitle") as Label).text = Localization.text("txt_guild_name")
	(ui("_txtGuildBadgeTitle") as Label).text = Localization.text("txt_guild_badge")
	(ui("_txtGuildDescriptionTitle") as Label).text = Localization.text("txt_guild_description")
	(ui("_txtGuildRequireLevelTitle") as Label).text = Localization.text("txt_guild_require_level_title")
	var maxTitleWidth := 205.0
	for n in ["_txtGuildNameTitle", "_txtGuildBadgeTitle", "_txtGuildDescriptionTitle", "_txtGuildRequireLevelTitle"]:
		TextUtils.fitTextWidth(ui(n), maxTitleWidth)
	TextUtils.fitTextWidth(ui("_txtBrowseGuildBadge"), _btnBrowseGuildBadge.size.x * 0.9)


func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_imgPopup = ui("_imgPopup")
	_txtTitle = ui("_txtTitle")
	_btnClose = ui("_btnClose")
	_imgInputGuildName = ui("_imgInputGuildName")
	_txtGuildName = ui("_txtGuildName")
	_txtGuildNameError = ui("_txtGuildNameError")
	_imgGuildBadge = ui("_imgGuildBadge")
	_btnBrowseGuildBadge = ui("_btnBrowseGuildBadge")
	_imgInputGuildDescription = ui("_imgInputGuildDescription")
	_txtGuildDescription = ui("_txtGuildDescription")
	_txtGuildRequireLevel = ui("_txtGuildRequireLevel")
	_btnGuildRequireLevelNext = ui("_btnGuildRequireLevelNext")
	_btnGuildRequireLevelPrev = ui("_btnGuildRequireLevelPrev")
	_nodeLocationWidget = ui("_nodeLocationWidget")


func ovr_rootNode() -> Control:
	return _imgPopup


func _initData() -> void:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	_guildNameEditBoxDelegate = GuildNameCreationEditBoxDelegate.new()
	_guildNameEditBoxDelegate.setDelegate(self)
	_guildDescriptionEditBoxDelegate = GuildDescriptionCreationEditBoxDelegate.new()
	_guildDescriptionEditBoxDelegate.setDelegate(self)
	_requireLevels = commonInfo.getRangeRequireLevel() if commonInfo and not commonInfo.getRangeRequireLevel().is_empty() else [50]
	_indexRequireLevel = 0
	_badge = 1
	_type = TYPE.CREATION


func _initEvents() -> void:
	_btnBrowseGuildBadge.pressed.connect(_onBtnChooseBadgeClicked)
	_btnGuildRequireLevelPrev.pressed.connect(_onBtnGuildRequireLevelPrevClicked)
	_btnGuildRequireLevelNext.pressed.connect(_onBtnGuildRequireLevelNextClicked)


func _initStates() -> void:
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_txtGuildDescription.text = Localization.text("txt_guild_description_default")


## the province picker, opening upward; my default province (or the first)
func _initLocationWidgets() -> void:
	_locationSelectWidget = GuildLocationSelectWidget.create()
	_nodeLocationWidget.add_child(_locationSelectWidget)
	var manager := GuildManager.getInstance()
	_locationSelectWidget.setOptions(manager.getLocationList())
	var selectedId := manager.getDefaultLocationCode()
	if selectedId != "":
		_locationSelectWidget.selectOptionId(selectedId)
	else:
		_locationSelectWidget.selectFirstOption()
	_locationSelectWidget.top()


func _initComponents() -> void:
	_initGuildNameEditBox()
	_initGuildDescriptionEditBox()


func _initGuildNameEditBox() -> void:
	_guildNameEditBox = GuildInfoUi.createEditBox(_imgInputGuildName, EDIT_FONT_SIZE, EDIT_FONT_COLOR, _guildNameEditBoxDelegate)
	_guildNameEditBox.name = "_guildNameEditBox"
	_guildNameEditBox.setString("")


func _initGuildDescriptionEditBox() -> void:
	_guildDescriptionEditBox = GuildInfoUi.createEditBox(_imgInputGuildDescription, EDIT_FONT_SIZE, EDIT_FONT_COLOR,
		_guildDescriptionEditBoxDelegate)
	_guildDescriptionEditBox.name = "_guildDescriptionEditBox"
	_guildDescriptionEditBox.setString("")


## the badge chooser, centred 50 px under the "browse" button
func _onBtnChooseBadgeClicked() -> void:
	if _chooseBadgePopup != null and is_instance_valid(_chooseBadgePopup):
		return
	var btnPosition := GameUtils.getWorldPosition(_btnBrowseGuildBadge)
	var win := GameUtils.getWinSize(self)
	var pos := Vector2(win.x * 0.5, btnPosition.y - 50)
	_chooseBadgePopup = GuildChooseBadgePopup.create()
	_chooseBadgePopup.setBadgeIndex(_badge)
	_chooseBadgePopup.setDelegate(self)
	add_child(_chooseBadgePopup)
	_chooseBadgePopup.show_at(pos)


func _onBtnGuildRequireLevelPrevClicked() -> void:
	if _indexRequireLevel > 0:
		_indexRequireLevel -= 1
	updateLayoutRequireLevel()


func _onBtnGuildRequireLevelNextClicked() -> void:
	if _indexRequireLevel < _requireLevels.size() - 1:
		_indexRequireLevel += 1
	updateLayoutRequireLevel()


## enough of the creation unit (gold / gem / shell) for the fee, else the "out of" popup
func _checkResourceForProcessing(fee: float) -> bool:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	if commonInfo == null:
		return true
	var me := LobbyModule.getInstance().getMyUserInfo()
	match commonInfo.getCreationUnit():
		ItemConstants.ITEM_ID.GOLD:
			if fee > float(me.get("gold", 0)):
				PopupManager.showPopupOutOfGold()
				return false
		ItemConstants.ITEM_ID.GEM:
			if fee > float(me.get("ticket", 0)):
				PopupManager.showPopupOutOfGem()
				return false
		ItemConstants.ITEM_ID.MEDAL:
			if fee > float(me.get("medal", 0)):
				PopupManager.showPopupOutOfMedal()
				return false
	return true


func setGuildBadgeIcon(index: int) -> void:
	_badge = index
	Utility.reloadImageTexture(_imgGuildBadge, GuildUtils.getGuildBadgeFile(index))


func getCreationInfo() -> GuildCreationInfo:
	var info := GuildCreationInfo.create()
	info.setGuildAvatar(_badge)
	info.setGuildName(_txtGuildName.text)
	info.setRequireLevel(int(_requireLevels[_indexRequireLevel]))
	info.setGuildDescription(_txtGuildDescription.text)
	info.setLocationCode(_locationSelectWidget.getSelectedId())
	return info


func updateLayoutRequireLevel() -> void:
	var level = _requireLevels[_indexRequireLevel]
	_btnGuildRequireLevelPrev.disabled = not (_indexRequireLevel > 0)
	_btnGuildRequireLevelNext.disabled = not (_indexRequireLevel < _requireLevels.size() - 1)
	_txtGuildRequireLevel.text = str(int(level))


func onGuildNameError(errorStr: String) -> void:
	shakePopup()
	_txtGuildNameError.visible = true
	_txtGuildNameError.text = "* " + errorStr


func shakePopup() -> void:
	GuildInfoUi.shake(_imgPopup, 2, 0.1, 5)


func isGuildNameError() -> bool:
	return _txtGuildNameError.visible


func _syncData() -> void:
	updateLayoutRequireLevel()


## onEnter
func _ready() -> void:
	super()
	_syncData()
	GuildManager.getInstance().setGuildCreationPopup(self)


func _exit_tree() -> void:
	if GuildManager.getInstance().getGuildCreationPopup() == self:
		GuildManager.getInstance().setGuildCreationPopup(null)


func getNameEditBox() -> GuildEditBox:
	return _guildNameEditBox


func getDescriptionEditBox() -> GuildEditBox:
	return _guildDescriptionEditBox


func getLocationSelectWidget() -> GuildLocationSelectWidget:
	return _locationSelectWidget


func getRequireLevel() -> int:
	return int(_requireLevels[_indexRequireLevel])


func getBadge() -> int:
	return _badge


## GuildNameCreationEditBoxDelegate: the name (max - 1 chars, bad words, no line breaks) goes to the label; empty:
## the error
class GuildNameCreationEditBoxDelegate extends RefCounted:
	var _delegate = null  # GuildInfoPopup

	func setDelegate(popup) -> void:
		_delegate = popup

	func editBoxReturn(editBox) -> void:
		if _delegate == null or editBox == null:
			return
		var s: String = editBox.getString().substr(0, GuildConstants.CREATION_INFO.MAX_GUILD_NAME_LENGTH - 1)
		s = BadWordConfig.filterBadWord(s)
		s = s.replace("\r", "").replace("\n", "")
		var text: Label = _delegate._txtGuildName
		var textError: Label = _delegate._txtGuildNameError
		if is_instance_valid(text):
			text.text = s
		if is_instance_valid(textError):
			var result := validateName(s)
			if result["valid"]:
				textError.visible = false
			else:
				_delegate.onGuildNameError(result["errorStr"])

	func validateName(s: String) -> Dictionary:
		if s == "":
			return {"valid": false, "errorStr": Localization.text("txt_name_guild_cannot_empty")}
		return {"valid": true}

	func editBoxEditingDidBegin(editBox) -> void:
		if _delegate == null or editBox == null:
			return
		_delegate._txtGuildName.visible = false

	func editBoxEditingDidEnd(editBox) -> void:
		if _delegate == null or editBox == null:
			return
		_delegate._txtGuildName.visible = true


## GuildDescriptionCreationEditBoxDelegate: the description (bad words, default when empty, max - 1 chars)
class GuildDescriptionCreationEditBoxDelegate extends RefCounted:
	var _delegate = null  # GuildInfoPopup

	func setDelegate(popup) -> void:
		_delegate = popup

	func editBoxReturn(editBox) -> void:
		if _delegate == null or editBox == null:
			return
		var s: String = BadWordConfig.filterBadWord(editBox.getString())
		if s == "":
			s = Localization.text("txt_guild_description_default")
		s = s.substr(0, GuildConstants.CREATION_INFO.MAX_GUILD_DESCRIPTION_LENGTH - 1)
		var text: Label = _delegate._txtGuildDescription
		if is_instance_valid(text):
			text.text = s

	func editBoxEditingDidBegin(editBox) -> void:
		if _delegate == null or editBox == null:
			return
		if is_instance_valid(_delegate._txtGuildDescription):
			_delegate._txtGuildDescription.visible = false

	func editBoxEditingDidEnd(editBox) -> void:
		if _delegate == null or editBox == null:
			return
		if is_instance_valid(_delegate._txtGuildDescription):
			_delegate._txtGuildDescription.visible = true
