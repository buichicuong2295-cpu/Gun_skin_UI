## Event36DiveStateData — ported from src/game/event/event36/data/Event36DiveData.js (Event36DiveStateData)
## The dive in progress: tier reached, pouch, tools used this turn. The bet level id is local (not in the proto).
class_name Event36DiveStateData
extends RefCounted

var _betLevelId: int = 0
var _hasBetLevelId := false
var _currentTier: int = 0
var _pouchValue: float = 0
var _mineDetectorUsedCountThisTurn: int = 0
var _buoyUsedCountThisTurn: int = 0
var _pouchItemRewards: Array = []  # EventGiftData[]


func setBetLevelId(value) -> void:
	_betLevelId = int(Event36Constants.toNumber(value))
	_hasBetLevelId = true


func getBetLevelId() -> int: return _betLevelId
func hasBetLevelId() -> bool: return _hasBetLevelId
func setCurrentTier(value) -> void: _currentTier = int(Event36Constants.toNumber(value))
func getCurrentTier() -> int: return _currentTier
func setPouchValue(value) -> void: _pouchValue = Event36Constants.toNumber(value)
func getPouchValue() -> float: return _pouchValue
func setMineDetectorUsedCountThisTurn(value) -> void: _mineDetectorUsedCountThisTurn = int(Event36Constants.toNumber(value))
func getMineDetectorUsedCountThisTurn() -> int: return _mineDetectorUsedCountThisTurn
func setBuoyUsedCountThisTurn(value) -> void: _buoyUsedCountThisTurn = int(Event36Constants.toNumber(value))
func getBuoyUsedCountThisTurn() -> int: return _buoyUsedCountThisTurn
func setPouchItemRewards(value) -> void: _pouchItemRewards = value if value != null else []
func getPouchItemRewards() -> Array: return _pouchItemRewards


## ica.proto.event36.DiveStateInfo {currentTier, pouchValue, mineDetectorUsedCountThisTurn, buoyUsedCountThisTurn,
## pouchItemRewards}; null when the message is absent
static func createFromProtobuf(pb) -> Event36DiveStateData:
	if not pb is Dictionary:
		return null
	var data := Event36DiveStateData.new()
	data.setCurrentTier(pb.get("currentTier", 0))
	data.setPouchValue(pb.get("pouchValue", 0))
	data.setMineDetectorUsedCountThisTurn(pb.get("mineDetectorUsedCountThisTurn", 0))
	data.setBuoyUsedCountThisTurn(pb.get("buoyUsedCountThisTurn", 0))
	data.setPouchItemRewards(Event36TierData.parseGifts(pb.get("pouchItemRewards", [])))
	return data
