## MedalShopTab — ported from src/game/medal-shop/ui/MedalShopTab.js (MedalShopTab + MedalShopItemsTab /
## MedalShopEquipmentsTab / MedalShopFishSkinTab): a vertical list (ccui.ListView -> ScrollList) of rows of 3
## MedalShopItemUI (left / centre / right of the row), filtered and sorted per tab.
## Zero-size node anchored at the list's top centre (JS anchor (0.5, 1)); setListSize gives width / height.
## The items tab starts with the clam slot (MedalShopClamSlot) when there is a clam.
class_name MedalShopTab
extends Control

const N_PER_ROW := 3
const DX := 10.0
const ITEM_PRIORITY := ["SUMMON_BOSS", "TRACKER", "SPEED_UP", "X2EXP", "FREEZE", "ANTI_BOMB", "DEFROST", "SHIELD"]

var kind: int = MedalShopData.Tab.ITEMS
var _level := 0
var _scroll: ScrollList = null
var _items: Array = []  # MedalShopItemUI
var _itemRowIndices := {}
var _listSize := Vector2.ZERO
var _clamSlot: MedalShopClamSlot = null


func _init(p_kind: int = MedalShopData.Tab.ITEMS) -> void:
	kind = p_kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll = ScrollList.new()
	_scroll.separation = 0
	add_child(_scroll)


func setListSize(sz: Vector2) -> void:
	_listSize = sz
	_scroll.size = sz
	_scroll.position = Vector2(-sz.x * 0.5, 0)


func setLevel(level: int) -> void:
	_level = level


func refreshLevelRequired(level: int) -> void:
	for item in _items:
		if is_instance_valid(item):
			item.setLock(level < item.getLevelRequired())


func checkItem(itemId: int) -> bool:
	var im := ItemsManager.getInstance()
	var C := ItemConstants.CATEGORY
	match kind:
		MedalShopData.Tab.ITEMS:
			return im.checkItemCategory(itemId, C.FREEMODE) or im.checkItemCategory(itemId, C.SHIELD) \
				or im.checkItemCategory(itemId, C.ONLINE_REWARD)
		MedalShopData.Tab.EQUIPMENT:
			return im.checkItemCategory(itemId, C.GUN_SKIN) or im.checkItemCategory(itemId, C.WING) \
				or im.checkItemCategory(itemId, C.GEM)
		MedalShopData.Tab.FISH_SKIN:
			return im.checkItemCategory(itemId, C.FISH_SKIN)
	return true


## sorts of the tab subclasses, then MedalShopTab.sortItems (promotion, availability, hot deal, lock)
func sortItems(items: Array) -> Array:
	items = items.duplicate()
	var srt := ItemsManager._stableSort
	match kind:
		MedalShopData.Tab.ITEMS:
			var prio := ITEM_PRIORITY.map(_itemIdOf)
			var low := prio.size()
			srt.call(items, func(a, b) -> float:
				var ia := prio.find(a.getItemId())
				var ib := prio.find(b.getItemId())
				return (low if ia < 0 else ia) - (low if ib < 0 else ib))
		MedalShopData.Tab.EQUIPMENT:
			srt.call(items, func(a, b) -> float:
				var ca: String = a.getCategory()
				var cb: String = b.getCategory()
				return -1 if ca < cb else (1 if ca > cb else 0))
			srt.call(items, func(a, b) -> float: return a.getLevelRequired() - b.getLevelRequired())
		MedalShopData.Tab.FISH_SKIN:
			srt.call(items, func(a, b) -> float: return b.getItemId() - a.getItemId())
	srt.call(items, func(a, b) -> float: return b.getPromotionTime() - a.getPromotionTime())
	srt.call(items, func(a, b) -> float: return b.getAvailableTime() - a.getAvailableTime())
	srt.call(items, func(a, b) -> float: return int(b.isHotDeal()) - int(a.isHotDeal()))
	srt.call(items, func(a, b) -> float: return int(a.isLock()) - int(b.isLock()))
	return items


static func _itemIdOf(key: String) -> int:
	match key:
		"SUMMON_BOSS": return ItemConstants.ITEM_ID.SUMMON_BOSS
		"TRACKER": return ItemConstants.ITEM_ID.TRACKER
		"SPEED_UP": return ItemConstants.ITEM_ID.SPEED_UP
		"X2EXP": return ItemConstants.ITEM_ID.X2EXP
		"FREEZE": return ItemConstants.ITEM_ID.FREEZE
		"ANTI_BOMB": return ItemConstants.ITEM_ID.ANTI_BOMB
		"DEFROST": return ItemConstants.ITEM_ID.DEFROST
		"SHIELD": return ItemConstants.ITEM_ID.SHIELD
	return -1


