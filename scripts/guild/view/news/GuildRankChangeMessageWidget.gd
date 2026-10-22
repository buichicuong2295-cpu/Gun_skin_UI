## GuildRankChangeMessageWidget — ported from src/game/guild/view/guild-news/GuildNewsComponentWidget.js
## (GuildRankChangeMessageWidget) Daily news: my guild moved up / down in the league ranking (green / red panel) with
## my guild's ranking row (rank box, badge, name, score, promotion / relegation arrow).
## TODO: the row is the league group's GuildLeagueRankingGuildMilestoneOther (not ported yet when this was written):
## its setInfo(guild, rank, status) is filled here on the instanced GuildLeagueGuildMilestone layout.
class_name GuildRankChangeMessageWidget
extends GuildMessageMilestone

var _root: Control = null
var _imgPnl: Control = null
var _txtMessage: Label = null
var _guildInfoWidget: Control = null
var _txtScore: TextWithIcon = null


func _initCCS() -> void:
	syncAllChild(Ccs.GuildRankChangeMessageWidget)
	_root = ui("_root")
	_root.visible = true  # hidden in the csd; the _ccs layout code shows it
	_imgPnl = ui("_imgPnl")
	_txtMessage = ui("_txtMessage")
	_guildInfoWidget = ui("_guildInfoWidget")


func _initStates() -> void:
	# _guildInfoWidget.disableClickEvent()
	var m: Control = _nodes.get("_imgMilestone")
	if m:
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# GuildLeagueRankingGuildMilestoneOther._initTxtScore
	var scoreBox: Control = _nodes.get("_imgScoreBox")
	if m and scoreBox:
		_txtScore = TextWithIcon.createIconFirst("", "icon_guild_league_score.png", 34, Utility.getNumberFont())
		_txtScore.enableOutline(Color("#886754"), 2)
		m.add_child(_txtScore)
		# at the score box's anchor point (from its anchors: the row is not in the tree yet)
		_txtScore.position = Vector2(scoreBox.anchor_left * m.size.x + scoreBox.offset_left,
			scoreBox.anchor_top * m.size.y + scoreBox.offset_top) + scoreBox.pivot_offset


func setInfo(info) -> void:
	_info = info
	if info == null:
		return
	var rankChangeInfo = info.getExtraData()
	if rankChangeInfo == null:
		return
	_setData(rankChangeInfo)


func getMilestoneSize() -> Vector2:
	var s := _root.size
	return Vector2(s.x, s.y + 20)


## info: GuildNotificationData.RankChangeInfo
func _setData(info) -> void:
	var status := 0
	var prevPosition: int = info.previousPosition
	var currentPosition: int = info.currentPosition
	var titleKey := ""
	var imgPanel := ""
	var outlineColor: Color
	if currentPosition < prevPosition:
		titleKey = "txt_guild_news_rank_up"
		outlineColor = Color("#1A782F")
		imgPanel = "guild-news/tab_rank_up.png"
	else:
		titleKey = "txt_guild_news_rank_down"
		outlineColor = Color("#A31F07")
		imgPanel = "guild-news/tab_rank_down.png"
	_txtMessage.text = Localization.text(titleKey)
	LabelStyle.enableOutline(_txtMessage, outlineColor, Utility._settings(_txtMessage).outline_size)
	var s := Utility._settings(_txtMessage)
	s.shadow_color = outlineColor
	UIUtils.loadTexture(_imgPnl, imgPanel)
	match info.changeType:
		ProtoEnum.guild.LeagueRankChangeType.PROMOTED:
			status = C.LEAGUE_RANK.PROMOTION
		ProtoEnum.guild.LeagueRankChangeType.DEMOTED:
			status = C.LEAGUE_RANK.RELEGATION
		ProtoEnum.guild.LeagueRankChangeType.MAINTAINED:
			status = C.LEAGUE_RANK.STAND_STILL
	_setGuildInfo(GuildManager.getInstance().getMyGuildInfo(), info.currentPosition, status)


# ──────────── GuildLeagueRankingGuildMilestoneOther.setInfo(info, rank, status) on _guildInfoWidget ────────────

func _setGuildInfo(guild: GuildData, rank: int, status: int) -> void:
	if guild == null:
		return
	var txtRank: Label = _nodes.get("_txtRank")
	var txtGuildName: Label = _nodes.get("_txtGuildName")
	if txtRank:
		txtRank.text = str(rank)
	if txtGuildName:
		txtGuildName.text = guild.getGuildName()
		LabelStyle.setFontSize(txtGuildName, 27)
		TextUtils.fitTextWidth(txtGuildName, 190)
	var badge: Control = _nodes.get("_imgBadge")
	if badge:
		Utility.reloadImageTexture(badge, GuildUtils.getGuildBadgeFile(guild.getGuildAvatar()))
	if _txtScore:
		_txtScore.setString(MeowUtils.formatNumber(guild.getGuildScore(), 7, true))
		var scoreBox: Control = _nodes.get("_imgScoreBox")
		var w := _txtScore.getWidth()
		if scoreBox and w > 0:
			_txtScore.scale = Vector2.ONE * minf(1.0, scoreBox.size.x * 0.95 / w)
	_adjustGuildInfo(rank)
	_updateRank(status)


func _updateRank(status: int) -> void:
	var icon: Control = _nodes.get("_imgIconRank")
	if icon == null:
		return
	match status:
		C.LEAGUE_RANK.STAND_STILL:
			icon.visible = false
		C.LEAGUE_RANK.PROMOTION:
			icon.visible = true
			Utility.reloadImageTexture(icon, "icon_rank_up_1.png")
		C.LEAGUE_RANK.RELEGATION:
			icon.visible = true
			Utility.reloadImageTexture(icon, "icon_rank_down_1.png")


func _adjustGuildInfo(rank: int) -> void:
	var box := "guild_rank_normal.png"
	var txtOutline := Color("#000000")
	var txtColor := Color("#785114")
	var milestone := "guild_league_user_milestone.png"
	match rank:
		1:
			box = "guild_rank_gold.png"
			txtColor = Color("#713e07")
			txtOutline = Color("#c8650d")
			milestone = "guild_league_user_milestone_1st.png"
		2:
			box = "guild_rank_silver.png"
			txtColor = Color("#155da1")
			txtOutline = Color("#487b91")
			milestone = "guild_league_user_milestone_2nd.png"
		3:
			box = "guild_rank_bronze.png"
			txtColor = Color("#722a0c")
			txtOutline = Color("#8a4545")
			milestone = "guild_league_user_milestone_3rd.png"
	var txtRank: Label = _nodes.get("_txtRank")
	var txtGuildName: Label = _nodes.get("_txtGuildName")
	if txtRank:
		LabelStyle.enableOutline(txtRank, txtOutline, 2)
	if txtGuildName:
		LabelStyle.setTextColor(txtGuildName, txtColor)
	var rankBox: Control = _nodes.get("_imgRankBox")
	if rankBox:
		Utility.reloadImageTexture(rankBox, box)
		EventUiUtils.fitMin(rankBox, 65, 65)
	var m: Control = _nodes.get("_imgMilestone")
	if m:
		UIUtils.loadTexture(m, milestone)
	if txtRank:
		UIUtils.setPositionByPercent(txtRank, 0.5, 0.55)
