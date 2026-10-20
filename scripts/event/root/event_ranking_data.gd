## EventRankingData — RootEventData + EventRankingStatusBehavior (src/game/event/root/data/RootEventData.js).
## JS mixes the behavior into Event22Data / Event28Data / Event30Data / Event31Data; here those extend this class.
## Subclasses keep the ranking list in _users (EventUserRankingData[]) and override getRankKey().
class_name EventRankingData
extends RootEventData

var _users: Array = []
var _rankIndexCache: float = 0
var _rankIndexStatus: int = EventConstant.RANK.STAND_STILL


func getRankKey() -> String:
	return ""


static func _myUserId() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


func loadRankIndexCache() -> void:
	_rankIndexCache = UserData.getNumberFromKey(getRankKey() + str(_myUserId()), 0)


func saveRankIndexCache() -> void:
	UserData.setNumberFromKey(getRankKey() + str(_myUserId()), _rankIndexCache)


func getMyRankIndex() -> int:
	var myIndex := -1
	if _users.is_empty():
		return myIndex
	var me := _myUserId()
	for i in _users.size():
		var user = _users[i]
		if user and user.getUserID() == me:
			myIndex = i + 1
	return myIndex


func updateRankStatus() -> void:
	var myIndex := getMyRankIndex()
	if _rankIndexCache <= 0:
		_rankIndexStatus = EventConstant.RANK.STAND_STILL
	elif myIndex < _rankIndexCache:
		_rankIndexStatus = EventConstant.RANK.PROMOTION
	elif myIndex > _rankIndexCache:
		_rankIndexStatus = EventConstant.RANK.RELEGATION
	else:
		_rankIndexStatus = EventConstant.RANK.STAND_STILL
	_rankIndexCache = myIndex
	saveRankIndexCache()


func getMyRankStatus() -> int:
	return _rankIndexStatus


func getIconRankStatus() -> String:
	match _rankIndexStatus:
		EventConstant.RANK.PROMOTION:
			return "icon_rank_up_1.png"
		EventConstant.RANK.RELEGATION:
			return "icon_rank_down_1.png"
	return ""


func getTextRankStrokeStatus() -> Color:
	match _rankIndexStatus:
		EventConstant.RANK.PROMOTION:
			return Color("#398d2a")
		EventConstant.RANK.RELEGATION:
			return Color("#ff3108")
	return Color("#1e77c7")
