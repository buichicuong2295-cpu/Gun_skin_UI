## InventoryManager — ported from src/game/inventory/InventoryManager.js: the fish types of the aquarium tab
## (fish_skin_config.json -> FishSkinConfig), their skins (FISH_SKIN item configs), the items received this session
## ("new" tags) and the blind box show / new skin ids.
## TODO(GĐ3): addNewItem callers (JS: LobbyModule / ItemsManager when an item is received) are not ported yet, so no
##            item is "new" for now.
class_name InventoryManager
extends RefCounted

const FT := RoomConstants.FishType

static var _instance: InventoryManager = null

var _fishSkinsConfig: Array = []  # FishSkinConfig
var _listNewItemId: Array = []  # [{id, time}]
var _lastFishSkinNew := 0  # ItemConstants.ITEM_ID.NONE
var _showSkinIds: Array = []
var _newSkinIds: Array = []


static func getInstance() -> InventoryManager:
	if _instance == null:
		_instance = InventoryManager.new()
	return _instance


func _init() -> void:
	_loadData()


func reset() -> void:
	_lastFishSkinNew = 0
	_listNewItemId = []
	_showSkinIds = []
	_newSkinIds = []


func resetNew() -> void:
	_lastFishSkinNew = 0
	_listNewItemId = []
	for fishConfig in _fishSkinsConfig:
		if fishConfig:
			fishConfig.setNew(-1)


func _loadData() -> void:
	_listNewItemId = []
	_loadFishSkinConfig()


func _loadFishSkinConfig() -> void:
	var f := FileAccess.open(Res.FishSkinConfigFile, FileAccess.READ)
	if f:
		genFishSkinConfig(JSON.parse_string(f.get_as_text()))


func genFishSkinConfig(data) -> void:
	if not (data is Array):
		return
	_fishSkinsConfig = []
	for config in data:
		var fishConfig := FishSkinConfig.new()
		fishConfig.setValue(float(config.get("value", 0)))
		fishConfig.setFishType(int(config.get("fishType", 0)))
		_fishSkinsConfig.append(fishConfig)


func getListFishConfig() -> Array:
	return _fishSkinsConfig


func getListFishType() -> Array:
	var array := []
	for config in _fishSkinsConfig:
		if config:
			array.append(config.getFishType())
	return array


func getFishSkinsWithType(fishType: int) -> Array:
	var skins := []
	for item in ItemsManager.getInstance().getItemsConfigByCategories([ItemConstants.CATEGORY.FISH_SKIN]):
		if item and item.getFishType() == fishType:
			skins.append(item.getId())
	return skins


func getFishSkinConfig(fishType: int) -> FishSkinConfig:
	for config in _fishSkinsConfig:
		if config.getFishType() == fishType:
			return config
	return null


func getSkinDefaultWithType(fishType: int) -> int:
	for item in ItemsManager.getInstance().getItemsConfigByCategories([ItemConstants.CATEGORY.FISH_SKIN]):
		if item and item.isSkinDefault() and item.getFishType() == fishType:
			return item.getId()
	return 0


func resetFishSkin() -> void:
	for config in _fishSkinsConfig:
		if config:
			config.resetSkin()


func processStateNewFishSkin() -> void:
	for e in _listNewItemId:
		var itemId: int = e["id"]
		var itemConfig := ItemsManager.getInstance().getItemConfig(itemId)
		var fishType: int = itemConfig.getFishType() if itemConfig and itemConfig.getCategory() == ItemConstants.CATEGORY.FISH_SKIN else FT.NONE
		var fishConfig := getFishSkinConfig(fishType)
		if fishConfig:
			fishConfig.setNew(e["time"])


## background first, then new, owned skins, total skins, value (descending); ties keep the config order (the JS
## comparator's "return 1" under V8's stable insertion sort)
func sortFish() -> void:
	ItemsManager._stableSort(_fishSkinsConfig, func(item1: FishSkinConfig, item2: FishSkinConfig):
		# lv0: background always first
		if item2.getFishType() != item1.getFishType():
			if item1.getFishType() == FT.BACKGROUND:
				return -1
			if item2.getFishType() == FT.BACKGROUND:
				return 1
		# lv1: sort by new
		if item2.isNew() != item1.isNew():
			return int(item2.isNew()) - int(item1.isNew())
		# lv2: sort by amount skin available
		if item2.getAmountSkinAvailable() != item1.getAmountSkinAvailable():
			return item2.getAmountSkinAvailable() - item1.getAmountSkinAvailable()
		# lv3: sort by total skin
		if item2.getListSkin().size() != item1.getListSkin().size():
			return item2.getListSkin().size() - item1.getListSkin().size()
		# lv4: sort by value
		if item2.getValue() != item1.getValue():
			return item2.getValue() - item1.getValue()
		# lv5: sort by config
		return 0)


func addNewItem(itemId: int) -> void:
	_listNewItemId.append({"id": itemId, "time": Time.get_unix_time_from_system()})
	if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.FISH_SKIN):
		_lastFishSkinNew = itemId


func getLastFishSkinNew() -> int:
	return _lastFishSkinNew


## the time the item was received this session, 0 = not new
func isNewItem(id: int) -> float:
	for e in _listNewItemId:
		if e["id"] == id:
			return e["time"]
	return 0


func setShowSkinIds(skinIds: Array) -> void: _showSkinIds = skinIds
func getShowSkinIds() -> Array: return _showSkinIds
func setNewSkinIds(skinIds: Array) -> void: _newSkinIds = skinIds
func getNewSkinIds() -> Array: return _newSkinIds


func isNewSkin(id: int) -> bool:
	return _newSkinIds.has(id)
