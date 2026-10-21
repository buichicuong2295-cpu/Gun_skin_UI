## EndlessBossShopData — ported from src/game/endless-boss/data/shop/EndlessBossShopData.js
## (+ EndlessBossShopPackData.js as the inner class ShopPack) Flame shop: gear packs, skin packs, gem packs (energy).
class_name EndlessBossShopData
extends RefCounted

var _inventory = null  # EndlessBossInventoryData
var _gearShopPacks: Array = []
var _skinShopPacks: Array = []
var _useGemPacks: Array = []
var _mainShopPacks: Array = []
var _allShopPacks: Array = []


func _init(inventory = null) -> void:
	_inventory = inventory


## endless_boss.Shop
func parseProtoShop(protoShop: Dictionary) -> void:
	_gearShopPacks = protoShop.gearPacks.map(func(p): return ShopPack.create(p, _inventory))
	_skinShopPacks = protoShop.skinPacks.map(func(p): return ShopPack.create(p, _inventory))
	_useGemPacks = protoShop.useGemPacks.map(func(p): return ShopPack.create(p, _inventory))
	_mainShopPacks = _gearShopPacks + _skinShopPacks
	_allShopPacks = _gearShopPacks + _skinShopPacks + _useGemPacks


func getMainShopPacks() -> Array: return _mainShopPacks


func isMainShopPack(packID: int) -> bool:
	return _mainShopPacks.any(func(p): return p.getPackID() == packID)


func getGearShopPacks() -> Array:
	_sortPacks(_gearShopPacks)
	return _gearShopPacks.filter(func(p): return p.checkFilter())


func getSkinShopPacks() -> Array:
	_sortPacks(_skinShopPacks)
	return _skinShopPacks.filter(func(p): return p.checkFilter())


## JS Array.sort with compare(): stable, -1 when a is before b
static func _sortPacks(packs: Array) -> void:
	var indexed := []
	for i in packs.size():
		indexed.append([packs[i], i])
	indexed.sort_custom(func(x, y):
		var c: int = x[0].compare(y[0])
		return c < 0 if c != 0 else x[1] < y[1])
	for i in indexed.size():
		packs[i] = indexed[i][0]


func getShopPack(packID: int) -> ShopPack:
	for p in _allShopPacks:
		if p.getPackID() == packID:
			return p
	return null


func getBuyEnergyPack() -> ShopPack:
	for p in _useGemPacks:
		if p.getItemID() == ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY:
			return p
	return null


func isBuyEnergyPack(packID: int) -> bool:
	var energyPack := getBuyEnergyPack()
	return energyPack != null and energyPack.getPackID() == packID


func canBuyEnergy() -> bool:
	var energyPack := getBuyEnergyPack()
	return energyPack != null and energyPack.getRemainBuyCount() > 0


func increaseTodayBuyCount(packID: int, amount: int) -> void:
	var pack := getShopPack(packID)
	if pack:
		pack.increaseTodayBuyCount(amount)


func hasSkinID(skinID: int) -> bool:
	return getSkinShopPacks().any(func(p): return p.getItemID() == skinID)


func hasRedDot() -> bool:
	return getMainShopPacks().any(func(p): return p.isNewUnlock())


func hasGearRedDot() -> bool:
	return getGearShopPacks().any(func(p): return p.isNewUnlock())


func hasSkinRedDot() -> bool:
	return getSkinShopPacks().any(func(p): return p.isNewUnlock())


func updateCacheFinishedScenario() -> void:
	for p in getMainShopPacks():
		p.updateCacheFinishedScenario()


## EndlessBossShopPackData: endless_boss.ShopPack (cost grows with today's buys)
class ShopPack extends RefCounted:
	var _serverConfig: Dictionary
	var _inventory = null
	var _itemData: ItemGiftData = null
	var _costItemID := 0
	var _todayBuyCount := 0
	var _cacheFinishedScenario := 0

	static func create(serverConfig: Dictionary, inventory) -> ShopPack:
		var p := ShopPack.new()
		p._serverConfig = serverConfig
		p._inventory = inventory
		p._itemData = ItemGiftData.create(serverConfig.itemID, serverConfig.itemAmount)
		p._costItemID = serverConfig.costItemID
		p._todayBuyCount = serverConfig.todayBuyCount
		p._cacheFinishedScenario = EndlessBossManager.getInstance().getFinishedScenarioID()
		EndlessBossUtils.sortBuffs(serverConfig.maxBuffs)
		return p

	func getMaxBuffs() -> Array: return _serverConfig.maxBuffs
	func getPackID() -> int: return _serverConfig.packID
	func getItemData() -> ItemGiftData: return _itemData
	func getItemID() -> int: return _itemData.getID() if _itemData else -1
	func getItemAmount() -> float: return _itemData.getAmount() if _itemData else 0.0
	func getFlameCost() -> float: return getCost()
	func getCostItemID() -> int: return _costItemID

	func getCost() -> float:
		var costs: Array = _serverConfig.costs
		if costs.is_empty():
			return 0
		return float(costs[mini(_todayBuyCount, costs.size() - 1)])

	func getUnlockAfterScenario() -> int: return _serverConfig.unlockAfterScenario
	func getLimitPerDay() -> int: return _serverConfig.limitPerDay
	func increaseTodayBuyCount(amount: int) -> void: _todayBuyCount += amount
	func getTodayBuyCount() -> int: return _todayBuyCount
	func getRemainBuyCount() -> int: return maxi(0, getLimitPerDay() - getTodayBuyCount())

	func isNewUnlock() -> bool:
		return not isUnlockByScenario(_cacheFinishedScenario) and isUnlockByScenario()

	func isUnlockByScenario(finishedScenario: int = -1) -> bool:
		if finishedScenario < 0:
			finishedScenario = EndlessBossManager.getInstance().getFinishedScenarioID()
		return finishedScenario >= getUnlockAfterScenario()

	func updateCacheFinishedScenario() -> void:
		_cacheFinishedScenario = EndlessBossManager.getInstance().getFinishedScenarioID()

	func isEternalItem() -> bool:
		return EndlessBossUtils.isEternalConfig(ItemsManager.getInstance().getItemConfig(getItemID()))

	func isBlindBoxPiece() -> bool:
		return EndlessBossUtils.isBlindBoxPieceConfig(ItemsManager.getInstance().getItemConfig(getItemID()))

	func compare(other: ShopPack) -> int:
		if isBefore(other):
			return -1
		if other.isBefore(self):
			return 1
		return 0

	## an owned eternal item (skin) is not shown any more
	func checkFilter() -> bool:
		return not (isEternalItem() and ItemsManager.getInstance().hasItem(getItemID()))

	## skins first, then blind box pieces, then unlocked, then with buys left
	func isBefore(other: ShopPack) -> bool:
		if isEternalItem() and not other.isEternalItem():
			return true
		if isBlindBoxPiece() and not other.isBlindBoxPiece():
			return true
		if isUnlockByScenario() and not other.isUnlockByScenario():
			return true
		if getRemainBuyCount() > 0 and other.getRemainBuyCount() < 1:
			return true
		return false
