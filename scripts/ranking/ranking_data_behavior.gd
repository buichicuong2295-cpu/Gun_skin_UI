## RankingDataBehavior — ported from src/game/ranking/RankingDataBehavior.js
## One ranking (common.RankingType): the current table, its time window, rewards, my score since last seen (red dot).
class_name RankingDataBehavior
extends RefCounted

var _hasCurrentTable := false
var _hasReward := false
var _groupID := 0
var _timeEnd := 0.0
var _timeStart := 0.0
var _minUserRanking := 10
## UserRankingData[]
var _users: Array = []
var _rewards: Array = []
var _lastScore := 0.0
var _type := 0
var _scoreID := 0


func hasReddot() -> bool:
	if _hasReward:
		return true
	return getScoreUpdate() > 0 and _lastScore > 0


func getScoreID() -> int: return _scoreID


func setType(type: int) -> void:
	_type = type
	if _type == ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership:
		_scoreID = ItemConstants.ITEM_ID.ENDLESS_BOSS_RANKING_SCORE
	else:
		_scoreID = ItemConstants.ITEM_ID.ENDLESS_BOSS_RANKING_POWER_SCORE


func getType() -> int: return _type
func setHasCurrentTable(v: bool) -> void: _hasCurrentTable = v
func hasCurrentTable() -> bool: return _hasCurrentTable
func setHasReward(v: bool) -> void: _hasReward = v
func hasReward() -> bool: return _hasReward
func setMinUserRanking(v: int) -> void: _minUserRanking = v
func getMinUserRanking() -> int: return _minUserRanking
func setGroupId(v: int) -> void: _groupID = v
func getGroupId() -> int: return _groupID
func setTimeStart(v: float) -> void: _timeStart = v
func getTimeStart() -> float: return _timeStart
func setEXP(v: float) -> void: _timeEnd = v
func getEXP() -> float: return _timeEnd
func getRankingUsers() -> Array: return _users
func setRankingUsers(v: Array) -> void: _users = v
func hasRanking() -> bool: return not _users.is_empty()
func getNumUser() -> int: return _users.size()


func getMyRank() -> UserRankingData:
	for u in _users:
		if u.getUserID() == UserData.currentUserId:
			return u
	return null


func getScoreUpdate() -> float:
	# an expired table keeps _users (and the old score) but _lastScore was reset to 0
	if not _hasCurrentTable:
		return 0
	var myRank := getMyRank()
	if not myRank:
		return 0
	return myRank.getUserScore() - _lastScore


func resetLastScore() -> void:
	_lastScore = 0


func updateLastScore() -> void:
	var myRank := getMyRank()
	if not myRank or not _hasCurrentTable:
		resetLastScore()
		return
	_lastScore = myRank.getUserScore()
