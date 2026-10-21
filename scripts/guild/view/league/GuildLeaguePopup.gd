## GuildLeaguePopup — ported from src/game/guild/view/guild-league/GuildLeaguePopup.js
## Full-screen league summary: me (avatar, name, rank among the members, league score, my rank's rewards when my
## guild is promoted), my guild (badge, name, league rank + status, tier medal, score), the league fishes and the
## time left; "watch more" opens the detail popup on the matching tab, help = the guide. Fades in, closes at once.
class_name GuildLeaguePopup
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const POPUP_NAME := "GuildLeaguePopup"
const SCORE_ICON := "icon_guild_league_score.png"

var _txtScore: TextWithIcon = null
var _txtScoreGuild: TextWithIcon = null
var _txtScoreOriginalX := 0.0
var _rewards: Array = []  # ItemCell
var _fishIcons: Array = []  # GuildLeagueTabFish
var _members: Array = []
var _avatarUser: Avatar = null
var _endTimeLeague := 0.0
var _timer: Timer = null


static func create() -> GuildLeaguePopup:
	return GuildLeaguePopup.new()


static func showPopup() -> GuildLeaguePopup:
	var tree := Engine.get_main_loop() as SceneTree
	var parent: Node = tree.current_scene if tree else null
	if parent == null:
		return null
	if parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := create()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildLeaguePopup)
	GuildLeagueUi.loadMissingTextures(self, {"_btnMoreUser": "guild-league/Button_More.png",
		"_btnMoreGuild": "guild-league/Button_More.png", "_btnMoreFish": "guild-league/Button_More.png",
		"_imgRankBoxUser": "guild-league/Box_Rank_2.png", "_imgRankBoxGuild": "guild-league/Box_Rank_3.png",
		"_imgTimeLeftFish": "guild-info/XP_progress_2.png"})
	(ui("_imgBgr") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # setTouchEnabled(true): swallows
	_initData()
	_initEvents()
	_localize()


## _initCCS: the anchors resolve in the tree
func _initCCS() -> void:
	# the _ccs ctor's Avatar (square, 70 x 70) in place of the _avatarUser image
	var holder: Control = ui("_avatarUser")
	_avatarUser = Avatar.create(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")), Avatar.AVATAR_TYPE_SQUARE)
	_avatarUser.position = holder.size * 0.5
	_avatarUser.adaptWithSize(70, 70)
	holder.add_child(_avatarUser)
	_avatarUser.setUserID(GuildUtils.myUserId())
	var txtNameUser: Label = ui("_txtNameUser")
	txtNameUser.text = _myDisplayName()
	TextUtils.fitTextWidth(txtNameUser, 140)
	_initTxtScore()
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild:
		var txtNameGuild: Label = ui("_txtNameGuild")
		txtNameGuild.text = myGuild.getGuildName()
		TextUtils.fitTextWidth(txtNameGuild, 140)
		Utility.reloadImageTexture(ui("_imgAvatarGuild"), GuildUtils.getGuildBadgeFile(myGuild.getGuildAvatar()))


static func _myDisplayName() -> String:
	return LobbyLayer.getDisplayName(LobbyModule.getInstance().getMyUserInfo())


func _initTxtScore() -> void:
	_txtScore = TextWithIcon.createIconFirst("0", SCORE_ICON, 30, Utility.getNumberFont())
	_txtScore.name = "_txtScore"
	_txtScore.enableOutline(Color("#886754"), 2)
	_txtScore.setIconScale(0.7)
	ui("_nodeUser").add_child(_txtScore)
	EventUiUtils.setPos(_txtScore, Vector2(-113, -5))
	_txtScoreOriginalX = _txtScore.position.x

	_txtScoreGuild = TextWithIcon.createIconFirst("0", SCORE_ICON, 34, Utility.getNumberFont())
	_txtScoreGuild.name = "_txtScoreGuild"
	_txtScoreGuild.enableOutline(Color("#886754"), 2)
	_txtScoreGuild.setIconScale(0.85)
	var scoreBox: Control = ui("_imgScoreBoxGuild")
	ui("_nodeGuild").add_child(_txtScoreGuild)
	_txtScoreGuild.position = scoreBox.position + scoreBox.pivot_offset


func _initEvents() -> void:
	(ui("_btnBack") as BaseButton).pressed.connect(hide_popup)
	(ui("_btnInfo") as BaseButton).pressed.connect(_onBtnHelpClicked)
	GameUtils.initPressableWidget(ui("_btnMoreUser"), _onBtnWatchMoreMemberClicked)
	GameUtils.initPressableWidget(ui("_btnMoreGuild"), _onBtnWatchMoreGuildClicked)
	GameUtils.initPressableWidget(ui("_btnMoreFish"), _onBtnWatchMoreFishClicked)


func _localize() -> void:
	for n in ["_txtMoreUser", "_txtMoreGuild", "_txtMoreFish"]:
		(ui(n) as Label).text = Localization.text("txt_watch_more")
	(ui("_txtTitle") as Label).text = Localization.text("txt_guild_lobby_league_button").to_upper()
	(ui("_txtTitleUser") as Label).text = Localization.text("txt_guild_league_user").to_upper()
	(ui("_txtTitleGuild") as Label).text = Localization.text("txt_guild_league_guild").to_upper()
	(ui("_txtTitleFish") as Label).text = Localization.text("txt_guild_league_note").to_upper()


func _initData() -> void:
	_rewards = []
	_fishIcons = []


func show_popup() -> void:
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func hide_popup() -> void:
	queue_free()


## onEnter
func _ready() -> void:
	_initCCS()
	_syncMineInfo()
	_syncListFish()
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, func(_d): _syncMineInfo())


func _onBtnHelpClicked() -> void:
	GuildLeagueGuide.showPopup(self)


func _onBtnWatchMoreMemberClicked() -> void:
	GuildLeagueDetailPopup.showPopup(GuildLeagueDetailPopup.TAB_INDEX.USER)


func _onBtnWatchMoreGuildClicked() -> void:
	GuildLeagueDetailPopup.showPopup(GuildLeagueDetailPopup.TAB_INDEX.GUILD)


func _onBtnWatchMoreFishClicked() -> void:
	GuildLeagueDetailPopup.showPopup(GuildLeagueDetailPopup.TAB_INDEX.FISH)


func _syncMineInfo() -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if not myGuild:
		return
	_members = myGuild.getGuildMembers().duplicate()
	_members.sort_custom(func(a, b): return a.getLeagueScore() > b.getLeagueScore())
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	var myLeagueType: int = myLeague.getLeagueType() if myLeague else C.LEAGUE_RANK.STAND_STILL
	var myInfo := myGuild.getMe()
	if not myInfo:
		return
	var userScore := myInfo.getLeagueScore()
	var rank := _members.find(myInfo) + 1
	var rankRewards: Array = myLeague.getRankUserRewards() if myLeague else []
	_txtScore.setString(MeowUtils.formatNumber(userScore, 9, true))
	_txtScore.position.x = _txtScoreOriginalX + _txtScore.getWidth() * 0.5
	if rank - 1 < rankRewards.size() and rankRewards[rank - 1]:
		_addReward(rankRewards[rank - 1])
	else:
		_addReward(null)
	_adjust(rank)
	if myLeague == null:
		return
	var guildTier := myLeague.getTier()
	Utility.reloadImageTexture(ui("_imgIconRankGuild"), "guild_medal_%d.png" % guildTier)
	var guildRank := myLeague.getLeagueIndex() + 1
	_adjustGuild(guildRank, myLeagueType)
	_txtScoreGuild.setString(MeowUtils.formatNumber(myGuild.getGuildScore(), 9, true))
	var w := _txtScoreGuild.getWidth()
	_txtScoreGuild.scale = Vector2.ONE * (minf(1, (ui("_imgScoreBoxGuild") as Control).size.x * 0.95 / w) if w > 0 else 1.0)


## rewards: {rewards: [EventGiftData]}
func _addReward(rewards) -> void:
	for r in _rewards:
		if is_instance_valid(r):
			r.queue_free()
	_rewards = []
	if rewards == null or not (rewards is Dictionary) or rewards.get("rewards") == null:
		return
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	var myLeagueType: int = myLeague.getLeagueType() if myLeague else C.LEAGUE_RANK.STAND_STILL
	var rewardVisible := myLeagueType == C.LEAGUE_RANK.PROMOTION
	var config := _getRewardConfig()
	var items: Array = rewards["rewards"]
	var nItem := items.size()
	var scale_ := 3.0 / nItem if nItem > 3 else 1.0
	var node: Control = ui("_nodeRewardUser")
	for i in nItem:
		var id: int = items[i].getID()
		var item := ItemCell.create()
		item.setID(id)
		item.setAmount(items[i].getAmount())
		item.scale = Vector2.ONE * 0.6 * scale_
		item.addBackground(config["backgroundRes"], 2)
		item.setItemTouched(false)
		item.visible = rewardVisible
		LabelStyle.setFontSize(item._txtAmount, 46)
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, Color.WHITE)
		LabelStyle.enableOutline(item._txtAmount, config["textOutline"], 3)
		if ItemsManager.getInstance().checkItemCategory(id, ItemConstants.CATEGORY.GUILD_MEDAL):
			item._txtAmount.visible = false
		_rewards.append(item)
		node.add_child(item)
	var bx := 0.0
	for reward in _rewards:
		if reward:
			bx -= 85 * scale_ * 0.5
			EventUiUtils.setPos(reward, Vector2(bx, 0))
			bx -= 85 * scale_ * 0.5
	(ui("_txtNameUser") as Label).text = GuildLeagueUserMilestone.shortName(_myDisplayName(), 16 if rewardVisible else 40)


