## GuildInviteMilestone — ported from src/game/guild/view/guild-mail/GuildInviteMilestone.js (the JS builds the same
## widgets in code; layout Ccs.GuildInviteFriendMilestone) A user I can invite to my guild (a friend or a search
## result): avatar, name, gold; invite (off when the user has a guild or was invited). SIZE wide, origin top-left.
class_name GuildInviteMilestone
extends BaseNode

const SIZE := Vector2(551, 100)
const TXT_ENABLED := Color("#32541F")
const TXT_DISABLED := Color("#474747")

var _info: GuildMemberData = null
var _avatar: Avatar = null


static func create() -> GuildInviteMilestone:
	var m := GuildInviteMilestone.new()
	m.syncAllChild(Ccs.GuildInviteFriendMilestone)
	m._init_()
	return m


func _init_() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	_rootNode.position = SIZE * 0.5
	_initAvatar()
	(ui("_btnInvite") as BaseButton).pressed.connect(_onBtnInviteClicked)
	_localize()


func _localize() -> void:
	var txtInvite := ui("_txtInvite") as Label
	txtInvite.text = Localization.text("txt_invite_friend")
	TextUtils.fitTextWidth(txtInvite, (ui("_btnInvite") as Control).size.x * 0.85)


func _initAvatar(border: String = "") -> void:
	if is_instance_valid(_avatar):
		_avatar.queue_free()
	var holder := ui("_imgAvatar") as Control
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, border)
	holder.add_child(_avatar)
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)


func _onBtnInviteClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendGuildInviteUserRequest(_info.getUserID())


func setInfo(info: GuildMemberData) -> void:
	if info == null:
		return
	_info = info
	var userId := info.getUserID()
	GuildLobbyUtils.setText(ui("_txtUserName"), MeowUtils.sortenString(info.getUserName(), 17, "..."))
	var txtGold := ui("_txtUserGold") as Label
	txtGold.text = MeowUtils.formatNumber(info.getUserGold(), 13, true)
	(ui("_imgGold") as Control).position.x = GuildLobbyUtils.textWidth(txtGold) + 5
	setBtnInviteEnable(not info.hasGuild())
	_avatar.setUserID(userId)
	var avatarUrl := AvatarModule.getInstance().checkAndSendAvatarReq(userId)
	if avatarUrl != "":
		_avatar.updateAvatar(avatarUrl)


func getUserID() -> int:
	return _info.getUserID() if _info else -1


func setBtnInviteEnable(enabled: bool) -> void:
	(ui("_btnInvite") as BaseButton).disabled = not enabled
	var txtInvite := ui("_txtInvite") as Label
	Utility.setTextColor(txtInvite, TXT_ENABLED if enabled else TXT_DISABLED)
	GuildLobbyUtils.setShadow(txtInvite, Color("#FFFFFF"))


func isBtnInviteEnabled() -> bool:
	return not (ui("_btnInvite") as BaseButton).disabled


func onInviteSuccessfully() -> void:
	setBtnInviteEnable(false)
