## GuildLeagueRankingGuildMilestoneRankUp — ported from src/game/guild/view/guild-league/GuildLeagueRankingGuildMilestone.js
## (GuildLeagueRankingGuildMilestoneRankUp) The "rank up" tab under the promoted guilds: a HEIGHT-high panel centred
## on the node, the tab image hangs from its top-left (15 px over the row above), icon + "LÊN HẠNG" text.
class_name GuildLeagueRankingGuildMilestoneRankUp
extends GuildLeagueRankingGuildMilestone

const HEIGHT := 50.0

var _pnl: Control = null
var _milestone: TextureRect = null
var _txt: TextWithIcon = null


static func create() -> GuildLeagueRankingGuildMilestoneRankUp:
	var m := GuildLeagueRankingGuildMilestoneRankUp.new()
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
	_milestone.texture = ResMgr.getTexture("tab_rank_up.png")
	if _milestone.texture:
		_milestone.size = _milestone.texture.get_size()
	_pnl.add_child(_milestone)
	_txt = TextWithIcon.createIconFirst(Localization.text("txt_rank_up").to_upper(), "icon_rank_up_2.png", 25, Utility.getDefaultFont())
	_txt.setColor(Color("#197b30"))
	_milestone.add_child(_txt)
	# anchor (0, 0.5) at (width * 0.4, height * 0.375): the group starts there
	_txt.position = Vector2(_milestone.size.x * 0.4 + _txt.getWidth() * 0.5, _milestone.size.y * (1 - 0.375))
	reset()


## the panel (anchor 0.5, 0.5 on the node) as wide as the list; the tab's top-left at (5, height + 15)
func reset() -> void:
	var width := _rowWidth(SIZE.x)
	_pnl.size = Vector2(width, HEIGHT)
	_pnl.position = -_pnl.size * 0.5
	_milestone.position = Vector2(5, HEIGHT - (HEIGHT + 15))
