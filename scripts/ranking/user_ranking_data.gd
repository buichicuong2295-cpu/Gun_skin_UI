## UserRankingData — ported from src/game/ranking/UserRankingData.js
## One row of a ranking table (common.RankingUser).
class_name UserRankingData
extends RefCounted

var _rank := 1
var _userId := 0
var _userName := ""
var _userScore := 0.0
var _lastUpdated := 0.0
## ItemGiftData[]
var _rewards: Array = []


## common.RankingUser
static func createFromProtoObj(obj: Dictionary) -> UserRankingData:
	var res := UserRankingData.new()
	res.setUserID(int(obj.get("userID", 0)))
	res.setUserName(str(obj.get("userName", "")))
	res.setUserScore(float(obj.get("score", 0)))
	res.setLastUpdated(float(obj.get("lastUpdated", 0)))
	return res


func setUserID(v: int) -> void: _userId = v
func getUserID() -> int: return _userId
func setRank(v: int) -> void: _rank = v
func getRank() -> int: return _rank
func setUserName(v: String) -> void: _userName = v
func getUserName() -> String: return _userName
func setUserScore(v: float) -> void: _userScore = v
func getUserScore() -> float: return _userScore
func setLastUpdated(v: float) -> void: _lastUpdated = v
func getLastUpdated() -> float: return _lastUpdated
func getRewards() -> Array: return _rewards
func setRewards(v: Array) -> void: _rewards = v
