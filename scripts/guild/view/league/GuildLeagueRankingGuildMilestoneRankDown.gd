## GuildLeagueRankingGuildMilestoneRankDown — ported from src/game/guild/view/guild-league/GuildLeagueRankingGuildMilestone.js
## (GuildLeagueRankingGuildMilestoneRankDown) The "rank down" tab over the relegated guilds: a HEIGHT-high panel
## centred on the node, the tab image stands on its bottom-right (13 px under it), icon + "XUỐNG HẠNG" text.
class_name GuildLeagueRankingGuildMilestoneRankDown
extends GuildLeagueRankingGuildMilestone

const HEIGHT := 50.0

var _pnl: Control = null
var _milestone: TextureRect = null
var _txt: TextWithIcon = null


static func create() -> GuildLeagueRankingGuildMilestoneRankDown:
	var m := GuildLeagueRankingGuildMilestoneRankDown.new()
	m._initLine()
	return m


func _initLine() -> void:
	_pnl = Control.new()
	_pnl.name = "_pnl"
	_pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pnl.size = Vector2(SIZE.x, HEIGHT)
	add_child(_pnl)
	_milestone = TextureRect.new()
	_milestone.name = "_milestone"
	_milestone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_milestone.texture = ResMgr.getTexture("tab_rank_down.png")
	if _milestone.texture:
		_milestone.size = _milestone.texture.get_size()
	_pnl.add_child(_milestone)
	_txt = TextWithIcon.createIconFirst(Localization.text("txt_rank_down").to_upper(), "icon_rank_down_2.png", 25, Utility.getDefaultFont())
	_txt.setColor(Color("#9e1b05"))
	_milestone.add_child(_txt)
	# anchor (1, 0.5) at (width * 0.6, height * 0.6): the group ends there
	_txt.position = Vector2(_milestone.size.x * 0.6 - _txt.getWidth() * 0.5, _milestone.size.y * (1 - 0.6))
	reset()


## the panel (anchor 0.5, 0.5 on the node) as wide as the list; the tab's bottom-right at (width - 7, -13)
## (RankUp.HEIGHT in JS too)
func reset() -> void:
	var width := _rowWidth(SIZE.x)
	_pnl.size = Vector2(width, GuildLeagueRankingGuildMilestoneRankUp.HEIGHT)
	_pnl.position = -_pnl.size * 0.5
	_milestone.position = Vector2(width - 7 - _milestone.size.x, _pnl.size.y + 13 - _milestone.size.y)
