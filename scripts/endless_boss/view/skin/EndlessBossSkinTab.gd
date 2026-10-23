## EndlessBossSkinTab — ported from src/game/endless-boss/view/skin/EndlessBossSkinTab.js
## The boss mode skin set: the player (gun skin + wings) with the gun skin / wings / trail slots (tap = unequip), the
## total stats / power (tap = total stat popup), the owned skins by category (4–5 columns, tap = equip; gun skin,
## wings and trail only); the set is sent when the tab is left (EndlessBossLayer). It is the Skin sub-tab of the
## equipment slot (the Gear / Skin switch on top).
class_name EndlessBossSkinTab
extends EndlessBossTab

const CELL := Vector2(141, 195)
const MARGIN_X := 6.0
const MARGIN_Y := 12.0

var _manager: EndlessBossManager = null
var _data: EndlessBossData = null
var _inventory: EndlessBossInventoryData = null
var _network: EndlessBossNetworkHandler = null
var _totalStatPopup = null
var _tip: GuiCallOut = null
var _currentCategory: String = ItemConstants.CATEGORY.NONE
var _categories: Array = []
var _selectableCategories: Array = []
var _btns: Array = []
var _skinsData: Array = []
var _totalStatContainer: EndlessBossTotalStatContainer = null
var _nodePlayerSkin: EndlessBossPlayerSkin = null
var _gunSkinSlot: InventoryItemSlotUI = null
var _wingsSlot: InventoryItemSlotUI = null
var _trailSlot: InventoryItemSlotUI = null
var _grid: EndlessBossUi.Grid = null
var _btnTabGears: EndlessBossEquipmentTabButton = null
var _btnTabSkins: EndlessBossEquipmentTabButton = null


static func create() -> EndlessBossSkinTab:
	var t := EndlessBossSkinTab.new()
	t.syncAllChild(Ccs.EndlessBossSkinTab)
	EndlessBossUi.preferOwnNodes(t)
	t._initData()
	t._totalStatContainer = EndlessBossTotalStatContainer.adoptFrom(t.ui("_totalStatContainer"))
	t._nodePlayerSkin = EndlessBossPlayerSkin.adoptFrom(t.ui("_nodePlayerSkin"))
	t._reloadStats()
	t._addSlots()
	t._addTip()
	GameUtils.initPressableWidget(t._totalStatContainer, t._onTotalStatContainerPressed)
	t._initTabs()
	return t


func _initTabs() -> void:
	_btnTabGears = EndlessBossEquipmentTabButton.adoptFrom(ui("_btnTabGears"))
	_btnTabSkins = EndlessBossEquipmentTabButton.adoptFrom(ui("_btnTabSkins"))
	_btnTabGears.setTabName(Localization.text("txt_strength"))
	_btnTabSkins.setTabName(Localization.text("txt_skin"))
	_btnTabGears.setTabImgIcon("endless-boss-equip/icon_sucmanh.png")
	_btnTabSkins.setTabImgIcon("endless-boss-equip/icon_NgoaiTrang.png")
	_btnTabGears.setSelected(false)
	_btnTabSkins.setSelected(true)
	_btnTabGears.setPressCallback(_onBtnTabGearsPressed)
	_btnTabSkins.setPressCallback(_onBtnTabSkinsPressed)


func _onBtnTabGearsPressed(_sender = null) -> void:
	if _endlessBossLayer:
		_endlessBossLayer.gotoEquipmentTab()


## (already on the skins: nothing)
func _onBtnTabSkinsPressed(_sender = null) -> void:
	pass


## the buttons, the table and the sizes need the laid out tab
func _ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_adjust()
	# (the labels have their layout now)
	_btnTabGears.alignCenterIconName()
	_btnTabSkins.alignCenterIconName()
	_initButtons()
	_initTableView()
	_reloadSkins()


func _initData() -> void:
	_manager = EndlessBossManager.getInstance()
	_data = _manager.getData()
	_inventory = _data.getInventory()
	_inventory.updateStats()
	_network = _manager.getNetwork()


func reloadAll() -> void:
	_inventory.updateStats()
	_reloadStats()
	_reloadSkins()


func _reloadStats() -> void:
	_totalStatContainer.reloadStats()
	_totalStatContainer.reloadPower(false)
	if is_instance_valid(_totalStatPopup):
		_totalStatPopup.updateData()


