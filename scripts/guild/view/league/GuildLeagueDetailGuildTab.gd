## GuildLeagueDetailGuildTab — ported from src/game/guild/view/guild-league/GuildLeagueDetailGuildTab.js
## (+ ck.CountdownTimer) The "Làng" tab of the league detail popup: my league tier (medal, name, time left), the
## promotion / relegation note, the guilds of my league (GuildLeagueGuildTable: rows + rank up / down separators),
## my guild's row under the list (tap = scroll to it). Zero-size node, origin = the bottom centre.
class_name GuildLeagueDetailGuildTab
extends BaseNode

const DESIGN_HEIGHT := 1136.0

var _table: GuildLeagueGuildTable = null
var _myRank: GuildLeagueRankingGuildMilestoneOther = null
var _tab: GuildLeagueDetailTab = null
var _countdown: EndlessBossUi.Countdown = null
var _pnl: Control = null


static func create() -> GuildLeagueDetailGuildTab:
	var t := GuildLeagueDetailGuildTab.new()
	t.syncAllChild(Ccs.GuildLeagueDetailGuildTab)
	t._initTab()
	return t


func _initTab() -> void:
	_pnl = ui("_pnl")
	_pnl.mouse_filter = Control.MOUSE_FILTER_PASS
	_tab = GuildLeagueDetailTab.adoptFrom(ui("_tab"))
	_countdown = EndlessBossUi.Countdown.new(self, ui("_txtTimeLeft"))
	_initData()
	_initMyGuildInfo()
	_initEvents()
	_localize()


func _initData() -> void:
	_table = GuildLeagueGuildTable.new(self, _pnl, false)
	_setNoteVisible(false)


## my guild's row on the panel's bottom centre (zOrder 3: over the list)
func _initMyGuildInfo() -> void:
	_myRank = GuildLeagueRankingGuildMilestoneMine.create()
	_myRank.name = "_myRank"
	_myRank.setTouchCallback(scrollToGuild)
	_pnl.add_child(_myRank)


func _initEvents() -> void:
	pass


func _localize() -> void:
	pass


## the tab grows with the screen: the list, the league bar and the note go up by dy, the background grows
func _layout() -> void:
	if ResourceLoader.exists(Res.background_guild_league_frame_guild):
		UIUtils.loadTexture(ui("_imgBgr"), Res.background_guild_league_frame_guild)
	var dy := GameUtils.getWinSize(self).y - DESIGN_HEIGHT
	if dy != 0:
		_pnl.offset_top -= dy
		(ui("_imgGuildLeague") as Control).position.y -= dy
		(ui("_txtNote") as Control).position.y -= dy
		(ui("_imgBgr") as Control).offset_top -= dy
	_myRank.position = Vector2(_pnl.size.x * 0.5, _pnl.size.y)
	_initTableView()


func _initTableView() -> void:
	_table.initTableView()


## setGuildMilestoneTouchEnabled(false) (RankingCommonPopup): the rows and my row don't react to taps
func setGuildMilestoneTouchEnabled(enabled: bool) -> void:
	_table.disableMilestoneTouch = not enabled
	_syncGuildMilestoneTouch(_myRank)
	_table.reloadData()


func _syncGuildMilestoneTouch(slot: GuildLeagueRankingGuildMilestoneOther) -> void:
	if _table.disableMilestoneTouch and slot:
		slot.disableClickEvent()


func getTabWidget() -> GuildLeagueDetailTab:
	return _tab


func getTable() -> GuildLeagueGuildTable:
	return _table


func getMyRank() -> GuildLeagueRankingGuildMilestoneOther:
	return _myRank


## ck.CountdownTimer.setExpireTime
func setExpireTime(endTime: float) -> void:
	_countdown.setExpireTime(endTime)


func _setNoteVisible(visible: bool) -> void:
	if hasUi("_txtNote"):
		(ui("_txtNote") as Control).visible = visible


## my league's tier / time left and the note; no league or no guild: the note hidden. The note's first row (the
## promotion / relegation counts) is dropped when both are 0.
func _syncData() -> void:
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	if myLeague == null or _table.getGuilds().is_empty():
		_setNoteVisible(false)
		_syncMyGuildRankInfo()
		return
	var rank := myLeague.getTier()
	(ui("_txtGuildLeague") as Label).text = Localization.text("txt_guild_tier_%d" % rank)
	Utility.reloadImageTexture(ui("_imgGuildLeagueMedal"), "guild_medal_%d.png" % rank)
	setExpireTime(myLeague.getEndTime())
	var rankUserRewards: Array = myLeague.getRankUserRewards() if myLeague.getRankUserRewards() else []
	var text := Localization.text("txt_rank_guild_note")
	if _table.promotionCount() == 0 and _table.relegationCount() == 0:
		var rows := text.split("\n")
		if rows.size() > 1:
			text = "\n".join(rows.slice(1))
	text = text.replace("{1}", str(_table.promotionCount())) \
		.replace("{2}", str(_table.relegationCount())) \
		.replace("{3}", str(rankUserRewards.size()))
	(ui("_txtNote") as Label).text = text
	_setNoteVisible(true)
	_syncMyGuildRankInfo()


func _syncMyGuildRankInfo() -> void:
	var idx := 0
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if not myGuild:
		return
	var guilds := _table.getGuilds()
	for i in guilds.size():
		if guilds[i] and guilds[i].getGuildID() == myGuild.getGuildID():
			idx = i
			myGuild.setGuildScore(guilds[i].getGuildScore())
			break
	if _myRank:
		_myRank.setInfo(myGuild, idx + 1, _table.getCellStatus(idx))
		_syncGuildMilestoneTouch(_myRank)


func getCellStatus(idx: int) -> int:
	return _table.getCellStatus(idx)


## no guild: the data reset (note hidden), the list emptied
func _updateRank(data) -> void:
	if not _table.setData(data):
		_setNoteVisible(false)
		_table.reloadData()
		return
	_syncData()
	_table.reloadData()


func syncData() -> void:
	_updateRank(GuildManager.getInstance().getGuildRankingData())


func _onRankDataUpdated(data = null) -> void:
	_updateRank(data if data != null else GuildManager.getInstance().getGuildRankingData())


func isScrolling() -> bool:
	return _table.isScrolling()


func scrollToGuild(guildId: int) -> void:
	_table.scrollToGuild(guildId)


## onEnter: the layout needs the screen size (in the tree), then the ranking data
func _ready() -> void:
	_layout()
	syncData()
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, _onRankDataUpdated)
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_REWARD_INFO, func(_v = null): syncData())
