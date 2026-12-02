## QuickInventoryPopup — ported from src/game/room/ui/interact/QuickInventoryPopup.js (layout Ccs.QuickInventoryPopup)
## In-room fitting room: my equipable items (gun skin / wings / HUD / trail / gems / shield tabs, owned ones only,
## sorted secret skin, eternal, super-mode bonus, EXP bonus first), tap = put it on, tap a slot = take it off.
## Accept: when the set changed, PROFILE_INVENTORY_EQUIP + RoomScene.equipments(my id, ids); then it closes.
## QuickInventoryPopup.showPopup(parent = current scene) -> QuickInventoryPopup
## TODO(GĐ3): client log "IngameChangeSkin", secret-skin availability (ItemConfigData.isShowAvailable).
class_name QuickInventoryPopup
extends PopupBehavior

const CAT := ItemConstants.CATEGORY
const PRIORITY_ATTRIBUTES := [ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN, ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM,
	ItemConstants.ATTRIBUTE_TYPE.BONUS_USE_ITEM_SUPER_MODE, ItemConstants.ATTRIBUTE_TYPE.BONUS_EXP]

var _tab: Tab = null
var _slots := {}  # name -> InventoryItemSlotUI
var _currentItemSetIds: Array = []


static func showPopup(parent: Node = null) -> QuickInventoryPopup:
	parent = parent if parent else PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := QuickInventoryPopup.new()
	popup.name = "popup"
	PopupManager.showLayer(popup, "popup", parent)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.QuickInventoryPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_tab = Tab.new(ui("_imgPopup"), self)
	var c: Control = ui("_imgContainer")
	var cw := c.offset_right - c.offset_left
	var ch := c.offset_bottom - c.offset_top
	_tab._layoutScroll(Vector2(0, ch * 0.005), Vector2(cw, ch))
	for d in [["_slotGun", "inventory_icon_gunskin_default.png", CAT.GUN_SKIN, 0],
			["_slotWings", "inventory_icon_wings_default.png", CAT.WING, 0],
			["_slotTrail", "inventory_icon_bullet_default.png", CAT.TRAIL, 0],
			["_slotHUD", "inventory_icon_hud_default.png", CAT.HUD, 0],
			["_slotGem00", "inventory_icon_gem_default.png", CAT.GEM, 0],
			["_slotGem01", "inventory_icon_gem_default.png", CAT.GEM, 1],
			["_slotGem02", "inventory_icon_gem_default.png", CAT.GEM, 2]]:
		var s := InventoryItemSlotUI.new(ui(d[0]))
		s.setIconEmptyFile(d[1])
		s.setIconEmpty()
		s.setTouchedCallback(unequip.bind(d[2], d[3]))
		_slots[d[0]] = s


func _ready() -> void:
	super()
	_tab.setGroup(ItemConstants.GROUP.EQUIPABLE)
	reload(InventoryUtils.getInventoryEquipItems())
	equip(ItemSet.getMine())


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnAccept"):
		_onBtnAcceptClicked()


func _slot(category: String, index: int) -> InventoryItemSlotUI:
	match category:
		CAT.GUN_SKIN:
			return _slots["_slotGun"]
		CAT.WING:
			return _slots["_slotWings"]
		CAT.TRAIL:
			return _slots["_slotTrail"]
		CAT.HUD:
			return _slots["_slotHUD"]
		CAT.GEM:
			return _slots["_slotGem0%d" % clampi(index, 0, 2)]
	return null


## take one item off (its slot empties) and show its category
func unequip(category: String, index: int = 0) -> void:
	var s := _slot(category, index)
	if s:
		s.setIcon("")
	_setInSet(category, index, null)
	_tab.activeTabCategory(category)
	setItemEquipState(ItemSet.getMine())


static func _setInSet(category: String, index: int, data: ItemData) -> void:
	var mine := ItemSet.getMine()
	match category:
		CAT.GUN_SKIN:
			mine.setGunSkin(data)
		CAT.WING:
			mine.setWing(data)
		CAT.TRAIL:
			mine.setTrail(data)
		CAT.HUD:
			mine.setHUD(data)
		CAT.GEM:
			match index:
				0:
					mine.setGem00(data)
				1:
					mine.setGem01(data)
				2:
					mine.setGem02(data)


