## EndlessBossPaymentData — ported from src/game/endless-boss/data/payment/EndlessBossPaymentData.js
## "Chế tạo" (forge) purchases: daily charge / gem use limits, purchase packs, random item pools, chest rates, bought
## packs (red dot), chosen resource / gear type.
## The pay channels / packs: its own SHOP_ENDLESS_BOSS shop data (ShopModule routes that shop info here).
class_name EndlessBossPaymentData
extends RefCounted

var _limitPerDay := 0
var _todayCnt := 0
var _gemUseCount := 0
var _gemUseLimit := 0
var _currencyIds: Array = []
## pack id -> endless_boss.PurchasePack (+ "index")
var _purchasePacks := {}
## pack id -> count
var _paidPackIdMap := {}
## random item id -> goal item ids
var _randomItemIdMap := {}
## chest id -> RandomRatePack[]
var _chestItemIdMap := {}
var _defaultPackID := 0
var _currencyId := 0
var _shopData: ShopModuleData = ShopModuleData.new()
var _gearPreviewIds: Array = []
var _chosenGear := 0


func clearLogin() -> void:
	resetData()


func resetData() -> void:
	_gemUseCount = 0
	_gemUseLimit = 0
	_limitPerDay = 0
	_todayCnt = 0
	_defaultPackID = 0
	_purchasePacks.clear()
	_paidPackIdMap.clear()
	_randomItemIdMap.clear()
	_chestItemIdMap.clear()
	_currencyIds = []
	_currencyId = 0
	_shopData = ShopModuleData.new()
	_gearPreviewIds = []


## endless_boss.ResponsePurchaseInfo
func updateFromResponse(response: Dictionary) -> void:
	updatePurchaseData(response.get("purchase"))
	setPurchasePacks(response.get("packs", []))
	setRandomItemIdMap(response.get("randomPacks", []))
	setCurrencyIds(response.get("resources", []))


## endless_boss.Purchase (may be missing: asked from the lobby before the player ever entered)
func updatePurchaseData(purchaseData) -> void:
	if not purchaseData:
		return
	var dailyCharge: Dictionary = purchaseData.get("dailyCharge", {}) if purchaseData.get("dailyCharge") else {}
	var gemUse: Dictionary = purchaseData.get("gemUse", {}) if purchaseData.get("gemUse") else {}
	setLimitPerDay(int(dailyCharge.get("max", 0)))
	setTodayCnt(int(dailyCharge.get("current", 0)))
	setDefaultPackID(int(purchaseData.get("defaultPackID", 0)))
	setGemUseLimit(int(gemUse.get("max", 0)))
	setGemUseCount(int(gemUse.get("current", 0)))
	setCurrencyId(int(purchaseData.get("chosenResourceID", 0)))
	setPaidPackIdMap(purchaseData.get("bought", {}))
	setChosenGear(int(purchaseData.get("chosenGearType", 0)))


func setDefaultPackID(v: int) -> void: _defaultPackID = v
func getDefaultPackID() -> int: return _defaultPackID
func getLimitPerDay() -> int: return _limitPerDay
func setLimitPerDay(v: int) -> void: _limitPerDay = v
func setCurrencyIds(v: Array) -> void: _currencyIds = v
func getCurrencyIds() -> Array: return _currencyIds
func getChosenGear() -> int: return _chosenGear
func setChosenGear(v: int) -> void: _chosenGear = v
func getTodayCnt() -> int: return _todayCnt
func increaseTodayCnt() -> void: _todayCnt += 1
func setTodayCnt(v: int) -> void: _todayCnt = v
func getPurchasePacks() -> Dictionary: return _purchasePacks


func setPurchasePacks(value: Array) -> void:
	_purchasePacks.clear()
	for i in value.size():
		var pack: Dictionary = value[i]
		pack["index"] = i
		_purchasePacks[pack.packID] = pack


func getPurchasePack(packID: int): return _purchasePacks.get(packID)
func getRandomItemIdMap() -> Dictionary: return _randomItemIdMap


## endless_boss.RandomPack[]
func setRandomItemIdMap(value: Array) -> void:
	_randomItemIdMap.clear()
	for randomPack in value:
		_randomItemIdMap[randomPack.randomItemID] = randomPack.goalItemID


func isRandomItemID(itemID: int) -> bool: return _randomItemIdMap.has(itemID)
func getRandomItemIds(randomItemID: int) -> Array: return _randomItemIdMap.get(randomItemID, [])


