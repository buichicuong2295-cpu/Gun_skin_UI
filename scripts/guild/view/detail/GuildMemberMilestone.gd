## GuildMemberMilestone — ported from src/game/guild/view/guild-detail/GuildMemberMilestone.js
## (layout scenes/ccs/game/guild/info/GuildMemberMilestone.tscn = _ccs.GuildMemberMilestone; Ccs.GuildMemberMilestone
## points to the older detail/ copy) A member row of the guild detail: rank, avatar, name + [position], leader crown,
## online / last online, reborn badge, total contribute points, weekly points (or gold: setGoldMode, other guilds);
## mine has the other slot. A tap opens the member card (the detail popup's onShowUserDetail, via its ScrollList).
## The row takes its _pnl as container (origin = top-left, size SIZE).
class_name GuildMemberMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const LAYOUT := "res://scenes/ccs/game/guild/info/GuildMemberMilestone.tscn"
const SIZE := Vector2(574, 85)

var _info: GuildMemberData = null
var _avatar: Avatar = null
var _rebornIcon: RebornArmorial = null
var _nameWidth := 147.0  # the layout width of _txtMemberName


static func create() -> GuildMemberMilestone:
	var m := GuildMemberMilestone.new()
	m.syncAllChild(LAYOUT)
	GuildLobbyUtils.applyTextures(m, "GuildMemberMilestone")
	m._init_()
	GuildLobbyUtils.setContainer(m, m.ui("_pnl"))
	return m


func _init_() -> void:
	_initAvatar()
	(ui("_pnl") as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	_nameWidth = (ui("_txtMemberName") as Control).size.x
	_localize()


func _localize() -> void:
	GuildLobbyUtils.setText(ui("_txtOnline"), Localization.text("txt_online"))


func _initAvatar(_hudId: int = 0) -> void:
	var holder := ui("_imgAvatar") as Control
	if holder == null:
		return
	if is_instance_valid(_avatar):
		_avatar.queue_free()
	# TODO(GĐ4): the HUD's friend avatar frame (ItemConfig.getFriendAvatarFrame is not ported)
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	holder.add_child(_avatar)
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)


func _enter_tree() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ON_GUILD_CHANGE_POSITION, onChangePositionEvent)
	if _info:
		EventBus.addListenerToNode(self, CustomEvent.GUILD_USER_POINT_CHANGED + "_%d" % _info.getUserID(), _onUserPointChanged)


func setInfo(info: GuildMemberData, index: int) -> void:
	if info == null:
		return
	var hadInfo := _info != null
	_info = info
	var userId := info.getUserID()
	var isOnline := info.isOnline()
	GuildLobbyUtils.setImage(ui("_imgMilestone"), "guild-detail/slot_user.png" if GuildUtils.isMe(userId) else "guild-detail/slot_rank_wood.png")
	GuildLobbyUtils.setText(ui("_txtNumber"), str(index))
	var txtName := ui("_txtMemberName") as Label
	txtName.text = MeowUtils.sortenString(info.getUserName(), 20, "...")
	_avatar.setUserID(userId)
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))
	(ui("_imgOnline") as Control).visible = isOnline
	(ui("_imgOffline") as Control).visible = not isOnline
	GuildLobbyUtils.setText(ui("_txtOffline"), info.getLastOnlineString())
	_setPositionInGuild(info.getPosition())
	_showReborn(info.getUserLevelReborn())
	_setContributePoint(info.getContributePoint())
	_setWeekContributePoint(userId)
	if is_inside_tree() and not hadInfo:
		EventBus.addListenerToNode(self, CustomEvent.GUILD_USER_POINT_CHANGED + "_%d" % userId, _onUserPointChanged)


func _setPositionInGuild(position: int) -> void:
	var showPositionIds := [C.MEMBER_POSITION.DEPUTY_LEADER, C.MEMBER_POSITION.LEADER]
	var txtPosition := ui("_txtPosition") as Label
	var txtName := ui("_txtMemberName") as Label
	txtPosition.text = "[" + GuildUtils.getGuildPositionString(position) + "]"
	var txtPositionVisible := showPositionIds.has(position)
	txtPosition.visible = txtPositionVisible
	# Cocos Text sizes to its string: the position follows the name
	txtName.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	txtName.size.x = maxf(_nameWidth, GuildLobbyUtils.textWidth(txtName))
	txtPosition.position.x = GuildLobbyUtils.textWidth(txtName) + 5
	(ui("_imgLeader") as Control).visible = _info.checkPosition(C.MEMBER_POSITION.LEADER)
	TextUtils.fitTextWidth(txtPosition, 120)
	if txtPositionVisible:
		var maxWidthForName := 270.0  # room for the online / offline text
		var txtPositionWidth := GuildLobbyUtils.textWidth(txtPosition)
		var txtNameMaxWidth := maxWidthForName - txtPositionWidth
		if GuildLobbyUtils.textWidth(txtName) <= txtNameMaxWidth:
			return
		# setContentSize(max) + autoFitEllipsis
		txtName.text = _info.getUserName()
		txtName.clip_text = true
		txtName.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		txtName.size.x = txtNameMaxWidth
		txtPosition.position.x = txtNameMaxWidth + 5


func setIndex(index: int) -> void:
	GuildLobbyUtils.setText(ui("_txtNumber"), str(index))


func getUserID() -> int:
	return _info.getUserID() if _info else -1


func getInfo() -> GuildMemberData:
	return _info


func _showReborn(level: int) -> void:
	if is_instance_valid(_rebornIcon):
		_rebornIcon.queue_free()
		_rebornIcon = null
	if level <= 0:
		return
	var pnl := ui("_pnl") as Control
	_rebornIcon = RebornArmorial.new(level, RebornArmorial.TYPE_MINI, 0.75)
	pnl.add_child(_rebornIcon)
	_rebornIcon.position = Vector2(pnl.size.x * 0.12, pnl.size.y * (1 - 0.3))


func _setContributePoint(point: float) -> void:
	GuildLobbyUtils.setNumber(ui("_txtContributePoint"), point)


func _setWeekContributePoint(userId: int) -> void:
	var contributeConfigData := GuildManager.getInstance().getContributeConfigData()
	if contributeConfigData == null:
		return
	var point := float(contributeConfigData.getTopWeeklyContributeMap().get(userId, 0))
	GuildLobbyUtils.setNumber(ui("_txtWeekContributePoint"), point)


## the weekly column shows the member's gold instead (GuildOtherDetailPopup)
func setGoldMode() -> void:
	if _info == null:
		return
	GuildLobbyUtils.setImage(ui("_imgWeekContributePoint"), "common_small_gold.png")
	GuildLobbyUtils.setNumber(ui("_txtWeekContributePoint"), _info.getUserGold())


func onChangePositionEvent(data) -> void:
	if _info == null or not (data is Dictionary):
		return
	if int(data.get("userID", 0)) != _info.getUserID():
		return
	if int(data.get("guildID", 0)) != _info.getGuildID():
		return
	_setPositionInGuild(int(data.get("position", 1)))


## JS reads the event data as the new point (the core sends the contribute response): a number is used, else the
## member's point (already updated by GuildManager.onGuildContribute)
func _onUserPointChanged(data) -> void:
	if data is float or data is int:
		_setContributePoint(float(data))
	elif _info:
		_setContributePoint(_info.getContributePoint())
