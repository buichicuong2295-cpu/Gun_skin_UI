## GuildLeagueTierMessage — ported from src/game/guild/data/GuildMessage.js (GuildLeagueTierMessage)
## A league result message: the guild went up / stayed / went down (GuildConstants.RANK_STATUS) to a tier.
class_name GuildLeagueTierMessage
extends GuildMessage

var _rankStatus := 0
var _tier := 1


static func createTier(messageId: String, rankStatus: int, tier: int, time: float, type: int) -> GuildLeagueTierMessage:
	var info := GuildLeagueTierMessage.new()
	info.setTime(time)
	info.setType(type)
	info.setTier(tier)
	info.setRankStatus(rankStatus)
	info.setMessageID(messageId)
	return info


func getRankStatus() -> int: return _rankStatus
func setRankStatus(rankStatus: int) -> void: _rankStatus = rankStatus
func getTier() -> int: return _tier
func setTier(tier: int) -> void: _tier = tier