func _onBtnAcceptClicked() -> void:
	var newIds: Array = ItemSet.getMine().getItemIds()
	if newIds != _currentItemSetIds:
		InventoryNetworkHandler.getInstance().sendEquipRequest(newIds)
		if RoomScene.instance and RoomScene.instance.has_method(&"equipments"):
			RoomScene.instance.equipments(int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)), newIds)
	hide_popup()


## the set as it was when opened (Accept compares against it)
func equip(itemSet: ItemSet) -> void:
	if itemSet == null:
		return
	equipItemSet(itemSet)
	_currentItemSetIds = itemSet.getItemIds()


func equipItemSet(itemSet: ItemSet) -> void:
	setSkin(itemSet.getGunSkin(), CAT.GUN_SKIN)
	setSkin(itemSet.getWing(), CAT.WING)
	setSkin(itemSet.getHUD(), CAT.HUD)
	setSkin(itemSet.getTrail(), CAT.TRAIL)
	setSkin(itemSet.getGem00(), CAT.GEM, 0)
	setSkin(itemSet.getGem01(), CAT.GEM, 1)
	setSkin(itemSet.getGem02(), CAT.GEM, 2)


func setSkin(data: ItemData, category: String, index: int = 0) -> void:
	var id := data.getId() if data else -1
	var config := ItemsManager.getInstance().getItemConfig(id) if data else null
	var s := _slot(category, index)
	if s:
		s.setIcon(config.getIcon() if config else "", id)
	_setInSet(category, index, data)
	setItemEquipState(ItemSet.getMine())


func setItemEquipState(itemSet: ItemSet) -> void:
	for item in _tab.getCurrentItemUIs():
		item.setUnEquipped()
	for id in itemSet.getItemIds():
		var item := _tab.getItem(id)
		if item:
			item.setEquipped()


func syncItemState() -> void:
	setItemEquipState(ItemSet.getMine())


## tap on an item: it goes into its slot (a gem into the first free gem slot, not twice)
func onSelectItem(itemId: int) -> void:
	var data := ItemsManager.getInstance().getItemInventory(itemId)
	if data == null:
		return
	var category := ItemsManager.getInstance().getItemConfig(itemId).getCategory()
	var index := 0
	if category == CAT.GEM:
		if hasGem(itemId):
			return
		if _slots["_slotGem00"].isEmpty():
			index = 0
		elif _slots["_slotGem01"].isEmpty():
			index = 1
		elif _slots["_slotGem02"].isEmpty():
			index = 2
	setSkin(data, category, index)


func hasGem(itemId: int) -> bool:
	for n in ["_slotGem00", "_slotGem01", "_slotGem02"]:
		if _slots[n].getId() == itemId:
			return true
	return false


static func _priorityIndex(config: ItemConfigData) -> int:
	for i in PRIORITY_ATTRIBUTES.size():
		for a in config.getAttributes():
			if a["type"] == PRIORITY_ATTRIBUTES[i]:
				return i
	return -1


static func _hasAttribute(config: ItemConfigData, type: int) -> bool:
	for a in config.getAttributes():
		if a["type"] == type:
			return true
	return false


## secret skins I do not own are hidden; priority attributes first (stable)
func sortItems(items: Array) -> Array:
	var im := ItemsManager.getInstance()
	var out := items.filter(func(item):
		var cfg := im.getItemConfig(item.getId())
		return cfg != null and not (item.getExp() <= 0 and _hasAttribute(cfg, ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN)))
	ItemsManager._stableSort.call(out, func(a, b) -> float:
		return _priorityIndex(im.getItemConfig(a.getId())) - _priorityIndex(im.getItemConfig(b.getId())))
	return out


func reload(items: Array) -> void:
	_tab.reload(sortItems(items))


## the grid: owned items only, a tap equips through the popup
class Tab extends InventoryTabUI:
	var _popup: QuickInventoryPopup = null

	func _init(root: Control, popup: QuickInventoryPopup) -> void:
		super(root)
		_popup = popup

	func checkItem(item: ItemData) -> bool:
		if PrototypeQA.enabled():
			# the skin prototype lists the same cards as the inventory: its guns (the ones not owned stay, locked),
			# wings and bullet trails. Its items are permanent (exp -1), so exp > 0 would hide every one of them.
			return item != null
		return item != null and item.getExp() > 0

	func selectItem(itemId: int) -> void:
		super(itemId)
		_popup.onSelectItem(itemId)

	func reloadData() -> void:
		super()
		if _popup.is_inside_tree():
			_popup.syncItemState.call_deferred()
