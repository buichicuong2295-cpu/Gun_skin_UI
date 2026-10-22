## GuildLeagueDetailFishTab — ported from src/game/guild/view/guild-league/GuildLeagueDetailFishTab.js
## The "Loại cá" tab of the league detail popup: the league fishes by map (GuildFishMapMilestone rows) and the notes.
## Zero-size node, origin = the bottom centre.
class_name GuildLeagueDetailFishTab
extends BaseNode

const DESIGN_HEIGHT := 1136.0

var _milestones: Array = []
var _tab: GuildLeagueDetailTab = null


static func create() -> GuildLeagueDetailFishTab:
	var t := GuildLeagueDetailFishTab.new()
	t.syncAllChild(Ccs.GuildLeagueDetailFishTab)
	t._tab = GuildLeagueDetailTab.adoptFrom(t.ui("_tab"))
	t._initData()
	t._initEvents()
	t._localize()
	return t


## the tab grows with the screen: the list, the title and the note go up by dy, the background grows
func _layout() -> void:
	var dy := GameUtils.getWinSize(self).y - DESIGN_HEIGHT
	if dy == 0:
		return
	(ui("_scrollView") as Control).offset_top -= dy
	(ui("_txtTitle") as Control).position.y -= dy
	(ui("_txtNote2") as Control).position.y -= dy
	(ui("_imgBgr") as Control).offset_top -= dy


func _localize() -> void:
	(ui("_txtNote1") as Label).text = Localization.text("txt_guild_league_tut_4")
	(ui("_txtNote2") as Label).text = Localization.text("txt_guild_league_tut_1")
	(ui("_txtTitle") as Label).text = Localization.text("quest_title").to_upper()


func getTabWidget() -> GuildLeagueDetailTab:
	return _tab


func _initData() -> void:
	_milestones = []


func _initEvents() -> void:
	pass


func getMilestones() -> Array:
	return _milestones


func _syncData() -> void:
	_milestones = GuildFishMapMilestone.syncScrollView(ui("_scrollView"))


## onEnter (after the layout: the list takes the scroll view's size)
func _ready() -> void:
	_layout()
	_syncData()