func _initButtons() -> void:
	var C := ItemConstants.CATEGORY
	_categories = [C.GUN_SKIN, C.WING, C.TRAIL, C.HUD, C.GEM]
	_selectableCategories = [C.GUN_SKIN, C.WING, C.TRAIL]
	var pnl: Control = ui("_pnlBtns")
	for index in _categories.size():
		var category: String = _categories[index]
		var button := EndlessBossSkinTabButton.new()
		pnl.add_child(button)
		button.setText(InventoryUtils.getCategoryName(category))
		button.setCategory(category)
		button.setCallback(activeTabCategory.bind(category))
		button.activate(index == 0)
		_btns.append(button)
	# alignCenterNodes(btns, 10): the buttons' origin is their bottom-left corner
	var total := 10.0 * (_btns.size() - 1)
	for b in _btns:
		total += b.getWidth()
	var x := pnl.size.x * 0.5 - total * 0.5
	for b in _btns:
		b.position = Vector2(x, pnl.size.y)
		x += b.getWidth() + 10
	_currentCategory = _categories[0]


func _addTip() -> void:
	_tip = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	_tip.visible = false
	_tip.z_index = 10
	add_child(_tip)


func _addSlots() -> void:
	_gunSkinSlot = InventoryItemSlotUI.new(ui("_gunSkinSlot"))
	_gunSkinSlot.setIconEmptyFile("inventory_icon_gunskin_default.png")
	_gunSkinSlot.setTouchedCallback(func():
		_onSlotItemPressed(_gunSkinSlot._id)
		activeTabCategory(ItemConstants.CATEGORY.GUN_SKIN))
	_wingsSlot = InventoryItemSlotUI.new(ui("_wingsSlot"))
	_wingsSlot.setIconEmptyFile("inventory_icon_wings_default.png")
	_wingsSlot.setTouchedCallback(func():
		_onSlotItemPressed(_wingsSlot._id)
		activeTabCategory(ItemConstants.CATEGORY.WING))
	_trailSlot = InventoryItemSlotUI.new(ui("_trailSlot"))
	_trailSlot.setIconEmptyFile("inventory_icon_bullet_default.png")
	_trailSlot.setTouchedCallback(func():
		_onSlotItemPressed(_trailSlot._id)
		activeTabCategory(ItemConstants.CATEGORY.TRAIL))


## position: Cocos world
func showTip(position_: Vector2, str_: String) -> void:
	_tip.setString(str_)
	var p := GameUtils.toLocal(self, position_)
	_tip.position = p
	_tip.setType(GuiCallOut.TYPE_TOP_RIGHT if p.x <= size.x * 0.5 else GuiCallOut.TYPE_TOP_LEFT)
	_tip.show_callout()


func hideTip() -> void:
	if is_instance_valid(_tip) and _tip.visible:
		_tip.hide_callout()


func _initTableView() -> void:
	var createCell := func():
		# the inventory cell's origin is its centre: a holder of the cell size
		var holder := Control.new()
		holder.size = CELL
		holder.custom_minimum_size = CELL
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		var item := EndlessBossSkinTabItem.new()
		item.setSkinTab(self)
		item.setPressedCallback(_onSkinItemPressed)
		item.position = CELL * 0.5
		holder.add_child(item)
		holder.set_meta(&"item", item)
		return holder
	var updateCell := func(holder, idx):
		if idx < _skinsData.size():
			holder.get_meta(&"item").setInfo(_skinsData[idx], idx, self)
	_grid = EndlessBossUi.Grid.new(ui("_tableViewSkins"), CELL, createCell, updateCell)
	var maxCol := 4
	if _grid.fitsColumns(maxCol + 1, 10):
		maxCol += 1
	_grid.setMaxColumn(maxCol, MARGIN_X)
	_grid.list.separation = MARGIN_Y
	_grid.setPaddingBottom(130)


## Cocos setContentSize keeps the anchor point where it is
static func _setHeight(n: Control, h: float) -> void:
	var ratio := n.pivot_offset.y / n.size.y if n.size.y > 0 else 0.0
	var anchorY := n.position.y + n.pivot_offset.y
	n.size.y = h
	n.pivot_offset.y = h * ratio
	n.position.y = anchorY - n.pivot_offset.y


func _adjust() -> void:
	var bgr: Control = ui("_imgBgrSkins")
	_setHeight(ui("_imgBgrSkinsInside"), bgr.size.y - 63)
	_setHeight(ui("_tableViewSkins"), bgr.size.y - 93)
	EventUiUtils.setY(ui("_pnlBtns"), bgr.size.y - 64)
	EventUiUtils.setY(ui("_imgLine"), bgr.size.y - 3)
	EventUiUtils.setY(ui("_layoutBtnTabs"), bgr.size.y + 2)


func _onTotalStatContainerPressed() -> void:
	_totalStatPopup = EndlessBossTotalStatPopup.showPopup(self)


func setSelected(isSelected: bool) -> void:
	var wasSelected := self.isSelected()
	super(isSelected)
	if not wasSelected and isSelected:
		LobbyModule.getInstance().sendUpdateInventory()
		if _endlessBossLayer:
			_endlessBossLayer.enableInfoIconTooltip(ui("_imgInfoTooltip"))