func getRewards() -> Array:
	return _rewards


func getFishIcons() -> Array:
	return _fishIcons


func _adjust(rank: int) -> void:
	var box := "guild-league/Box_Rank_2.png"
	var txtOutline := Color("#000000")
	match rank:
		1:
			box = "guild_rank_gold.png"
			txtOutline = Color("#c8650d")
		2:
			box = "guild_rank_silver.png"
			txtOutline = Color("#487b91")
		3:
			box = "guild_rank_bronze.png"
			txtOutline = Color("#8a4545")
	var txtRank: Label = ui("_txtRankUser")
	Utility.setTextColor(txtRank, Color("#FFFFFF"))
	Utility.setOutline(txtRank, txtOutline, 2)
	Utility.reloadImageTexture(ui("_imgRankBoxUser"), box)
	txtRank.text = str(rank)
	UIUtils.setPositionByPercent(txtRank, 0.5, 0.52)


func _adjustGuild(rank: int, type: int) -> void:
	var box := "guild-league/Box_Rank_3.png"
	var txtOutline := Color("#000000")
	match rank:
		1:
			box = "guild_rank_gold.png"
			txtOutline = Color("#c8650d")
		2:
			box = "guild_rank_silver.png"
			txtOutline = Color("#487b91")
		3:
			box = "guild_rank_silver.png"
			txtOutline = Color("#487b91")
	var txtRank: Label = ui("_txtRankGuild")
	Utility.setTextColor(txtRank, Color("#FFFFFF"))
	Utility.setOutline(txtRank, txtOutline, 2)
	txtRank.text = str(rank)
	Utility.reloadImageTexture(ui("_imgRankBoxGuild"), box)
	UIUtils.setPositionByPercent(txtRank, 0.5, 0.52)
	GuildLeagueRankingGuildMilestoneOther.setRankStatusIcon(ui("_imgIconRankStatusGuild"), type)


