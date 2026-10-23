## Event31Data — ported from src/game/event/event31/data/Event31Data.js (+ Event31MapConfig.js, Event31MapFinalReward.js,
## Event31CellBuiltData.js, Event31Constants.js; Event31GrandPrizeData / Event31MilestoneData are EventGrandPrizeData /
## EventMilestoneData): bridge building — a mapSize x mapSize grid of built cells (1) on the selected island (map).
class_name Event31Data
extends EventRankingData

const CELL_STATE := {LOCK = 0, UNLOCKED = 1}  # Event31Constants.CellState

static var _instance: Event31Data = null

var _mapSize: int = 0
var _map: Array = []  # int[][] (1 = built)
var _mapsConfig: Array = []  # MapConfig[]
var _currentMapId: int = 0
var _currentFinishMapGiftGroup: int = 0
var _currentMapCells: Array = []  # CellBuiltData[]
var _grandPrize: EventGrandPrizeData = null
var _hasChosenMode := false
var _isRanking := false
var _hasReward := false
var _rewards: Array = []
var _minUserRanking: int = 0


static func getInstance() -> Event31Data:
	if _instance == null:
		_instance = Event31Data.new()
	return _instance


func _init() -> void:
	_reset()


func clearLogin() -> void:
	super()
	_reset()


func _reset() -> void:
	setEnabled(false)
	_mapSize = 0
	_map = []
	_mapsConfig = []
	_users = []
	_isRanking = false
	_hasReward = false
	_minUserRanking = 0
	_grandPrize = null
	_rankIndexCache = 0
	_currentMapId = 0
	_currentFinishMapGiftGroup = 0


func isAvailable() -> bool:
	return isEnabled() and (getTimeLeft() > 0 or isRanking())


func initMap(mapSize: int) -> void:
	_mapSize = mapSize
	clearMap()


func clearMap() -> void:
	_map = []
	for r in _mapSize:
		var row := []
		row.resize(_mapSize)
		row.fill(0)
		_map.append(row)
	_currentMapCells = []


func canChangeMap() -> bool:
	return true


func setCurrentMapId(id: int) -> void: _currentMapId = id
func getCurrentMapId() -> int: return _currentMapId
func setCurrentFinishMapGiftGroup(v: int) -> void: _currentFinishMapGiftGroup = v
func getCurrentFinishMapGiftGroup() -> int: return _currentFinishMapGiftGroup


## cells: CellBuiltData[]; reset = the full map (enter / change map), else the cells built this turn
func updateMapBuilt(cells: Array, reset: bool) -> void:
	if reset:
		clearMap()
		_currentMapCells = cells.duplicate()
	for cell in cells:
		var index: int = cell.getIndex()
		_map[index / _mapSize][index % _mapSize] = 1
		if not reset:
			addMapCell(cell)
	if not reset:
		_currentMapCells.sort_custom(func(a, b): return a.getIndex() < b.getIndex())


func addMapCell(cell: CellBuiltData) -> void:
	if not getCellBuiltDataByIndex(cell.getIndex()):
		_currentMapCells.append(cell)


func getCellBuiltDataByIndex(index: int) -> CellBuiltData:
	for c in _currentMapCells:
		if c.getIndex() == index:
			return c
	return null


func getCellBuiltData(row: int, col: int) -> CellBuiltData:
	return getCellBuiltDataByIndex(row * _mapSize + col)


func setMapData(map: Array) -> void: _map = map
func getMapData() -> Array: return _map
func setGrandPrize(gp: EventGrandPrizeData) -> void: _grandPrize = gp
func getGrandPrize() -> EventGrandPrizeData: return _grandPrize
func setMapsConfig(maps: Array) -> void: _mapsConfig = maps
func getMapsConfig() -> Array: return _mapsConfig


func getCurrentMapConfig() -> MapConfig:
	for m in _mapsConfig:
		if m.getId() == _currentMapId:
			return m
	return null


## the most expensive map the token can pay for
func getMaxMapCanPlay(token: float) -> MapConfig:
	for i in range(_mapsConfig.size() - 1, -1, -1):
		if _mapsConfig[i].getCost() <= token:
			return _mapsConfig[i]
	return null


func setHasChosenMode(b: bool) -> void: _hasChosenMode = b
func hasChosenMode() -> bool: return _hasChosenMode


func hasReddot() -> bool:
	if _isRanking:
		return _hasReward
	return _token >= getCurrentCost()


func earnToken(amount: float) -> void:
	super(amount)
	var popup = Event31Module.getInstance().getPopup()
	if popup:
		popup.setToken(_token)


func getCurrentCost() -> float:
	var m := getCurrentMapConfig()
	return m.getCost() if m else 1.0


func resetCells() -> void:
	clearMap()


func hasItem(id: int = 0) -> bool:
	var m := getCurrentMapConfig()
	return m.hasItem(id) if m else false


func setIsRanking(b: bool) -> void: _isRanking = b
func isRanking() -> bool: return _isRanking


func setUsersRanking(users: Array) -> void:
	_users = users
	_users.sort_custom(func(a, b): return b.compareTo(a) < 0)
	updateRankStatus()


func getUsersRanking() -> Array: return _users
func hasRanking() -> bool: return _users.size() > 0
func setRewardRanking(r: Array) -> void: _rewards = r
func getRewardRanking() -> Array: return _rewards
func setHasReward(b: bool) -> void: _hasReward = b
func hasReward() -> bool: return _hasReward
func setMinUserRanking(n: int) -> void: _minUserRanking = n
func getMinUserRanking() -> int: return _minUserRanking