func activeTabCategory(category: String) -> void:
	if _currentCategory == category:
		return
	_currentCategory = category
	# jumpToCellIndex(0): Grid.reloadData keeps the offset
	if _grid:
		_grid.list._scroll_offset = 0
	_reloadSkins()
	for btn in _btns:
		btn.activate(btn.getCategory() == category)


func _reloadSkins() -> void:
	var items := _sortSkins(InventoryUtils.getInventoryEquipItems())
	_skinsData = []
	for itemData in items:
		if not itemData:
			continue
		var itemConfig := ItemsManager.getInstance().getItemConfig(itemData.getId())
		if not itemConfig or not _checkItem(itemData):
			continue
		if itemConfig.getCategory() != _currentCategory:
			continue
		_skinsData.append(itemData)
	if _grid:
		_grid.reloadData(_skinsData.size())
	(ui("_txtSkinsEmpty") as Control).visible = _skinsData.size() < 1
	_equipItemSet()


## ItemsManager.sortSkins(skins, true): no secret skin not owned; owned first, then the attribute priority, then id
static func _sortSkins(skins: Array) -> Array:
	var A := ItemConstants.ATTRIBUTE_TYPE
	var priorities := [A.SECRET_SKIN, A.ETERNAL_ITEM, A.BONUS_GOLD, A.BONUS_USE_ITEM_SUPER_MODE, A.BONUS_EXP]
	var im := ItemsManager.getInstance()
	var priorityIndex := func(id: int) -> int:
		var config := im.getItemConfig(id)
		if config:
			for i in priorities.size():
				if InventoryUtils.hasAttribute(config, priorities[i]):
					return i
		return -1
	var out := skins.filter(func(item):
		var config := im.getItemConfig(item.getId())
		return not (item.getExp() <= 0 and config and InventoryUtils.hasAttribute(config, A.SECRET_SKIN)))
	# the three stable JS sorts as one key: owned, then priority, then id
	out.sort_custom(func(a, b):
		var ea := 1 if a.getExp() > 0 else 0
		var eb := 1 if b.getExp() > 0 else 0
		if ea != eb:
			return ea > eb
		var pa: int = priorityIndex.call(a.getId())
		var pb: int = priorityIndex.call(b.getId())
		if pa != pb:
			return pa < pb
		return a.getId() < b.getId())
	return out


func _checkItem(_item: ItemData) -> bool:
	return true


func _setGunSkin(skinID: int) -> void:
	_nodePlayerSkin.setGunSkin(skinID)
	if skinID < 0:
		_gunSkinSlot.setIcon("")
		(ui("_txtCharName") as Label).text = Localization.text("txt_default")
		return
	var config := ItemsManager.getInstance().getItemConfig(skinID)
	_gunSkinSlot.setIcon(config.getIcon(), skinID)
	(ui("_txtCharName") as Label).text = config.getName()


func _setWings(skinID: int) -> void:
	_nodePlayerSkin.setWings(skinID)
	if skinID < 0:
		_wingsSlot.setIcon("")
		return
	_wingsSlot.setIcon(ItemsManager.getInstance().getItemConfig(skinID).getIcon(), skinID)


func _setTrail(skinID: int) -> void:
	if skinID < 0:
		_trailSlot.setIcon("")
		return
	_trailSlot.setIcon(ItemsManager.getInstance().getItemConfig(skinID).getIcon(), skinID)


func _equipItemSet() -> void:
	_setGunSkin(_inventory.getGunSkin())
	_setWings(_inventory.getWing())
	_setTrail(_inventory.getTrail())


func _onSkinItemPressed(item: EndlessBossSkinTabItem) -> void:
	var data := item.getData()
	if not data or data.getExp() <= 0:
		return
	var itemId := data.getId()
	var skinSet := _inventory.getSelectedSkinSet()
	if itemId in skinSet.getItemIds():
		return
	var itemConfig := ItemsManager.getInstance().getItemConfig(itemId)
	if not itemConfig or not itemConfig.getCategory() in _selectableCategories:
		return
	skinSet.addItem(ItemData.create(itemId, 1, -1))
	_updateEquippedStates()


func _onSlotItemPressed(itemId: int) -> void:
	EndlessBossUtils.removeFromItemSet(_inventory.getSelectedSkinSet(), itemId)
	_updateEquippedStates()


func _updateEquippedStates() -> void:
	if _grid:
		for holder in _grid.getCells():
			if is_instance_valid(holder) and holder.get_parent():
				holder.get_meta(&"item").updateEquippedState()
	_equipItemSet()
