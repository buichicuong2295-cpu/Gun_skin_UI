## ItemsManager — ported core of src/game/item/ItemsManager.js: item configs (items_config.json) + the inventory.
## Blind boxes (exchange, auto-open, quick open) live in BlindBoxManager. TODO(GĐ4): card chest auto-open (card
## collection not ported), guild medal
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


## TODO(GĐ4): the card chest queue before storing (CardCollectionManager.enqueueOpenChest, not ported)
func addItemInventory(id: int, data: ItemData, silent: bool = false) -> void:
	# a blind box gun piece completes an exchange / a gun or wings box opens at once (BlindBoxManager): nothing kept
	if data and BlindBoxManager.getInstance().interceptAddItem(id, data.getAmount()):
		return
	_inventoryItems[id] = data
	if not silent and data:
		_dispatchInventoryUpdated(id, _getInventoryAmountDelta(data.getAmount(), data.getExp()), data.getExp())


func addItemInventoryAmount(id: int, amount: float = 0, exp: float = -1, silent: bool = false) -> void:
	var amountDelta := _getInventoryAmountDelta(amount, exp)
	var item := getItemInventory(id)
	# blind box: the gun pieces pass the total after adding, the boxes the amount received
	var bb := BlindBoxManager.getInstance()
	var total := amount + (item.getAmount() if item and bb.getBlindBoxExchangeItem(id) != null else 0.0)
	if bb.interceptAddItem(id, total if checkItemCategory(id, ItemConstants.CATEGORY.BB_GUN_PIECE) else amount):
		return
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


## hasNewItem(simpleItems, expiredItems): an item not owned yet, more of it, or a longer time left
func hasNewItem(itemList: Array, expiredList: Array) -> bool:
	for newItem in itemList:
		if newItem:
			var item := getItemInventory(newItem["itemId"])
			if item == null or item.getAmount() < float(newItem.get("quantity", 0)):
				return true
	var now := SystemModule.getInstance().getTimeServer() / 1000.0
	for newItem in expiredList:
		if newItem:
			var item := getItemInventory(newItem["itemId"])
			if item == null:
				return true
			if item.getExp() < float(newItem.get("expiredSec", 0)) - now:
				return true
	return false


## getItemFromFeature(id): where more of the item can be found (medal shop, VIP, quest, events), NONE when nowhere
## TODO(GĐ4): GUILD_QUEST (offer coupons, guild)
func getItemFromFeature(id: int) -> int:
	var FF := ItemConstants.FROM_FEATURE
	if MedalShopData.getInstance().hasItemId(id):
		return FF.SHOP
	var vipData := VipData.getInstance()
	if vipData.isAvailable() and (vipData.hasItem(id) or id == ItemConstants.ITEM_ID.VIP_COUPON):
		return FF.VIP
	if QuestModuleData.getInstance().hasReward(id):
		return FF.QUEST
	var e01 := AccumulatePayModule.getInstance()
	if e01.haveAccumulate() and e01.hasItem(id):
		return FF.EVENT_01
	var e15 := Event15Data.getInstance()
	if e15.isAvailable() and e15.hasItem(id):
		return FF.EVENT_15
	var e16 := Event16Manager.getInstance().getData()
	if e16.isAvailable() and e16.hasItem(id):
		return FF.EVENT_16
	var e27 := Event27Manager.getInstance().getData()
	if e27.isAvailable() and e27.hasItem(id):
		return FF.EVENT_27
	var e28 := Event28Manager.getInstance().getData()
	if e28.isAvailable() and e28.hasItem(id):
		return FF.EVENT_28
	var prophecyData := ProphecyManager.getInstance().getData()
	if prophecyData.isAvailable() and prophecyData.hasItem(id):
		return FF.PROPHECY
	return FF.NONE


## ItemsManager.getFindMoreFunc(fromFeature, itemId): what "find more" opens for the item (invalid when nothing)
static func getFindMoreFunc(fromFeature: int, itemId: int) -> Callable:
	var FF := ItemConstants.FROM_FEATURE
	match fromFeature:
		FF.QUEST:
			return func(): QuestModule.getInstance().showQuestLayer()
		FF.EVENT_01:
			return func(): AccumulatePayModule.getInstance().checkAndShowEvt01Popup()
		FF.EVENT_15:
			return func(): Event15Manager.getInstance().showPopupWithShopInfo()
		FF.EVENT_16:
			return func(): Event16Manager.getInstance().showEventLayer()
		FF.EVENT_27:
			return func(): Event27Manager.getInstance().getNetwork().sendEnterRequest()
		FF.EVENT_28:
			return func(): Event28Manager.getInstance().getNetwork().sendEnterRequest()
		FF.SHOP:
			return func():
				MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_INVENTORY)
				MedalShopModule.getInstance().showMedalShop(itemId)
		FF.WHEEL:
			return func(): WheelNetworkHandler.getInstance().sendWheelEnterRequest()
		FF.PROPHECY:
			return func(): ProphecyManager.getInstance().showView()
		FF.VIP:
			return func(): VipManager.getInstance().showPopup(VipUtils.getVipTypeMapWithAvatarHud(itemId))
	return Callable()


