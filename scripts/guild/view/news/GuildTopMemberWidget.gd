## GuildTopMemberWidget — ported from src/game/guild/view/guild-news/GuildNewsComponentWidget.js (GuildTopMemberWidget)
## A top member row of the daily news: rank box (gold / silver / bronze), avatar, name, score.
## The row is centred on this node's origin (JS setContainer, anchor 0.5).
class_name GuildTopMemberWidget
extends BaseNode

var _info = null  # GuildNotificationData.TopMemberInfo
var _avatar: Avatar = null


static func create() -> GuildTopMemberWidget:
	var w := GuildTopMemberWidget.new()
	w.syncAllChild(Ccs.GuildTopMemberWidget)
	w._initUI()
	return w


## the _ccs ctor builds an Avatar in place of _avatar
func _initUI() -> void:
	var holder: Control = ui("_avatar")
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)
	holder.add_child(_avatar)


func getHeight() -> float:
	return (ui("_root") as Control).size.y


func setInfo(info) -> void:
	if info == null:
		return
	_info = info
	setRank(info.rank)
	(ui("_txtUserName") as Label).text = info.getUserName()
	(ui("_txtScore") as Label).text = GuildUtils.formatNumber(info.score, 6)
	_avatar.setUserID(info.userId, true)
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(info.userId))


func setRank(rank: int) -> void:
	(ui("_txtRank") as Label).text = str(rank)
	_adjustUIByRank(rank)


func _adjustUIByRank(rank: int) -> void:
	var box := "guild_rank_normal.png"
	var txtOutline := Color("#785114")
	var milestone := "guild_league_user_milestone.png"
	match rank:
		1:
			txtOutline = Color("#713e07")
			milestone = "guild_league_user_milestone_1st.png"
			box = "guild_rank_gold.png"
		2:
			txtOutline = Color("#155da1")
			milestone = "guild_league_user_milestone_2nd.png"
			box = "guild_rank_silver.png"
		3:
			txtOutline = Color("#722a0c")
			milestone = "guild_league_user_milestone_3rd.png"
			box = "guild_rank_bronze.png"
	LabelStyle.enableOutline(ui("_txtRank") as Label, txtOutline, 2)
	LabelStyle.setTextColor(ui("_txtUserName") as Label, txtOutline)
	# loadTexture: the milestone keeps its size
	UIUtils.loadTexture(ui("_imgMilestone"), milestone)
	var rankBox: Control = ui("_imgRankBox")
	Utility.reloadImageTexture(rankBox, box)
	EventUiUtils.fitMin(rankBox, 55, 55)
