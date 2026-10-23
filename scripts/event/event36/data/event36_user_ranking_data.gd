## Event36UserRankingData — ported from src/game/event/event36/data/Event36UserRankingData.js
class_name Event36UserRankingData
extends EventUserRankingData


## raw: ica.proto.common.RankingUser or a plain {userID|userId, userName, score|userScore, rewards, lastUpdated}
func hydrate(raw) -> void:
	var o: Dictionary = raw if raw is Dictionary else {}
	setUserID(int(Event36Constants.toNumber(o.get("userID", o.get("userId", 0)))))
	setUserName(str(o.get("userName", "")))
	setUserScore(Event36Constants.toNumber(o.get("score", o.get("userScore", 0))))
	setRewards(o.get("rewards", []))
	if o.get("lastUpdated"):
		setLastUpdated(Event36Constants.toNumber(o["lastUpdated"]))


## (same signature as EventUserRankingData.createFromProtobufObj; the instance is an Event36UserRankingData)
static func createFromProtobufObj(obj: Dictionary) -> EventUserRankingData:
	var res := Event36UserRankingData.new()
	res.hydrate(obj)
	return res


static func createFromProtoObj(obj: Dictionary) -> EventUserRankingData:
	return createFromProtobufObj(obj)