## getNearExpiredItems(maxRemainSeconds): items with a time left in (0, max] that can be found again
func getNearExpiredItems(maxRemainSeconds: float) -> Array:
	var res := []
	if maxRemainSeconds <= 0:
		return res
	for itemId in _inventoryItems:
		var d: ItemData = _inventoryItems[itemId]
		if d.getExp() > 0 and d.getExp() <= maxRemainSeconds:
			res.append(d)
	return filterItemNotAvailable(res)


func filterItemNotAvailable(items: Array) -> Array:
	var ids := filterItemIdNotAvailable(items.map(func(it): return it.getId()))
	return items.filter(func(it): return ids.has(it.getId()))


## filterItemIdNotAvailable(itemIds): only the ids some feature still gives
func filterItemIdNotAvailable(itemIds: Array) -> Array:
	return itemIds.filter(func(id): return getItemFromFeature(id) != ItemConstants.FROM_FEATURE.NONE)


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


## getAffectedBuffForFishId(fishId): the buff item whose effect2New lists the fish (ITEM_CONSTANT_INFO buff items),
## BUFF_DRAGON_PRIZE counted as BUFF_DRAGON_PRIZE2; 0 = none
var _mapFishIdBuffId: Dictionary = {}


func getAffectedBuffForFishId(fishId: int) -> int:
	if _mapFishIdBuffId.is_empty():
		var buffs := LobbyModule.getInstance().getBuffItemMap()
		for id in buffs:
			var fishIds: Array = buffs[id].get("effect2New", [])
			if fishIds.is_empty() or not fishIds[0]:
				continue
			var buffId := int(id)
			if buffId == ItemConstants.ITEM_ID.BUFF_DRAGON_PRIZE:
				buffId = ItemConstants.ITEM_ID.BUFF_DRAGON_PRIZE2
			for f in fishIds:
				_mapFishIdBuffId[int(f)] = buffId
	return _mapFishIdBuffId.get(fishId, 0)


## getItemsBuffWithAttributeType(type): the sum of that attribute over the owned items (first match per item)
## the skins that have a secret skin (ITEMS_ACTION_CONSTANT)
var _skinHasSecretIds: Array = []


func setSkinHasSecretIds(ids: Array) -> void:
	_skinHasSecretIds = ids


func getSkinHasSecretIds() -> Array:
	return _skinHasSecretIds


## getItemsBuffWithAttributeType, worked out again at most every BUFF_CACHE_MSEC: the shoot animation of every seat
## asks it on every shot (the whole inventory walked: ~0.5 ms a shot on a Galaxy A10 with a full bag)
const BUFF_CACHE_MSEC := 1000
var _buffCache: Dictionary = {}  # attribute type -> [value, msec]


func getItemsBuffWithAttributeTypeCached(type: int) -> float:
	var now := Time.get_ticks_msec()
	var e: Array = _buffCache.get(type, [])
	if e.is_empty() or now - int(e[1]) > BUFF_CACHE_MSEC:
		e = [getItemsBuffWithAttributeType(type), now]
		_buffCache[type] = e
	return e[0]


func getItemsBuffWithAttributeType(type: int) -> float:
	var value := 0.0
	for itemId in _inventoryItems:
		var d: ItemData = _inventoryItems[itemId]
		var config := getItemConfig(itemId)
		if config == null or not d.isAvailable():
			continue
		for att in config.getAttributes():
			if int(att.get("type", -1)) == type:
				value += float(att.get("value", 0))
				break
	return value



## getBuffItemsForCurrentMap: my buff items, without the fish buffs whose fish are not on the active map
## (the pegasus counts on every map once PEGASUS_ID / PEGASUS_MAP_ID are set)
func getBuffItemsForCurrentMap() -> Array:
	var buffItems := getItemsInventoryByCategory(ItemConstants.CATEGORY.BUFF_ITEM, true)
	var mapData = MapSagaModule.getInstance().getActiveMapData()
	var fishIds: Array = mapData.getFishes().duplicate() if mapData else []
	var data: Dictionary = LobbyModule.getInstance()._data
	if int(data.get("PEGASUS_ID", 0)) > 0 and int(data.get("PEGASUS_MAP_ID", 0)) > 0:
		fishIds.append(int(data["PEGASUS_ID"]))
	var buffs := LobbyModule.getInstance().getBuffItemMap()
	return buffItems.filter(func(d: ItemData):
		var b: Dictionary = buffs.get(d.getId(), {})
		var affected: Array = b.get("effect2New", [])
		if affected.is_empty() or not affected[0]:
			return true  # the buff does not depend on a fish
		for f in affected:
			if fishIds.has(int(f)):
				return true
		return false)
