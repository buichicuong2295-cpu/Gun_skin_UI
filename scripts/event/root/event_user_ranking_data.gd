## EventUserRankingData — ported from src/game/event/event22/data/Event22UserRanking.js (Event22UserRanking) +
## src/game/event/root/data/EventUserRankingData.js (rewards, createFromRankingUser), the base of Event28UserRankingData / Event30UserRankingData (they only add rewards + createFromProtobufObj).
class_name EventUserRankingData
extends RefCounted

var _userId: int = 0
var _userName: String = ""
var _userScore: float = 0
var _lastUpdated: float = 0
var _rewards: Array = []  # ItemGiftData[] / RewardItemData[]


func setUserID(userId: int) -> void: _userId = userId
func getUserID() -> int: return _userId
func setUserName(userName: String) -> void: _userName = userName
func getUserName() -> String: return _userName
func setUserScore(score: float) -> void: _userScore = score
func getUserScore() -> float: return _userScore
func getLastUpdated() -> float: return _lastUpdated
func setLastUpdated(value: float) -> void: _lastUpdated = value
func getRewards() -> Array: return _rewards
func setRewards(value) -> void: _rewards = value if value != null else []


## > 0 if this is higher rank than other, 0 if equal
func compareTo(other: EventUserRankingData) -> float:
	if _userScore != other._userScore:
		return _userScore - other._userScore
	return other._lastUpdated - _lastUpdated


## ica.proto.common.RankingUser {userID, userName, score, lastUpdated}
## (Event30UserRankingData.createFromProtobufObj does not copy lastUpdated)
static func createFromProtobufObj(obj: Dictionary) -> EventUserRankingData:
	var res := EventUserRankingData.new()
	res.setUserID(int(obj.get("userID", 0)))
	res.setUserName(str(obj.get("userName", "")))
	res.setUserScore(float(obj.get("score", 0)))
	return res


## EventUserRankingData.createFromRankingUser(obj): ica.proto.common.RankingUser or a plain object
## {userID|userId, userName, score|userScore, rewards, lastUpdated}
static func createFromRankingUser(obj) -> EventUserRankingData:
	var res := EventUserRankingData.new()
	var o: Dictionary = obj if obj is Dictionary else {}
	res.setUserID(int(o.get("userID", o.get("userId", 0))))
	res.setUserName(str(o.get("userName", "")))
	res.setUserScore(float(o.get("score", o.get("userScore", 0))))
	if o.get("rewards"):
		res.setRewards(o["rewards"])
	if o.get("lastUpdated"):
		res.setLastUpdated(float(o["lastUpdated"]))
	return res
