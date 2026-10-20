## MedalShopData — ported from src/game/medal-shop/data/MedalShopData.js (+ MedalShopItem.js, MedalShopItemHotDeal,
## MetalShopConstants.js, MetalShopUtils.js). game.medalShopData = MedalShopData.getInstance().
## Also keeps the shop id -> item id map (ItemsManager.setShopIdItemIdMap / shopId2ItemId).
class_name MedalShopData
extends RefCounted

enum Tab { ITEMS = 1, EQUIPMENT = 2, FISH_SKIN = 3 }

## RETURN_CODE.MEDAL_SHOP_*
const BUY_SUCCESS := 1
const BUY_FAILED := -1
const BUY_FAILED_ITEM_NOT_FOUND := -2
const BUY_FAILED_NOT_ENOUGH_MEDAL := -3
const BUY_FAILED_NOT_ENOUGH_LEVEL := -4

## MEDAL_SHOP_ID (shop ids)
const SHOP_ID_ONLINE_REWARD := 8
const SHOP_ID_SHIELD := 30008

## ShopOpenFrom
const FROM_LOGIN := 0
const FROM_INVENTORY := 1
const FROM_LOBBY := 2
const FROM_FREEMODE := 3
const FROM_MINIGAME := 4

static var _instance: MedalShopData = null

var _listItems: Array = []  # Item
var _listItemsHotDeal: Dictionary = {}  # item id -> HotDeal
var _lastestItemGroup = 0
var _shopIdItemIdMap: Dictionary = {}


static func getInstance() -> MedalShopData:
	if _instance == null:
		_instance = MedalShopData.new()
	return _instance


func clear() -> void:
	_listItems = []
	_listItemsHotDeal = {}
	_lastestItemGroup = 0


func getListItems() -> Array:
	return _listItems


func setListItems(items: Array) -> void:
	_listItems = items


func setListHotDeal(hotDeals: Dictionary) -> void:
	_listItemsHotDeal = hotDeals


func getItemHotDeal(itemId: int) -> HotDeal:
	return _listItemsHotDeal.get(itemId)


func getItem(id: int) -> Item:
	for item in _listItems:
		if item.getId() == id:
			return item
	return null


func hasItemId(itemId: int) -> bool:
	for item in _listItems:
		if item.getItemId() == itemId:
			return true
	return false


## items shown in the in-room quick shop (freemode items)
func getQuickBuyItems() -> Array:
	return _listItems.filter(func(i): return ItemsManager.getInstance().checkItemCategory(i.getItemId(), ItemConstants.CATEGORY.FREEMODE))


func hasQuickBuyItem(itemId: int) -> bool:
	return hasItemId(itemId) and ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.FREEMODE)


func haveRedDot(level: int) -> bool:
	for item in _listItems:
		if item.haveRedDot(level):
			return true
	return false


## same unit: cheaper first; units by id descending
func sortItemsByPrice() -> void:
	ItemsManager._stableSort(_listItems, func(a: Item, b: Item) -> float:
		if a.getPriceUnit() == b.getPriceUnit():
			return a.getPrice() - b.getPrice()
		return b.getPriceUnit() - a.getPriceUnit())


func setLastestBoughtItemGroup(group) -> void:
	_lastestItemGroup = group


func getLastestBoughtItemGroup():
	return _lastestItemGroup


func resetLastestBoughtItemGroup() -> void:
	_lastestItemGroup = 0


func getPriceUnit(shopId: int) -> int:
	var item := getItem(shopId)
	return item.getPriceUnit() if item else ItemConstants.ITEM_ID.MEDAL


## getPromotionTab: best hot deal's tab, else the newest promoted item's tab, else items
func getPromotionTab() -> int:
	var hotDeal := getBestHotDeal()
	if hotDeal and hotDeal.getEndTime() > TimeUtil.now():
		return getMedalShopTabByItemId(hotDeal.getItemID())
	var sorted := _listItems.duplicate()
	sorted.sort_custom(func(a, b): return a.getPromotionTime() > b.getPromotionTime())
	if sorted.size() > 0 and sorted[0].getPromotionTime() > 0:
		return getMedalShopTabByItemId(sorted[0].getItemId())
	return Tab.ITEMS


func getBestHotDeal() -> HotDeal:
	var best: HotDeal = null
	for id in _listItemsHotDeal:
		var d: HotDeal = _listItemsHotDeal[id]
		if checkHotDealAvailable(d) and (best == null or d.getDiscountPercent() > best.getDiscountPercent()):
			best = d
	return best


static func getMedalShopTabByItemId(itemId: int) -> int:
	var im := ItemsManager.getInstance()
	if im.checkItemGroup(itemId, ItemConstants.GROUP.CONSUMABLE):
		return Tab.ITEMS
	if im.checkItemCategory(itemId, ItemConstants.CATEGORY.FISH_SKIN):
		return Tab.FISH_SKIN
	for cat in [ItemConstants.CATEGORY.WING, ItemConstants.CATEGORY.GEM, ItemConstants.CATEGORY.GUN_SKIN]:
		if im.checkItemCategory(itemId, cat):
			return Tab.EQUIPMENT
	return Tab.ITEMS


## game.MedalShopUI.findTabByItemId
static func findTabByItemId(itemId: int) -> int:
	var im := ItemsManager.getInstance()
	if im.checkItemGroup(itemId, ItemConstants.GROUP.CONSUMABLE):
		return Tab.ITEMS
	if im.checkItemGroup(itemId, ItemConstants.GROUP.EQUIPABLE):
		return Tab.EQUIPMENT
	if im.checkItemCategory(itemId, ItemConstants.CATEGORY.FISH_SKIN):
		return Tab.FISH_SKIN
	return Tab.ITEMS


