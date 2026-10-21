## GuildWeeklyMemberContributeMilestone — ported from
## src/game/guild/view/guild-lobby/GuildWeeklyMemberContributeMilestone.js (layout Ccs.GuildWeeklyMemberContributeMilestone)
## A row of the members' weekly points: rank, avatar, name, [position] (deputy / leader), leader crown, the points;
## my row has the green slot. The row takes its _pnl as container (origin = top-left, size SIZE).
class_name GuildWeeklyMemberContributeMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const SIZE := Vector2(574, 85)

var _info: GuildMemberData = null
var _avatar: Avatar = null
var _pressCallback: Callable = Callable()


static func create() -> GuildWeeklyMemberContributeMilestone:
	var m := GuildWeeklyMemberContributeMilestone.new()
	m.syncAllChild(Ccs.GuildWeeklyMemberContributeMilestone)
	GuildLobbyUtils.applyTextures(m, "GuildWeeklyMemberContributeMilestone")
	m._init_()
	GuildLobbyUtils.setContainer(m, m.ui("_pnl"))
	return m


func _init_() -> void:
	_initAvatar()
	(ui("_pnl") as Control).mouse_filter = Control.MOUSE_FILTER_PASS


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


func setPressCallback(callback: Callable) -> void:
	_pressCallback = callback


## the list calls it on a tap (ScrollList.item_clicked)
func _onMilestoneTouched() -> void:
	if _pressCallback.is_valid():
		_pressCallback.call(self)


func setData(userId: int, point: float, index: int) -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	var info := myGuild.getMemberByUserID(userId) if myGuild else null
	if info == null:
		return
	_info = info
	setIsMe(GuildUtils.isMe(userId))
	GuildLobbyUtils.setText(ui("_txtNumber"), str(index))
	GuildLobbyUtils.setText(ui("_txtMemberName"), MeowUtils.sortenString(info.getUserName(), 20, "..."))
	_avatar.setUserID(userId)
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))
	_setPositionInGuild(info.getPosition())
	_setContributePoint(point)


func setIsMe(isMe: bool) -> void:
	var img := ui("_imgMilestone") as Control
	var frame := "guild-weekly-contribute/slot_rank_player.png" if isMe else "guild-weekly-contribute/slot_rank.png"
	var tex := ResMgr.getTexture(frame)
	if img is NinePatchRect and tex:
		var np := img as NinePatchRect
		np.texture = tex
		# setCapInsets(cc.rect(92, 27, 9, 30))
		np.patch_margin_left = 92
		np.patch_margin_top = 27
		np.patch_margin_right = maxi(0, int(tex.get_width()) - 92 - 9)
		np.patch_margin_bottom = maxi(0, int(tex.get_height()) - 27 - 30)
	else:
		GuildLobbyUtils.setImage(img, frame)
	var txtNumber := ui("_txtNumber") as Label
	Utility.setTextColor(txtNumber, Color("#fefedc") if isMe else Color("#FCDDFF"))
	Utility.setOutline(txtNumber, Color("#496d01") if isMe else Color("#781F93"), 3)
	Utility.setTextColor(ui("_txtMemberName") as Label, Color("#518718") if isMe else Color("#785114"))


func _setPositionInGuild(position: int) -> void:
	var showPositionIds := [C.MEMBER_POSITION.DEPUTY_LEADER, C.MEMBER_POSITION.LEADER]
	var txtPosition := ui("_txtPosition") as Label
	txtPosition.text = "[" + GuildUtils.getGuildPositionString(position) + "]"
	txtPosition.visible = showPositionIds.has(position)
	(ui("_imgLeader") as Control).visible = _info.checkPosition(C.MEMBER_POSITION.LEADER)
	TextUtils.fitTextWidth(txtPosition, 190)


func _setContributePoint(point: float) -> void:
	GuildLobbyUtils.setNumber(ui("_txtContributePoint"), point)


func getInfo() -> GuildMemberData:
	return _info
