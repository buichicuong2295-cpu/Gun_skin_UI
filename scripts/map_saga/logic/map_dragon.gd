## MapDragon — ported from src/game/map-saga/logic/MapDragon.js
## setInfo receives the dragon prize list [{id, value}] of MAP_SAGA_INFO.
class_name MapDragon
extends MapSagaBase

const FT := RoomConstants.FishType
## MapDragon.BoardType
const BoardType := {"SMALL": 1, "MEDIUM": 2, "BIG": 3}

var _fishes: Array = []
var _bestDragon = null
var _worstDragon = null


func getMapId() -> int:
	return ROOM_TYPE.DRAGON_PALACE


## info.reduce(f1.value > f2.value ? f1 : f2) / (f1.value < f2.value ? f1 : f2)
func setInfo(info) -> void:
	_fishes = info if info is Array else []
	_bestDragon = null
	_worstDragon = null
	for fish in _fishes:
		if _bestDragon == null or not (_bestDragon["value"] > fish["value"]):
			_bestDragon = fish
		if _worstDragon == null or not (_worstDragon["value"] < fish["value"]):
			_worstDragon = fish


func checkAndSendJoinRoomRequest(callback: Callable = Callable()) -> bool:
	if super(callback):
		if callback.is_valid():
			callback.call()
		RoomModule.getInstance().sendIngameJoinExtendRoom(getMapId())
		return true
	showPopupLockFeature()
	return false


func getHighlightFishType() -> int:
	return getBestDragon()


func getFishes() -> Array:
	var ids := [
		FT.JACKPOT_DRAGON, FT.FIVE_ELEMENTS_DRAGON, FT.METAL_DRAGON, FT.WOOD_DRAGON, FT.WATER_DRAGON, FT.FIRE_DRAGON,
		FT.EARTH_DRAGON, FT.KING_DRAGON, FT.THUNDER_CAT, FT.PIRANHA, FT.FISH_GA, FT.FISH_FOX, FT.FISH_COC,
		FT.FISH_CATHANTAI, FT.DRAGON_MERMAID, FT.FESTIVAL_FISH, FT.LIGHT_DRAGON, FT.WHALE, FT.DARK_DRAGON,
		FT.THUNDER_DRAGON, FT.FAIRY_DRAGON, FT.IRON_DRAGON, FT.GREEN_DRAGON, FT.BROWN_DRAGON, FT.BLUE_DRAGON,
		FT.RED_DRAGON, FT.KOI_FISH, FT.OTTER, FT.GOLDFISH, FT.AXOLOTL,
	]
	# JS stable sort by priorityIds.indexOf(id2) - indexOf(id1): JACKPOT_DRAGON, best dragon, then the rest in order
	var priorityIds := [getBestDragon(), FT.JACKPOT_DRAGON]
	var keyed := []
	for i in ids.size():
		keyed.append([-priorityIds.find(ids[i]), i, ids[i]])
	keyed.sort()
	return keyed.map(func(k): return k[2])


func getUniqueFishes() -> Array:
	return [
		FT.FIVE_ELEMENTS_DRAGON, FT.METAL_DRAGON, FT.WOOD_DRAGON, FT.WATER_DRAGON, FT.FIRE_DRAGON, FT.EARTH_DRAGON,
		FT.KING_DRAGON, FT.LIGHT_DRAGON, FT.WHALE, FT.DARK_DRAGON, FT.THUNDER_DRAGON, FT.FAIRY_DRAGON, FT.IRON_DRAGON,
		FT.GREEN_DRAGON, FT.BROWN_DRAGON, FT.BLUE_DRAGON, FT.RED_DRAGON, FT.KOI_FISH, FT.OTTER, FT.GOLDFISH, FT.AXOLOTL,
	]


func getBestDragon() -> int:
	return _bestDragon["id"] if _bestDragon != null else FT.NONE


func getWorstDragon() -> int:
	return _worstDragon["id"] if _worstDragon != null else FT.NONE


func getDragonPrize(id: int) -> int:
	for fish in _fishes:
		if fish and fish["id"] == id:
			return fish["value"]
	return 1


func getFishIcon(fishType: int) -> Variant:
	match fishType:
		FT.METAL_DRAGON, FT.WOOD_DRAGON, FT.WATER_DRAGON, FT.FIRE_DRAGON, FT.EARTH_DRAGON:
			return {"frame": "Frame_red.png"}
	return null


func getDragonScale(fishId: int) -> float:
	if fishId == getBestDragon():
		return 1.0
	if fishId == getWorstDragon():
		return 0.7
	return 0.8


func getDragonBoardType(fishId: int) -> int:
	if fishId == getBestDragon():
		return BoardType.BIG
	if fishId == getWorstDragon():
		return BoardType.SMALL
	return BoardType.MEDIUM
