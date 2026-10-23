## Event36GrandPrizeData — ported from src/game/event/event36/data/Event36GrandPrizeData.js
## The grand prize of Event36 is the MilestoneTrackInfo (current token spent + milestones).
class_name Event36GrandPrizeData
extends EventGrandPrizeData


## ica.proto.event36.MilestoneTrackInfo {currentTokenSpent, milestones}; null when absent
static func createFromProtobuf(pb) -> Event36GrandPrizeData:
	if not pb is Dictionary:
		return null
	var data := Event36GrandPrizeData.new()
	data.setCurrentAccumulate(Event36Constants.toNumber(pb.get("currentTokenSpent", 0)))
	var milestones := []
	for m in pb.get("milestones", []):
		if m is Dictionary:
			milestones.append(Event36MilestoneData.createFromProtobuf(m))
	data.setMilestones(milestones)
	return data
