## ItemsManager — ported core of src/game/item/ItemsManager.js: item configs (items_config.json) + the inventory.
## TODO(GĐ3): blind box / card chest auto-open, buff map per fish, near-expired items, guild medal, exchange
class_name ItemsManager
extends RefCounted

const ID := ItemConstants.ITEM_ID

static var _inst: ItemsManager = null

var _configs: Dictionary = {}  # id -> ItemConfigData
var _inventoryItems: Dictionary = {}  # id -> ItemData (insertion order kept like Map)


static func getInstance() -> ItemsManager:
	if _inst == null:
		_inst = ItemsManager.new()
		_inst.init(_loadJson(ItemUtils.ITEMS_CONFIG))
	return _inst


static func _loadJson(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	return d if d is Dictionary else {}


func init(json: Dictionary) -> void:
	for config in json.get("items", []):
		var itemId := int(config["id"])
		_configs[itemId] = ItemConfigData.create(itemId, config)
	initDefaultItemsInventory()


func clear() -> void:
	_inventoryItems.clear()
	initDefaultItemsInventory()


## every consumable / equipable item (and the interact items) starts at 0
func initDefaultItemsInventory() -> void:
	for c in getItemsConfigByGroups([ItemConstants.GROUP.CONSUMABLE, ItemConstants.GROUP.EQUIPABLE]):
		_inventoryItems[c.getId()] = ItemData.create(c.getId(), 0, -1)
	for id in [ID.HEART, ID.RING, ID.LIXI]:
		_inventoryItems[id] = ItemData.create(id, 0, -1)


func getItemConfig(id: int) -> ItemConfigData:
	return _configs.get(id)


func getItemCategory(id: int) -> String:
	var c := getItemConfig(id)
	return c.getCategory() if c else ""


func getItemsConfigByGroups(groups: Array) -> Array:
	return _configs.values().filter(func(c): return groups.has(c.getGroup()))


func getItemsConfigByCategories(categories: Array) -> Array:
	return _configs.values().filter(func(c): return categories.has(c.getCategory()))


## TODO(GĐ3): blind box pieces exchange / blind box open / card chest queue before storing
func addItemInventory(id: int, data: ItemData, silent: bool = false) -> void:
	_inventoryItems[id] = data
	if not silent and data:
		_dispatchInventoryUpdated(id, _getInventoryAmountDelta(data.getAmount(), data.getExp()), data.getExp())


func addItemInventoryAmount(id: int, amount: float = 0, exp: float = -1, silent: bool = false) -> void:
	var amountDelta := _getInventoryAmountDelta(amount, exp)
	var item := getItemInventory(id)
	if item == null:
		item = ItemData.create(id, amount, exp)
		addItemInventory(id, item, true)
	elif exp > 0:
		item.setExp(item.getExp() + exp)
		item.setAmount(1)
	else:
		item.setAmount(item.getAmount() + amount)
	if not silent and (amountDelta != 0 or exp > 0):
		_dispatchInventoryUpdated(id, amountDelta, exp)


func _getInventoryAmountDelta(amount: float, exp: float) -> float:
	if amount > 0:
		return amount
	if amount == 0 and exp > 0:
		return 1
	return amount


func _dispatchInventoryUpdated(id: int, amountDelta: float, exp: float) -> void:
	EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UPDATED, id)
	EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_ITEM_UPDATED,
		{"itemId": id, "amountDelta": amountDelta, "exp": exp, "itemData": getItemInventory(id)})


func getItemInventory(id: int) -> ItemData:
	return _inventoryItems.get(id)


## getItemsInventoryByCategory(category, checkAvailable, sort): JS sorts by exp (no-op comparator) then by amount desc
func getItemsInventoryByCategory(category: String, checkAvailable: bool, sort: bool = true) -> Array:
	var arr := []
	for itemId in _inventoryItems:
		var d: ItemData = _inventoryItems[itemId]
		var config := getItemConfig(itemId)
		var ok := (d.getAmount() > 0 or d.getExp() > 0) if checkAvailable else true
		if config and config.getCategory() == category and ok:
			arr.append(d)
	if sort:
		_stableSort(arr, func(a: ItemData, b: ItemData): return b.getAmount() - a.getAmount())
	return arr


## Array.sort with a JS comparator (stable, like V8's TimSort)
static func _stableSort(arr: Array, cmp: Callable) -> void:
	for i in range(1, arr.size()):
		var v = arr[i]
		var j := i - 1
		while j >= 0 and cmp.call(arr[j], v) > 0:
			arr[j + 1] = arr[j]
			j -= 1
		arr[j + 1] = v


func getItemAmount(id: int) -> float:
	var item := getItemInventory(id)
	return item.getAmount() if item else 0.0


func hasItem(id: int) -> bool:
	var item := getItemInventory(id)
	return item != null and item.isAvailable()


func checkItemGroup(id: int, group: String) -> bool:
	var c := getItemConfig(id)
	return c != null and c.getGroup() == group


func checkItemCategory(id: int, category: String) -> bool:
	var c := getItemConfig(id)
	return c != null and c.getCategory() == category


func checkFreemodeBuffItem(id: int) -> bool:
	return id in [ID.BUFF_25, ID.BUFF_50, ID.BUFF_100, ID.SPEED_UP]


func checkFreemodeBuffGoldItem(id: int) -> bool:
	return id in [ID.BUFF_25, ID.BUFF_50, ID.BUFF_100]
