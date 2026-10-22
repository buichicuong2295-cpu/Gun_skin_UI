## Event36MilestoneData — ported from src/game/event/event36/data/Event36MilestoneData.js
## Milestone of the token-spent track; its gifts can be converted to the selected resource (base gifts kept).
class_name Event36MilestoneData
extends EventMilestoneData

var _convertByResource := false
var _monetization := false
var _baseGifts: Array = []  # EventGiftData[]


func setIndex(index: int) -> void: setID(index)
func getIndex() -> int: return getID()
func setRequireTokenSpent(v) -> void: setAccumulate(Event36Constants.toNumber(v))
func getRequireTokenSpent() -> float: return getAccumulate()
func setConvertByResource(v) -> void: _convertByResource = bool(v)
func isConvertByResource() -> bool: return _convertByResource
func setMonetization(v) -> void: _monetization = bool(v)
func isMonetization() -> bool: return _monetization
func setBaseGifts(gifts: Array) -> void: _baseGifts = cloneGifts(gifts)
func getBaseGifts() -> Array: return _baseGifts


## Event36MilestoneData.clone (EventGrandPrizeData.clone goes through duplicateMilestone)
func duplicateMilestone() -> EventMilestoneData:
	var info := Event36MilestoneData.new()
	info.setID(getID())
	info.setAccumulate(getAccumulate())
	info.setConvertByResource(_convertByResource)
	info.setMonetization(_monetization)
	info.setBaseGifts(_baseGifts)
	info.setGifts(cloneGifts(getGifts()))
	return info


static func cloneGifts(giftsData) -> Array:
	var gifts := []
	for gift in (giftsData if giftsData != null else []):
		if gift:
			gifts.append(EventGiftData.createWithData(gift.getID(), gift.getAmount()))
	return gifts


## ica.proto.event36.MilestoneInfo {index, requireTokenSpent, rewards, convertByResource, isMonetization}
static func createFromProtobuf(pb: Dictionary) -> EventMilestoneData:
	var m := Event36MilestoneData.new()
	m.setIndex(int(Event36Constants.toNumber(pb.get("index", 0))))
	m.setRequireTokenSpent(pb.get("requireTokenSpent", 0))
	m.setConvertByResource(pb.get("convertByResource", false))
	m.setMonetization(pb.get("isMonetization", false))
	var gifts := Event36TierData.parseGifts(pb.get("rewards", []))
	m.setBaseGifts(gifts)
	m.setGifts(gifts)
	return m
