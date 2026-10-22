## Event36TierData — ported from src/game/event/event36/data/Event36TierData.js
class_name Event36TierData
extends RefCounted

var _tierIndex: int = 0
var _safePercent: float = 0
var _pouchValueGoldOnReach: float = 0
var _buoyPriceDiamond: float = 0
var _itemRewards: Array = []  # EventGiftData[]


func setTierIndex(tierIndex) -> void: _tierIndex = int(Event36Constants.toNumber(tierIndex))
func getTierIndex() -> int: return _tierIndex
func setIndex(index) -> void: setTierIndex(index)
func getIndex() -> int: return getTierIndex()
func setSafePercent(safePercent: float) -> void: _safePercent = safePercent
func getSafePercent() -> float: return _safePercent
func setPouchValueGoldOnReach(v) -> void: _pouchValueGoldOnReach = Event36Constants.toNumber(v)
func getPouchValueGoldOnReach() -> float: return _pouchValueGoldOnReach
func setBuoyPriceDiamond(v) -> void: _buoyPriceDiamond = Event36Constants.toNumber(v)
func getBuoyPriceDiamond() -> float: return _buoyPriceDiamond
func setItemRewards(itemRewards) -> void: _itemRewards = itemRewards if itemRewards != null else []
func getItemRewards() -> Array: return _itemRewards


## ica.proto.event36.TierInfo {tierIndex, safePercent, pouchValueGoldOnReach, buoyPriceDiamond, itemRewards}
static func createFromProtobuf(pb) -> Event36TierData:
	if not pb is Dictionary:
		return null
	var data := Event36TierData.new()
	data.setTierIndex(pb.get("tierIndex", 0))
	data.setSafePercent(Event36Constants.toNumber(pb.get("safePercent", 0)))
	data.setPouchValueGoldOnReach(pb.get("pouchValueGoldOnReach", 0))
	data.setBuoyPriceDiamond(pb.get("buoyPriceDiamond", 0))
	data.setItemRewards(Event36TierData.parseGifts(pb.get("itemRewards", [])))
	return data


## ica.proto.common.DataGift[] -> EventGiftData[]
static func parseGifts(rewards) -> Array:
	var gifts := []
	for g in (rewards if rewards is Array else []):
		if g is Dictionary:
			gifts.append(EventGiftData.createWithData(int(g.get("itemId", 0)), Event36Constants.toNumber(g.get("amount", 0))))
	return gifts
