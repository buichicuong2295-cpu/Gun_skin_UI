## GuildApplicationFormMilestone — ported from src/game/guild/view/guild-mail/GuildApplicationFormMilestone.js
## (the JS builds the same widgets in code; layout Ccs.GuildApplicationFormMilestone) An application to join my guild:
## avatar, name, gold; accept / decline (both off once pressed). The row is SIZE wide, its origin the top-left.
class_name GuildApplicationFormMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const SIZE := Vector2(551, 100)
const TXT_ACCEPT := Color("#32541F")
const TXT_DECLINE := Color("#8C1C19")

var _info: GuildUserApplicationForm = null
var _avatar: Avatar = null


static func create() -> GuildApplicationFormMilestone:
	var m := GuildApplicationFormMilestone.new()
	m.syncAllChild(Ccs.GuildApplicationFormMilestone)
	m._init_()
	return m


func _init_() -> void:
	# createMileStoneSlot(SIZE): the milestone sits at the slot's centre
	size = SIZE
	custom_minimum_size = SIZE
	_rootNode.position = SIZE * 0.5
	_initAvatar()
	(ui("_btnAccept") as BaseButton).pressed.connect(_onBtnAcceptClicked)
	(ui("_btnDecline") as BaseButton).pressed.connect(_onBtnDeclineClicked)
	_localize()


func _localize() -> void:
	var txtAccept := ui("_txtAccept") as Label
	var txtDecline := ui("_txtDecline") as Label
	txtAccept.text = Localization.text("txt_accept")
	txtDecline.text = Localization.text("txt_decline")
	Utility.setTextColor(txtAccept, TXT_ACCEPT)
	Utility.setTextColor(txtDecline, TXT_DECLINE)
	TextUtils.fitTextWidth(txtAccept, (ui("_btnAccept") as Control).size.x * 0.9)
	TextUtils.fitTextWidth(txtDecline, (ui("_btnDecline") as Control).size.x * 0.9)


func _initAvatar(border: String = "") -> void:
	if is_instance_valid(_avatar):
		_avatar.queue_free()
	var holder := ui("_imgAvatar") as Control
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, border)
	holder.add_child(_avatar)
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)


func _onBtnAcceptClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendBrowseGuildApplicationForm(_info.getFormID(), _info.getGuildID(), C.APPLICATION_PROCESS.ACCEPT)
	_disableBtns()


func _onBtnDeclineClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendBrowseGuildApplicationForm(_info.getFormID(), _info.getGuildID(), C.APPLICATION_PROCESS.DECLINE)
	_disableBtns()


func _disableBtns() -> void:
	(ui("_btnAccept") as BaseButton).disabled = true
	(ui("_btnDecline") as BaseButton).disabled = true


func setInfo(info: GuildUserApplicationForm) -> void:
	if info == null:
		return
	_info = info
	var userId := info.getUserID()
	var userName := info.getUserName()
	if userName == "":
		userName = Localization.text("TXT_RANKING_TITLE_CHANNEL") + " " + str(userId)
	GuildLobbyUtils.setText(ui("_txtUserName"), MeowUtils.sortenString(userName, 17, "..."))
	var txtGold := ui("_txtUserGold") as Label
	txtGold.text = MeowUtils.formatNumber(info.getUserGold(), 17, true)
	(ui("_imgGold") as Control).position.x = GuildLobbyUtils.textWidth(txtGold) + 5
	_avatar.setUserID(userId)
	var avatarUrl := AvatarModule.getInstance().checkAndSendAvatarReq(userId)
	if avatarUrl != "":
		_avatar.updateAvatar(avatarUrl)


func getFormID() -> int:
	return _info.getFormID() if _info else -1


func runActionDisappear() -> void:
	create_tween().tween_property(self, "modulate:a", 0.0, 0.2)
