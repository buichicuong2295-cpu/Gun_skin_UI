## Event36BetLevelData — ported from src/game/event/event36/data/Event36BetLevelData.js
class_name Event36BetLevelData
extends RefCounted

var _id: int = 0
var _tokenPerTurn: float = 0
var _mineDetectorPrice: float = 0
var _tiers: Array = []  # Event36TierData[] sorted by index


func setID(id: int) -> void: _id = id
func getID() -> int: return _id
func setTokenPerTurn(tokenPerTurn: float) -> void: _tokenPerTurn = tokenPerTurn
func getTokenPerTurn() -> float: return _tokenPerTurn
func isFreeDive() -> bool: return _tokenPerTurn == 0
func setMineDetectorPrice(price: float) -> void: _mineDetectorPrice = price
func getMineDetectorPrice() -> float: return _mineDetectorPrice


func setTiers(tiers) -> void:
	_tiers = []
	for t in (tiers if tiers != null else []):
		if t:
			_tiers.append(t)
	_tiers.sort_custom(func(a, b): return a.getIndex() < b.getIndex())


func getTiers() -> Array: return _tiers
func getTierRewards() -> Array: return _tiers


func getTierInfoByIndex(index) -> Event36TierData:
	var i := int(Event36Constants.toNumber(index))
	for tier in _tiers:
		if tier and tier.getIndex() == i:
			return tier
	return null


func getTierRewardInfoByTierIndex(tierIndex) -> Event36TierData:
	return getTierInfoByIndex(tierIndex)


## ica.proto.event36.BetLevelInfo {id, tokenPerTurn, mineDetectorPrice, tiers}
static func createFromProtobuf(pb) -> Event36BetLevelData:
	if not pb is Dictionary:
		return null
	var data := Event36BetLevelData.new()
	data.setID(int(Event36Constants.toNumber(pb.get("id", 0))))
	data.setTokenPerTurn(Event36Constants.toNumber(pb.get("tokenPerTurn", 0)))
	data.setMineDetectorPrice(Event36Constants.toNumber(pb.get("mineDetectorPrice", 0)))
	var tiers := []
	for t in pb.get("tiers", []):
		tiers.append(Event36TierData.createFromProtobuf(t))
	data.setTiers(tiers)
	return data