func _getRewardConfig() -> Dictionary:
	return {"textOutline": Color("#8B6248"), "backgroundRes": "frame_gift_top10.png"}


func _syncListFish() -> void:
	var info := GuildManager.getInstance().getMyGuildLeagueInfo()
	if not info:
		return
	var ids := info.getFishIds()
	for icon in _fishIcons:
		if is_instance_valid(icon):
			icon.queue_free()
	_fishIcons = []
	var node: Control = ui("_nodeListFish")
	for id in ids:
		var icon := GuildLeagueTabFish.new()
		icon.setFish(int(id))
		icon.scale = Vector2.ONE * 0.9
		_fishIcons.append(icon)
		node.add_child(icon)
	EventUiUtils.layoutHorizontal(_fishIcons, Vector2.ZERO, 115)
	_setEndTimeLeague(info.getEndTime())


func _setEndTimeLeague(time: float) -> void:
	_endTimeLeague = time
	var remainTime := _endTimeLeague - TimeUtil.now()
	_setTextLeagueTime(remainTime)
	if remainTime <= 86400:
		updateLeagueRemainTime()
		if _timer == null:
			_timer = Timer.new()
			_timer.wait_time = 0.5
			_timer.timeout.connect(updateLeagueRemainTime)
			add_child(_timer)
		_timer.start()
	elif remainTime <= 0:
		runActionsWaitingLeague()


## UIUtils.setTextString(txt, str, maxWidth, true)
func _setTextLeagueTime(remainTime: float) -> void:
	var txt: Label = ui("_txtTimeLeftFish")
	txt.text = TimeUtil.formatCountdownTime(remainTime)
	TextUtils.fitTextWidth(txt, (ui("_imgTimeLeftFish") as Control).size.x * 0.95)


func updateLeagueRemainTime() -> void:
	var remainTime := _endTimeLeague - TimeUtil.now()
	if remainTime > 0:
		_setTextLeagueTime(remainTime)
	else:
		if _timer:
			_timer.stop()
		runActionsWaitingLeague()


func runActionsWaitingLeague() -> void:
	var txt: Label = ui("_txtTimeLeftFish")
	txt.text = Localization.text("TXT_RANKING_WAITING")
	TextUtils.fitTextWidth(txt, (ui("_imgTimeLeftFish") as Control).size.x * 0.95)
