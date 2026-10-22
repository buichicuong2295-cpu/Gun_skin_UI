## GuildLeagueRankingGuildPopup — ported from src/game/guild/view/guild-league/GuildLeagueRankingGuildPopup.js
## Full-screen ranking of the guilds of my league: tier medal + title, the guild rows (GuildLeagueGuildTable: rank up
## / down separators, rows as wide as the screen), my guild under the list (tap = scroll to it), the note.
## Registered as GuildManager's guild ranking popup while it is open.
class_name GuildLeagueRankingGuildPopup
extends PopupBehavior

const POPUP_NAME := "GuildLeagueRankingGuildPopup"

var _table: GuildLeagueGuildTable = null
var _myRank: GuildLeagueRankingGuildMilestoneOther = null
var _pnl: Control = null


static func create() -> GuildLeagueRankingGuildPopup:
	return GuildLeagueRankingGuildPopup.new()


static func showPopup(parent: Node = null) -> GuildLeagueRankingGuildPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := parent.get_node_or_null(POPUP_NAME) as GuildLeagueRankingGuildPopup
	if popup == null:
		popup = create()
		popup.name = POPUP_NAME
		parent.add_child(popup)
		popup.show_popup()
	return popup


func _init() -> void:
	super()
	GuildManager.getInstance().setGuildRankingPopup(self)
	_initRanking()
	_localize()


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_guild_league_rank_guild")


## the background to the screen; the list from 230 px under the top to 150 px over the bottom
func _layout() -> void:
	var img: Control = ui("_imgPopup")
	UIUtils.loadTexture(img, Res.background_guild_sub_1)
	Utility.scaleBgrToFull(img)
	var winH := GameUtils.getWinSize(self).y
	var top := winH - 230
	_pnl.offset_top = -top
	_pnl.offset_bottom = -150
	_myRank.position = Vector2(_pnl.size.x * 0.5, _pnl.size.y)
	_initTableView()


func _initRanking() -> void:
	_initCCS()
	_initData()
	_initMyGuildInfo()
	_initEvents()


func _initData() -> void:
	_table = GuildLeagueGuildTable.new(self, _pnl, true)


func _initCCS() -> void:
	syncAllChild(Ccs.GuildLeagueGuildRanking)
	_pnl = ui("_pnl")
	_pnl.mouse_filter = Control.MOUSE_FILTER_PASS


## RootPopup without a black layer: only its listeners (a tap no widget takes closes, back key);
## _initPopup wires _btnBack to _onBtnCloseClicked
func _initEvents() -> void:
	_initPopup(0)


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _initMyGuildInfo() -> void:
	_myRank = GuildLeagueRankingGuildMilestoneMine.create()
	_myRank.name = "_myRank"
	_myRank.setTouchCallback(scrollToGuild)
	_pnl.add_child(_myRank)


func _initTableView() -> void:
	_table.initTableView()


func getTable() -> GuildLeagueGuildTable:
	return _table


func getMyRank() -> GuildLeagueRankingGuildMilestoneOther:
	return _myRank


func _setNoteVisible(visible: bool) -> void:
	if hasUi("_txtNote"):
		(ui("_txtNote") as Control).visible = visible


## no league or no guild: the note hidden
func _syncData(_v = null) -> void:
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	if myLeague == null or _table.getGuilds().is_empty():
		_setNoteVisible(false)
		_syncMyGuildRankInfo()
		return
	var rank := myLeague.getTier()
	Utility.reloadImageTexture(ui("_imgIcon"), "guild_medal_%d.png" % rank)
	Utility.reloadImageTexture(ui("_imgTitle"), "title_guild_medal_%d.png" % rank)
	var rankUserRewards: Array = myLeague.getRankUserRewards() if myLeague.getRankUserRewards() else []
	var text := Localization.text("txt_rank_guild_note")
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


func _onRankDataUpdated(data = null) -> void:
	_updateRank(data if data != null else GuildManager.getInstance().getGuildRankingData())


func isScrolling() -> bool:
	return _table.isScrolling()


func scrollToGuild(guildId: int) -> void:
	_table.scrollToGuild(guildId)


## onEnter
func _ready() -> void:
	super()
	GuildManager.getInstance().setGuildRankingPopup(self)
	_layout()
	_updateRank(GuildManager.getInstance().getGuildRankingData())
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, _onRankDataUpdated)
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_REWARD_INFO, _syncData)


## onExit
func _exit_tree() -> void:
	if GuildManager.getInstance().getGuildRankingPopup() == self:
		GuildManager.getInstance().setGuildRankingPopup(null)
