## EventMilestoneData — ported from src/game/event/root/data/EventMilestoneData.js
class_name EventMilestoneData
extends RefCounted

var _id: int = 0
var _accumulate: float = 0
var _gifts: Array = []  # EventGiftData[]


func setID(id: int) -> void: _id = id
func getID() -> int: return _id
func setAccumulate(accumulate: float) -> void: _accumulate = accumulate
func getAccumulate() -> float: return _accumulate
func setGifts(gifts: Array) -> void: _gifts = gifts
func getGifts() -> Array: return _gifts


func hasItem(id: int) -> bool:
	for gift in _gifts:
		if gift and gift.getID() == id:
			return true
	return false


## new instance of the same class (Event30MilestoneData.clone keeps its class)
func duplicateMilestone() -> EventMilestoneData:
	var info: EventMilestoneData = get_script().new()
	info.setID(_id)
	info.setAccumulate(_accumulate)
	var gifts := []
	for g in _gifts:
		gifts.append(EventGiftData.createWithData(g.getID(), g.getAmount()))
	info.setGifts(gifts)
	return info


static func clone(milestone: EventMilestoneData) -> EventMilestoneData:
	return milestone.duplicateMilestone() if milestone else null


## ica.proto.eventXX.MilestoneInfo {id, accumulate, rewards: DataGift[]} (Event30MilestoneData.createFromProtobuf)
static func createFromProtobuf(pb: Dictionary) -> EventMilestoneData:
	var m := EventMilestoneData.new()
	m.setID(int(pb.get("id", 0)))
	m.setAccumulate(float(pb.get("accumulate", 0)))
	m.setGifts(EventGiftData.createFromProtoObjectArr(pb.get("rewards", [])))
	return m
