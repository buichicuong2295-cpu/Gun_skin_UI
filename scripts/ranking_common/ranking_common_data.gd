## RankingCommonData — ported from src/game/ranking-common/data/RankingCommonData.js
## (+ RankingCommonDetailData.js as the inner class DetailData)
## RANKING_INFO: the priority type (the lobby icon) and the display types (the popup tabs); RANKING_DETAIL_INFO:
## the royal ranking (ranking.RoyalRankingInfo.commonInfo: expireTime, hasReward, hasCurrentTable, minUser, users,
## rewards). Messages are the decoded protobuf Dictionaries (Proto.decode).
class_name RankingCommonData
extends RefCounted

const T := ProtoEnum.ranking.RankingType

var _priorityType: int = T.Royal
var _types: Array = []
var _royalDetail: DetailData = null
var _hasInfo := false


func _init() -> void:
	clear()


func clear() -> void:
	_priorityType = T.Royal
	_types = RankingCommonConstants.getDefaultDisplayTypes()
	_hasInfo = false
	_royalDetail = null


## ranking.ResponseRankingInfo
func hydrateInfo(response) -> void:
	if not response is Dictionary:
		return
	_hasInfo = true
	var p = response.get("priorityType")
	_priorityType = int(p) if p != null else T.Royal
	var types: Array = response.get("types", [])
	_types = types.map(func(t): return int(t)) if not types.is_empty() else RankingCommonConstants.getDefaultDisplayTypes()


## ranking.ResponseRankingDetailInfo -> its detail (kept when it is the royal one)
func hydrateDetailInfo(response) -> DetailData:
	if not response is Dictionary:
		return null
	var detail := DetailData.new(response)
	if detail.getType() == T.Royal:
		_royalDetail = detail
	return detail


func getPriorityType() -> int: return _priorityType
func getDisplayTypes() -> Array: return _types.duplicate()
func hasInfo() -> bool: return _hasInfo
func getRoyalDetailInfo() -> DetailData: return _royalDetail


## ranking.CommonRankingInfo of the royal ranking, null before its detail arrives
func getRoyalCommonInfo():
	return _royalDetail.getCommonInfo() if _royalDetail else null


## RankingCommonDetailData: one ResponseRankingDetailInfo (type + the detail of that type)
class DetailData extends RefCounted:
	var _type := 0
	var _detail = null
	var _commonInfo = null

	func _init(response = null) -> void:
		hydrate(response)

	func hydrate(response) -> void:
		var r: Dictionary = response if response is Dictionary else {}
		_type = int(r.get("type", 0))
		var field := RankingCommonConstants.getDetailFieldName(_type)
		_detail = r.get(field) if field != "" else null
		_commonInfo = _detail.get("commonInfo") if _detail is Dictionary else null

	func getType() -> int: return _type
	func getDetail(): return _detail
	## ranking.CommonRankingInfo or null
	func getCommonInfo(): return _commonInfo

	## ranking.RoyalRankingInfo or null
	func getRoyalInfo():
		return _detail if _type == ProtoEnum.ranking.RankingType.Royal else null