func getRankKey() -> String:
	return "Event31_Ranking_Index_"


# ──────────────────────── Event31CellBuiltData ────────────────────────

class CellBuiltData extends RefCounted:
	var _index := 0
	var _gifts: Array = []  # EventGiftData[]

	func setIndex(i: int) -> void: _index = i
	func getIndex() -> int: return _index
	func setGifts(g: Array) -> void: _gifts = g
	func getGifts() -> Array: return _gifts

	## proto event31.CellBuilt {index, rewards}
	static func createFromProtoObject(o: Dictionary) -> CellBuiltData:
		var c := CellBuiltData.new()
		c.setIndex(int(o.get("index", 0)))
		c.setGifts(EventGiftData.readArrayProto(o.get("rewards", [])))
		return c


# ──────────────────────── Event31MapFinalReward ────────────────────────

class MapFinalReward extends RefCounted:
	var _groupId := 0
	var _gifts: Array = []

	func setGroupId(id: int) -> void: _groupId = id
	func getGroupId() -> int: return _groupId
	func setGifts(g: Array) -> void: _gifts = g
	func getGifts() -> Array: return _gifts

	func hasItem(id: int) -> bool:
		return getItem(id) != null

	func getItem(id: int):
		for g in _gifts:
			if g and g.getID() == id:
				return g
		return null

	## proto event31.Event31MapFinishRewardInfo {giftGroup, rewards}
	static func create(o: Dictionary) -> MapFinalReward:
		var r := MapFinalReward.new()
		r.setGroupId(int(o.get("giftGroup", 0)))
		r.setGifts(EventGiftData.readArrayProto(o.get("rewards", [])))
		return r


# ──────────────────────── Event31MapConfig ────────────────────────

class MapConfig extends RefCounted:
	var _id := 0
	var _index := 0
	var _cost: float = 0
	var _bonusRate: float = 0
	var _finalRewards: Array = []  # MapFinalReward[]
	var _cellGifts: Array = []  # EventGiftData[]
	var _bgImg := ""
	var _bgImg2 := ""
	var _titleImg := ""
	var _tileImg := ""
	var _bridgeImg := ""
	var _mapImg := ""
	var _nameKey := ""
	var _mapImgChest := {}

	func setIndex(index: int) -> void:
		_index = index
		_bgImg = "e31_BG_%d.png" % index
		_bgImg2 = "e31_BG_%d2.png" % index
		_titleImg = "e31_island_name_%d.png" % index
		_tileImg = "e31_island_%d.png" % index
		_bridgeImg = "e31_bridge_%d.png" % index
		_mapImg = "e31_btn_map_%d.png" % index
		_nameKey = "txt_event31_map_%d" % index
		_mapImgChest["%d_%d" % [ItemConstants.ITEM_ID.GOLD, index]] = "e31_chest_gold_%d.png" % index
		_mapImgChest["%d_%d" % [ItemConstants.ITEM_ID.GEM, index]] = "e31_chest_gem_%d.png" % index
		_mapImgChest["%d_%d" % [ItemConstants.ITEM_ID.MEDAL, index]] = "e31_chest_shell_%d.png" % index

	func getBgImg() -> String: return _bgImg
	func getBgImg2() -> String: return _bgImg2
	func getImgTile() -> String: return _tileImg
	func getImgBridge() -> String: return _bridgeImg
	func getImgMap() -> String: return _mapImg
	func getNameKey() -> String: return _nameKey

	func getImgChest(itemID: int) -> String:
		return _mapImgChest.get("%d_%d" % [itemID, _index], "")

	func setId(id: int) -> void: _id = id
	func getId() -> int: return _id
	func setCost(c: float) -> void: _cost = c
	func getCost() -> float: return _cost
	func setBonusRate(r: float) -> void: _bonusRate = r
	func getBonusRate() -> float: return _bonusRate
	func setFinalRewards(g: Array) -> void: _finalRewards = g
	func getFinalRewards() -> Array: return _finalRewards
	func setCellGifts(g: Array) -> void: _cellGifts = g
	func getCellGifts() -> Array: return _cellGifts

	func getSelectedFinalRewards() -> MapFinalReward:
		var selectedID := Event31Data.getInstance().getCurrentFinishMapGiftGroup()
		for r in _finalRewards:
			if r.getGroupId() == selectedID:
				return r
		return null

	func hasItem(id: int) -> bool:
		for r in _finalRewards:
			if r.hasItem(id):
				return true
		return false

	## proto event31.Event31MapConfig {mapId, tokenToPlay, bonusRate, cellRewards, finishRewardGroups}
	static func create(config: Dictionary, index: int) -> MapConfig:
		var m := MapConfig.new()
		m.setIndex(index)
		m.setId(int(config.get("mapId", 0)))
		m.setCost(float(config.get("tokenToPlay", 0)))
		m.setBonusRate(float(config.get("bonusRate", 0)))
		m.setCellGifts(EventGiftData.readArrayProto(config.get("cellRewards", [])))
		var finals := []
		for g in config.get("finishRewardGroups", []):
			finals.append(MapFinalReward.create(g))
		m.setFinalRewards(finals)
		return m
