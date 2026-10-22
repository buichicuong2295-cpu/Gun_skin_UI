## GuildLeagueRankingGuildMilestoneMine — ported from src/game/guild/view/guild-league/GuildLeagueRankingGuildMilestone.js
## (GuildLeagueRankingGuildMilestoneMine) My guild's row under the ranking list (own layout, the frame stays): it
## swallows the touch, a tap scrolls the list to my guild (touch callback).
class_name GuildLeagueRankingGuildMilestoneMine
extends GuildLeagueRankingGuildMilestoneOther


static func create() -> GuildLeagueRankingGuildMilestoneOther:
	var m := GuildLeagueRankingGuildMilestoneMine.new()
	m.syncAllChild(Ccs.GuildLeagueGuildMilestoneMine)
	GuildLeagueUi.loadMissingTextures(m, {"_imgMilestone": "guild-league/Slot_Current_Guild.png",
		"_imgRankBox": "guild-league/Box_Rank_3.png"})
	m._initRow()
	return m


## enableTouched(_imgMilestone, true, true)
func _initStates() -> void:
	_imgMilestone.mouse_filter = Control.MOUSE_FILTER_STOP


func _adjust(rank: int) -> void:
	var box := "guild_rank_normal.png"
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
	Utility.setOutline(_txtRank, txtOutline, 2)
	Utility.reloadImageTexture(_imgRankBox, box)
	EventUiUtils.fitMin(_imgRankBox, 65, 65)
	UIUtils.setPositionByPercent(_txtRank, 0.5, 0.55)