## MedalShopItemsTab.addFreeGiftItem: the free online gold as an item (id = ITEM_ID.ONLINE_REWARD)
func addFreeGiftItem(items: Array) -> Array:
	if kind != MedalShopData.Tab.ITEMS:
		return items
	var info := DailyModuleData.getInstance().getDailyOnlineReward()
	if info == null:
		return items
	var item := MedalShopData.Item.new()
	item.setId(ItemConstants.ITEM_ID.ONLINE_REWARD)
	item.setItemId(ItemConstants.ITEM_ID.ONLINE_REWARD)
	item.setPrice(0)
	item.setAmount(info.getGold())
	item.setAvailableTime(info.getRemainTime() + TimeUtil.now())
	items = items.duplicate()
	items.append(item)
	return items


func clearItems() -> void:
	_items = []
	_clamSlot = null
	_itemRowIndices = {}
	_scroll.clear_items()


## reloadItems(items): one MedalShopItemUI per shown item, rows of 3, fading in 0.05 s apart
func reloadItems(items: Array) -> void:
	if not _scroll.is_inside_tree():
		reloadItems.call_deferred(items)
		return
	clearItems()
	items = sortItems(addFreeGiftItem(items))
	var hasOnlineReward := false
	for it in items:
		var itemId: int = it.getItemId()
		if itemId == ItemConstants.ITEM_ID.ONLINE_REWARD:
			if hasOnlineReward:
				continue
		var config := ItemsManager.getInstance().getItemConfig(itemId)
		if config == null or not checkItem(itemId):
			continue
		var item := MedalShopItemUI.new()
		item.setId(it.getId())
		item.setItemId(itemId)
		item.setItemName(config.getName())
		item.setNewStatus(it.isNewItem())
		item.setPrice(it.getPrice(), it.getPriceUnit())
		item.setAmount(it.getAmount())
		item.setIcon(it.getIcon())
		item.setLevelRequired(it.getLevelRequired())
		item.setLock(_level < it.getLevelRequired())
		item.setCountdown(it.getCountdown())
		item.setLifeTime(it.getLifeTime())
		item.setAttDescription(InventoryUtils.getAttributesDescription(config))
		item.setHavePopupConfirm(false)
		item.syncData()
		if itemId == ItemConstants.ITEM_ID.ONLINE_REWARD:
			hasOnlineReward = true
			item.setRedDotVisisble(it.getCountdown() <= 0)
		else:
			item.setRedDotVisisble(it.haveRedDot(_level))
		_items.append(item)
	var slots: Array = _items.duplicate()
	addClamSlot(slots)
	var w := MedalShopItemUI.SIZE.x * N_PER_ROW + DX * (N_PER_ROW - 1)
	var row: Control = null
	for i in slots.size():
		var col := i % N_PER_ROW
		if col == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(_listSize.x, MedalShopItemUI.SIZE.y)
			row.size = row.custom_minimum_size
			_scroll.add_item(row)
		var item: Control = slots[i]
		row.add_child(item)
		# left / centre / right of a row as wide as 3 items, centred in the list
		var x0 := (_listSize.x - w) * 0.5
		item.position = Vector2(x0 + MedalShopItemUI.SIZE.x * 0.5 + col * (MedalShopItemUI.SIZE.x + DX), MedalShopItemUI.SIZE.y * 0.5)
		if item is MedalShopItemUI:
			_itemRowIndices[item.getItemId()] = _scroll.get_item_count() - 1
		item.show_item(i * 0.05)


## MedalShopItemsTab.addClamSlot: the clam to show goes first
func addClamSlot(slots: Array) -> void:
	if kind != MedalShopData.Tab.ITEMS:
		return
	var info := DailyModuleData.getInstance().getClamToShow()
	if info == null:
		return
	_clamSlot = MedalShopClamSlot.new()
	_clamSlot.setInfo(info)
	slots.push_front(_clamSlot)


func getClamSlot() -> MedalShopClamSlot:
	return _clamSlot if is_instance_valid(_clamSlot) else null


func getItemById(id: int) -> MedalShopItemUI:
	for item in _items:
		if is_instance_valid(item) and item.getId() == id:
			return item
	return null


func getItemPosition(id: int) -> Variant:
	var item := getItemById(id)
	return item.getIconPosition() if item else null


func scrollToItemId(itemId: int) -> void:
	if _itemRowIndices.has(itemId):
		_scroll.scroll_to(_itemRowIndices[itemId] * MedalShopItemUI.SIZE.y, 0.5)


func hasReddot() -> bool:
	if getClamSlot() and _clamSlot.hasRedDot():
		return true
	for item in _items:
		if is_instance_valid(item) and item.hasRedDot():
			return true
	return false
