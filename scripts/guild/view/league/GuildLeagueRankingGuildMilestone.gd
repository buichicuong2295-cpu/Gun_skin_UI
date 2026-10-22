## GuildLeagueRankingGuildMilestone — ported from src/game/guild/view/guild-league/GuildLeagueRankingGuildMilestone.js
## Base of the league guild ranking rows: GuildLeagueRankingGuildMilestoneOther (a guild), ...Mine (my guild, under
## the list), ...RankUp / ...RankDown (the promotion / relegation separators). SIZE, TYPE, RANK (= GuildConstants
## .LEAGUE_RANK). The rows are zero-size nodes: their origin is the Cocos anchor point (the row centre).
class_name GuildLeagueRankingGuildMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const SIZE := Vector2(510, 75)
const TYPE := {"MILESTONE_INFO": 100, "RANK_UP": 200, "RANK_DOWN": 300}
const RANK = C.LEAGUE_RANK


func reset() -> void:
	pass


## !guildRankPopup ? SIZE.width : cc.winSize.width - 25 (the rows of the full-screen ranking popup are wider)
func _rowWidth(defaultWidth: float) -> float:
	var popup = GuildManager.getInstance().getGuildRankingPopup()
	if popup == null or not is_instance_valid(popup):
		return defaultWidth
	return GameUtils.getWinSize(self).x - 25

