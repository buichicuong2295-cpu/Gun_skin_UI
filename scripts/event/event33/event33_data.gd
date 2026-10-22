## Event33Data — ported from src/game/event/event33/data/Event33Data.js (+ Event33MilestoneData.js: the grand prize
## is EventGrandPrizeData / EventMilestoneData, Event33GrandPrizeData adds nothing but the protobuf reader and clone)
## Wheel event: a gift wheel (8 slots, some gifts can be swapped for an option), a multiplier wheel, play modes with a
## token cost and a reward multiple, the grand prize bar filled by sub tokens.
## The wheel gifts / multiples / modes are the protobuf objects (Dictionaries), as in the JS.
class_name Event33Data
extends RootEventData

const LOGTAG := "[Event33Data]"

var _grandPrizeData: EventGrandPrizeData = null
## ica.proto.event33.WheelGiftInfo[] {id, item: {itemId, amount}, options: DataGift[]}
var _wheelGifts: Array = []
## ica.proto.event33.WheelMultipleInfo[] {id, multiple}
var _wheelMultiples: Array = []
var _currentModeId := 0
## ica.proto.event33.ModeInfo[] {id, cost, rewardMultiple}
var _modeInfos: Array = []


func setWheelGifts(value: Array) -> void: _wheelGifts = value
func getWheelGifts() -> Array: return _wheelGifts
func setWheelMultiples(value: Array) -> void: _wheelMultiples = value
func getWheelMultiples() -> Array: return _wheelMultiples
func setGrandPrizeData(value: EventGrandPrizeData) -> void: _grandPrizeData = value
func getGrandPrizeData() -> EventGrandPrizeData: return _grandPrizeData
func setCurrentModeId(value: int) -> void: _currentModeId = value
func getCurrentModeId() -> int: return _currentModeId
func setModeInfos(value: Array) -> void: _modeInfos = value
func getModeInfos() -> Array: return _modeInfos


## (the JS object has two getModeInfo: the later one, a search by id, wins)
func getModeInfo(modeId: int):
	for info in _modeInfos:
		if int(info.get("id", 0)) == modeId:
			return info
	return null


func getCurrentMode():
	return getModeInfo(_currentModeId)


func resetSessionData() -> void:
	pass


func clearLogin() -> void:
	super()
	_grandPrizeData = null
	_currentModeId = 0
	_modeInfos = []


func hasReddot() -> bool:
	var easiestModeCost: float = float(_modeInfos[0].get("cost", 0)) if not _modeInfos.is_empty() else 0.0
	return _token >= easiestModeCost


## @return EventGiftData[]: the gifts of the milestones passed with `score` more
func getMilestoneEarnGift(score: float) -> Array:
	var cloneData := EventGrandPrizeData.clone(_grandPrizeData)
	return cloneData.earnScore(score) if cloneData else []


func addMilestoneScore(score: float) -> void:
	if _grandPrizeData:
		_grandPrizeData.addScore(score)


## Event33GrandPrizeData.createFromProtobuf(ica.proto.event33.GrandPrizeInfo): milestones {id, requireAccumulate,
## rewards}
static func grandPrizeFromProtobuf(info: Dictionary) -> EventGrandPrizeData:
	var gp := EventGrandPrizeData.new()
	gp.setCurrentAccumulate(float(info.get("currentAccumulate", 0)))
	var milestones := []
	for m in info.get("milestones", []):
		var d := EventMilestoneData.new()
		d.setID(int(m.get("id", 0)))
		d.setAccumulate(float(m.get("requireAccumulate", 0)))
		d.setGifts(EventGiftData.readArrayProto(m.get("rewards", [])))
		milestones.append(d)
	gp.setMilestones(milestones)
	return gp


## Event33Utils.getSubTokenAmount(gifts: ItemGiftData[])
static func getSubTokenAmount(gifts: Array) -> float:
	var amount := 0.0
	for gift in gifts:
		if gift and gift.getID() == ItemConstants.ITEM_ID.EVENT_33_SUB_TOKEN:
			amount += gift.getAmount()
	return amount


## Event33RewardOption: a gift a wheel slot can be swapped for
class RewardOption extends RewardItemData:
	var _isSelected := false

	func getIsSelected() -> bool: return _isSelected
	func setIsSelected(value: bool) -> void: _isSelected = value

	static func create3(itemId: int, amount: float, isSelected: bool) -> RewardOption:
		var res := RewardOption.new()
		res.setID(itemId)
		res.setAmount(amount)
		res.setIsSelected(isSelected)
		return res

	## gift: ica.proto.common.DataGift
	static func createFromProtobuf(gift: Dictionary) -> RewardOption:
		return create3(int(gift.get("itemId", 0)), float(gift.get("amount", 0)), false)