func getRarityConfigByRandomItemID(randomItemID: int):
	var itemIDs := getRandomItemIds(randomItemID)
	if itemIDs.is_empty():
		return null
	var c = EndlessBossUtils.getGearAndRarityConfig(itemIDs[0])
	return c.rarityConfig if c != null else null


func getChestItemIdMap() -> Dictionary: return _chestItemIdMap


## endless_boss.ChestPack[]
func setChestItemIdMap(value: Array) -> void:
	_chestItemIdMap.clear()
	for chestPack in value:
		_chestItemIdMap[chestPack.chestID] = chestPack.randomRatePacks


func isChestItemID(itemID: int) -> bool: return _chestItemIdMap.has(itemID)
func getChestRandomRatePacks(chestItemID: int) -> Array: return _chestItemIdMap.get(chestItemID, [])
func getPaidPackIdMap() -> Dictionary: return _paidPackIdMap


func setPaidPackIdMap(value) -> void:
	_paidPackIdMap.clear()
	if value is Dictionary:
		for packID in value:
			_paidPackIdMap[packID] = value[packID]


func getCurrencyId() -> int: return _currencyId
func setCurrencyId(v: int) -> void: _currencyId = v


## the pack with the highest price <= target (or null)
func findClosestLowerPrice(targetPrice: float):
	var closestPackID = null
	var closestPrice := -INF
	for packID in _purchasePacks:
		var pack = _purchasePacks[packID]
		var price := float(pack.get("price", 0))
		if price and price <= targetPrice and price > closestPrice:
			closestPrice = price
			closestPackID = packID
	return closestPackID


func hasItem(itemId: int) -> bool:
	for goal in _randomItemIdMap.values():
		if goal and itemId in goal:
			return true
	return false


func hasReddot() -> bool:
	return not _paidPackIdMap.is_empty() or hasPackGem()


## a gem-only pack (no money price) while gem uses are left
func hasPackGem() -> bool:
	if _gemUseCount >= _gemUseLimit:
		return false
	for pack in _purchasePacks.values():
		if pack and not pack.get("price") and pack.get("gemPrice"):
			return true
	return false


func hasRemainPaymentTimeToday() -> bool: return _todayCnt < _limitPerDay
func getGemUseCount() -> int: return _gemUseCount
func setGemUseCount(v: int) -> void: _gemUseCount = v
func getGemUseLimit() -> int: return _gemUseLimit
func setGemUseLimit(v: int) -> void: _gemUseLimit = v
func getRemainGemUseCount() -> int: return _gemUseLimit - _gemUseCount


## endless_boss.ResponsePurchaseUse
func onPurchaseUseResponse(response: Dictionary) -> void:
	updatePurchaseData(response.get("purchase"))


## endless_boss.ResponsePurchaseBuy: a gem pack spent gems -> profile refresh
func onPaymentBuyResponse(response: Dictionary) -> void:
	updatePurchaseData(response.get("purchase"))
	var pack = getPurchasePack(int(response.get("packID", 0)))
	if pack and not pack.get("price") and pack.get("gemPrice"):
		LobbyModule.getInstance().sendUpdateProfileUserInfo()


## endless_boss.ResponsePurchaseChangeShop
func onPaymentChangeShopResponse(response: Dictionary) -> void:
	setCurrencyId(int(response.get("chosenResourceID", 0)))


## the SHOP_ENDLESS_BOSS channels / packs (asked again only when missing: never, it is made on reset as the JS)
func getShopData() -> ShopModuleData:
	if not _shopData:
		ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS)
	return _shopData


## ShopModule: the SHOP_ENDLESS_BOSS shop info is mine
func checkShopResponse(shopInfoResponse) -> bool:
	if shopInfoResponse and int(shopInfoResponse.paymentType) == ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS:
		_shopData.parseResponse(shopInfoResponse)
		return true
	return false


## gear previews of the random pools not asked yet
func sendGearPreviewByRandomItemIDs(randomItemIDs: Array) -> void:
	var gearKeys := []
	for randomId in randomItemIDs:
		if randomId in _gearPreviewIds:
			continue
		_gearPreviewIds.append(randomId)
		for gearId in getRandomItemIds(randomId):
			var c = EndlessBossUtils.getGearAndRarityConfig(gearId)
			if c != null:
				gearKeys.append({gearType = c.gearConfig.type, rarityType = c.rarityConfig.type})
	if not gearKeys.is_empty():
		EndlessBossManager.getInstance().getNetwork().sendGearPreview(gearKeys, "EndlessBossPaymentLayer")
