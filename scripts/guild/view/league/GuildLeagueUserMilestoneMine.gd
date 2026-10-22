## GuildLeagueUserMilestoneMine — ported from src/game/guild/view/guild-league/GuildLeagueUserMilestone.js
## (GuildLeagueUserMilestoneMine) My row under the member ranking (own layout and frame); a tap scrolls the list to me.
class_name GuildLeagueUserMilestoneMine
extends GuildLeagueUserMilestone


static func create() -> GuildLeagueUserMilestone:
	var m := GuildLeagueUserMilestoneMine.new()
	m.syncAllChild(Ccs.GuildLeagueUserMilestoneMine)
	GuildLeagueUi.loadMissingTextures(m, {"_imgMilestone": "guild-league/Slot_Current_User.png",
		"_imgRankBox": "guild-league/Box_Rank_2.png"})
	m._initRow()
	return m


func _adjust(rank: int) -> void:
	var box := "guild-league/Box_Rank_2.png"
	var txtOutline := Color("#785114")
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
	UIUtils.setPositionByPercent(_txtRank, 0.5, 0.52)


func _addReward(rewards) -> void:
	super(rewards)
	if rewards == null or not (rewards is Dictionary) or rewards.get("rewards") == null:
		return
	if _rewards.is_empty():
		return
	var nItem: int = (rewards["rewards"] as Array).size()
	_layoutRewards(0.9, 3.0 / nItem if nItem > 3 else 1.0)
