## RankingCommonConstants — ported from src/game/ranking-common/RankingCommonConstants.js
## The ranking hub's events, its ranking types (protobuf ranking.RankingType) in display order, the tab names /
## time texts and the top 3 rank icons.
class_name RankingCommonConstants
extends RefCounted

const T := ProtoEnum.ranking.RankingType

## EventBus events (RankingCommonConstants.Event): Info (ranking.ResponseRankingInfo or null), DetailInfo
## (RankingCommonDetailData), Reddot (no data)
const Event := {
	Info = "RankingCommonInfo",
	DetailInfo = "RankingCommonDetailInfo",
	Reddot = "RankingCommonReddot",
}


## the ResponseRankingDetailInfo field holding the detail of a type ("" when it has none)
static func getDetailFieldName(type: int) -> String:
	return "royal" if type == T.Royal else ""


## a ranking whose table lives in this module (the others embed their own feature's view)
static func isInlineType(type: int) -> bool:
	return type == T.Royal


static func getDefaultDisplayTypes() -> Array:
	return [T.Royal, T.FreeMode, T.NocIndex, T.Guild, T.EventT1, T.EndlessBossPower, T.EndlessBossMemberShip]


static func getDisplayTypes() -> Array:
	return getDefaultDisplayTypes()


static func getTypeName(type) -> String:
	match type:
		T.Royal:
			return Localization.text("TXT_RANKING")
		T.FreeMode:
			return Localization.text("TXT_SHOOT_FISH")
		T.NocIndex:
			return Localization.text("txt_noc_index_title")
		T.Guild:
			return Localization.text("txt_guild")
		T.EventT1:
			return Localization.text("name_feature_event")
		T.EndlessBossPower, T.EndlessBossMemberShip:
			return Localization.text("txt_endless_boss")
	return Localization.text("TXT_RANKING")


## the tab's line under its name when the ranking has no time left ("" for the royal one)
static func getTypeTimeText(type) -> String:
	if type == T.Royal:
		return ""
	return Localization.text("txt_goto")


static func getRankIcon(rank: int) -> String:
	match rank:
		2:
			return "rank_2_num.png"
		3:
			return "rank_3_num.png"
	return "rank_1_num.png"


static func isEndlessBossType(type) -> bool:
	return type == T.EndlessBossPower or type == T.EndlessBossMemberShip


## the endless boss ranking (protobuf common.RankingType) of a ranking-common type
static func getEndlessBossRankingType(type) -> int:
	if type == T.EndlessBossMemberShip:
		return ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership
	return ProtoEnum.common.RankingType.RankingTypeEndlessBossPower