func onBuyItemSuccess(itemId: int, amount: int) -> void:
	var hotDeal: HotDeal = _listItemsHotDeal.get(itemId)
	if hotDeal:
		hotDeal.setAvailableAmount(maxi(hotDeal.getAvailableAmount() - amount, 0))


static func checkHotDealAvailable(d: HotDeal) -> bool:
	if d == null or d.getEndTime() <= TimeUtil.now():
		return false
	return d.getAvailableAmount() > 0


# ──────────────────────── shop id <-> item id ────────────────────────

func setShopIdItemIdMap(m: Dictionary) -> void:
	_shopIdItemIdMap = m


## ItemsManager.shopId2ItemId(shopId): -1 when unknown
func shopId2ItemId(shopId: int) -> int:
	return _shopIdItemIdMap.get(shopId, -1)


## MetalShopUtils.getBuyResultMessage
static func getBuyResultMessage(returnCode: int, itemId: int) -> String:
	match returnCode:
		BUY_SUCCESS:
			return Localization.text("TXT_TAKE_GIFT_SUCCESS")
		BUY_FAILED_ITEM_NOT_FOUND:
			return Localization.text("txt_item_not_found")
		BUY_FAILED_NOT_ENOUGH_MEDAL:
			return Localization.text("TXT_NOT_ENOUGH_MEDAL")
		BUY_FAILED:
			return Localization.text("inbox_notice_receive_fail_time" if itemId == ItemConstants.ITEM_ID.ONLINE_REWARD else "txt_failed_please_check_again")
		BUY_FAILED_NOT_ENOUGH_LEVEL:
			return Localization.text("TXT_NOT_ENOUGH_LEVEL")
	return Localization.text("txt_failed_please_check_again")


## game.MedalShopItem
class Item extends RefCounted:
	var _id := 0
	var _itemId := 0
	var _price := 0
	var _priceUnit := 0
	var _levelRequired := 0
	var _amount := 1
	var _availableTime := 0.0  # unix seconds when it can be bought again
	var _lifeTime := 0.0  # days
	var _promotionTime := 0.0

	func getId() -> int: return _id
	func setId(v: int) -> void: _id = v
	func getItemId() -> int: return _itemId
	func setItemId(v: int) -> void: _itemId = v
	func getPrice() -> int: return _price
	func setPrice(v: int) -> void: _price = v
	func getPriceUnit() -> int: return _priceUnit
	func setPriceUnit(v: int) -> void: _priceUnit = v
	func getLevelRequired() -> int: return _levelRequired
	func setLevelRequired(v: int) -> void: _levelRequired = v
	func getAmount() -> int: return _amount
	func setAmount(v: int) -> void: _amount = v
	func getAvailableTime() -> float: return _availableTime
	func setAvailableTime(v: float) -> void: _availableTime = v
	func getLifeTime() -> float: return _lifeTime
	func setLifeTime(v: float) -> void: _lifeTime = maxf(v, 0.0)
	func getPromotionTime() -> float: return _promotionTime
	func setPromotionTime(v: float) -> void: _promotionTime = maxf(v, 0.0)

	func getName() -> String:
		var c := ItemsManager.getInstance().getItemConfig(_itemId)
		return c.getName() if c else ""

	func getIcon() -> String:
		return ItemUtils.getItemImage(_itemId)

	func isLock() -> bool:
		return _levelRequired > int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))

	func isAvailable(level: int) -> bool:
		return level >= _levelRequired and _availableTime <= TimeUtil.now()

	func isFree() -> bool:
		return _price <= 0

	func getCountdown() -> int:
		return floori(_availableTime - TimeUtil.now())

	func isOnlineReward() -> bool:
		return _itemId == ItemConstants.ITEM_ID.ONLINE_REWARD

	func haveRedDot(level: int) -> bool:
		return not isOnlineReward() and isFree() and isAvailable(level)

	func isNewItem() -> bool:
		return _promotionTime > 0

	func isHotDeal() -> bool:
		var d := MedalShopData.getInstance().getItemHotDeal(_itemId)
		return d != null and MedalShopData.checkHotDealAvailable(d) and d.getLimitAmount() > 0

	func getCategory() -> String:
		var c := ItemsManager.getInstance().getItemConfig(_itemId)
		return c.getCategory() if c else ItemConstants.CATEGORY.NONE


## game.MedalShopItemHotDeal
class HotDeal extends RefCounted:
	var _itemId := 0
	var _limitAmount := 0
	var _availableAmount := 0
	var _discountPercent := 0
	var _endTime := 0
	var _discountPrice := 1

	func getItemID() -> int: return _itemId
	func setItemID(v: int) -> void: _itemId = v
	func getLimitAmount() -> int: return _limitAmount
	func setLimitAmount(v: int) -> void: _limitAmount = v
	func getAvailableAmount() -> int: return _availableAmount
	func setAvailableAmount(v: int) -> void: _availableAmount = v
	func getDiscountPercent() -> int: return _discountPercent
	func setDiscountPercent(v: int) -> void: _discountPercent = v
	func getEndTime() -> int: return _endTime
	func setEndTime(v: int) -> void: _endTime = v
	func getDiscountPrice() -> int: return _discountPrice
	func setDiscountPrice(v: int) -> void: _discountPrice = v
