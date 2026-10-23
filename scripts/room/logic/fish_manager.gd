## FishManager — ported subset of src/game/room/logic/fish/FishManager.js
## Wave clock (currentTime, seconds since wave start) + pending fish (tempFishList) + live fish list.
## Fish due to appear are handed to `fish_due` (RoomModule.addFishToWave in JS).
class_name FishManager
extends RefCounted

signal fish_due(fish_data: Dictionary)

var currentTime: float = 0.0
var tempFishList: Array = []
var liveFish: Array[Fish] = []


## createNewFishByType(type): the fish class of the type (fishTypePool.get makes one when its pool is empty)
static func createNewFishByType(fishType: int) -> Fish:
	var fish: Fish
	match fishType:
		RoomConstants.FishType.MEGALOT:
			fish = Megalot.new()
		RoomConstants.FishType.THUNDER_CAT:
			fish = ThunderCat.new()
		RoomConstants.FishType.LION:
			fish = Lion.new()
		_:
			fish = Fish.new()
	fish.type = fishType
	return fish


func addFishDataToTemp(fish_data: Dictionary) -> void:
	tempFishList.append(fish_data)


func removeAllTempFishNewWave() -> void:
	tempFishList.clear()


func startCountTime(current_time: float) -> void:
	currentTime = current_time if current_time > 0 else 0.0
	tempFishList.clear()


func updateCurrentTime(dt: float) -> void:
	currentTime += dt
	var i := tempFishList.size() - 1
	while i >= 0:
		if tempFishList[i]["appearSecond"] <= currentTime:
			var fd: Dictionary = tempFishList[i]
			tempFishList.remove_at(i)
			fish_due.emit(fd)
		i -= 1


func addToLiveFish(fish: Fish) -> void:
	liveFish.append(fish)


func getFishByHordeId(horde_id: int) -> Fish:
	for f in liveFish:
		if f.hordeId == horde_id:
			return f
	return null


## getListFishIdForShock: the living fish without an anti-shock shield
## getAliveFish(type): the first live fish of a type (on its path, not caught)
func getAliveFish(fishType: int) -> Fish:
	for f in liveFish:
		if is_instance_valid(f) and f.type == fishType and f.isAlive() and not f.isDead:
			return f
	return null


func getListFishIdForShock() -> Array:
	return liveFish.filter(func(f): return f.isLiving() and not f.isAntiShock()).map(func(f): return f.hordeId)


func removeFish(fish: Fish) -> void:
	liveFish.erase(fish)


## resetAllLiveFishToNewGame: on a new wave every live fish is removed
func resetAllLiveFishToNewGame() -> Array[Fish]:
	var old := liveFish.duplicate()
	liveFish.clear()
	return old


## FishManager.initListValue: auto-aim priority (most wanted first)
static var listPri: Array = []


static func initListValue() -> void:
	var T := RoomConstants.FishType
	listPri = [T.LION, T.MINI_JACKPOT, T.DRAGON, T.METAL_DRAGON, T.WOOD_DRAGON, T.WATER_DRAGON, T.FIRE_DRAGON,
		T.EARTH_DRAGON, T.KING_DRAGON, T.MEGALOT, T.THUNDER_CAT, T.GOLDEN_CARP, T.WHEEL_BOSS, T.PEGASUS_DIVINE,
		T.PEGASUS_SKY, T.PEGASUS_WHITE, T.FISH_CATHANTAI, T.ELECTRIC_EEL, T.PIRANHA, T.OCTOPUS_MERMAID,
		T.DRAGON_MERMAID, T.FISH_TIENCAVANG, T.MERMAID_UNICORN, T.FISH_COC, T.FISH_GA, T.FISH_FOX, T.FESTIVAL_FISH,
		T.SEA_DOG, T.FISH_CADENPIN, T.UNICORN_DRAGON, T.WHALE, T.SHARK_MERMAID, T.FISH_TIENCAHOCSINH, T.UNICORN_FAIRY,
		T.BUSINESS_MERMAID, T.SAILOR_MERMAID, T.FISH_TIENCAHONG, T.UNICORN_BUTTERFLY, T.SEA_HORSE, T.HORSE_MOUNTAIN,
		T.FISH_TIENCADO, T.THUNDER_CAT, T.LIGHT_DRAGON, T.DARK_DRAGON, T.SWORDFISH, T.HORSE_FIRE, T.FISH_CADUOI,
		T.JELLY_FISH, T.HORSE_EARTH, T.FISH_CAXANHTENLUA, T.IRON_DRAGON, T.GREEN_DRAGON, T.FAIRY_DRAGON, T.KOI_FISH,
		T.HORSE_PURPLE, T.HORSE_BROWN, T.HORSE_GREEN, T.FISH_STARFISH, T.FISH_RUA, T.FISH_CAXANHDAI, T.FISH_CADENLONG,
		T.GOLDFISH, T.HERMIT_CRAB, T.RED_DRAGON, T.BLUE_DRAGON, T.BROWN_DRAGON, T.FISH_CACHIM, T.FISH_CABACHTUOC,
		T.FISH_CAXANH, T.OTTER, T.GUPPY, T.AXOLOTL, T.FISH_NEMO]


## getFishTarget(rect, ids, ignoreJackpot): the first live fish on the table, by ids then the priority list
func getFishTarget(rect: Rect2, ids: Array = [], ignoreJackpot: bool = true, inFreeze: bool = false) -> Fish:
	if listPri.is_empty():
		initListValue()
	for t in ids + listPri:
		if t == RoomConstants.FishType.JACKPOT and ignoreJackpot:
			return null
		for f in liveFish:
			if f and f.type == t and f.isValid(rect) and f.canTarget(inFreeze):
				return f
	return null


func getFishPriorityValue(t: int) -> int:
	if listPri.is_empty():
		initListValue()
	return listPri.find(t)


func getFishOnTable(rect: Rect2) -> Array:
	return liveFish.filter(func(f): return f and f.isValid(rect))


## getListFishForBomb: the horde ids of the living fish without an anti-bomb shield
func getListFishForBomb() -> Array:
	return liveFish.filter(func(f): return f and f.isLiving() and not f.isAntiBomb()).map(func(f): return f.hordeId)


func getAllAliveAntiBombFishes() -> Array:
	return liveFish.filter(func(f): return f.isLiving() and f.isAntiBomb())


func getAllAliveAntiShockFishes() -> Array:
	return liveFish.filter(func(f): return f.isLiving() and f.isAntiShock())
