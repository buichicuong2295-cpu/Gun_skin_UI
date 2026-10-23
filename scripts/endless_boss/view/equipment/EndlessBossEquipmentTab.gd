## EndlessBossEquipmentTab — ported from src/game/endless-boss/view/equipment/EndlessBossEquipmentTab.js
## The 6 worn gear slots around the player skin, the total stats / power panel (tap = total stat popup), the owned
## gears (rarity / type sort, quick equip = best level then rarity per type), merge (evolve tab), the gear popup;
## the Gear / Skin sub-tab switch on top (the skin tab shares the equipment slot of the layer).
class_name EndlessBossEquipmentTab
extends EndlessBossTab

const SortType := {Rarity = 1, Type = 2}
const CELL := Vector2(122, 125)

var _manager: EndlessBossManager = null
var _inventory: EndlessBossInventoryData = null
var _network: EndlessBossNetworkHandler = null
## gear type -> EndlessBossGearItem (the worn slots)
var _selectedGearItems := {}
var _gearsData: Array = []
var _gearPopup = null
var _totalStatPopup = null
var _currentSortType := 0
var _totalStatContainer: EndlessBossTotalStatContainer = null
var _nodePlayerSkin: EndlessBossPlayerSkin = null
var _evolveTab: EndlessBossEvolveTab = null
var _grid: EndlessBossUi.Grid = null
var _btnTabGears: EndlessBossEquipmentTabButton = null
var _btnTabSkins: EndlessBossEquipmentTabButton = null


static func create() -> EndlessBossEquipmentTab:
	var t := EndlessBossEquipmentTab.new()
	t.syncAllChild(Ccs.EndlessBossEquipmentTab)
	EndlessBossUi.preferOwnNodes(t)
	t._initTab()
	return t


func _initTab() -> void:
	_manager = EndlessBossManager.getInstance()
	_inventory = _manager.getData().getInventory()
	_inventory.updateStats()
	_network = _manager.getNetwork()
	_totalStatContainer = EndlessBossTotalStatContainer.adoptFrom(ui("_totalStatContainer"))
	_nodePlayerSkin = EndlessBossPlayerSkin.adoptFrom(ui("_nodePlayerSkin"))
	_evolveTab = EndlessBossEvolveTab.adoptFrom(ui("_evolveTab"))
	_evolveTab.visible = false
	_btnTabGears = EndlessBossEquipmentTabButton.adoptFrom(ui("_btnTabGears"))
	_btnTabSkins = EndlessBossEquipmentTabButton.adoptFrom(ui("_btnTabSkins"))
	for type in EndlessBossConfig.EBGear.getGameGearTypes():
		var n := "_selectedGearItem%d" % type
		if hasUi(n):
			var item := EndlessBossGearItem.adoptFrom(ui(n))
			item.setUseUpgradeState(true)
			item.setPressedCallback(_onGearItemPressed)
			_selectedGearItems[type] = item
	_reloadSelectedGears()
	_reloadStats()
	_reloadSkins()
	_evolveTab.setExitCallback(func(): _totalStatContainer.reloadPower(true, 0.5))
	GameUtils.initPressableWidget(ui("_imgBtnSort"), _onBtnSortPressed)
	GameUtils.initPressableWidget(ui("_imgBtnQuickEquip"), _onBtnQuickEquipPressed)
	GameUtils.initPressableWidget(ui("_imgBtnMerge"), _onBtnMergePressed)
	GameUtils.initPressableWidget(ui("_imgBtnViewShop"), _onBtnViewShopPressed)
	GameUtils.initPressableWidget(_totalStatContainer, _onTotalStatContainerPressed)
	_initTabs()
	_updateRedDots()


func _initTabs() -> void:
	_btnTabGears.setTabName(Localization.text("txt_strength"))
	_btnTabSkins.setTabName(Localization.text("txt_skin"))
	_btnTabGears.setTabImgIcon("endless-boss-equip/icon_sucmanh.png")
	_btnTabSkins.setTabImgIcon("endless-boss-equip/icon_NgoaiTrang.png")
	_btnTabGears.setSelected(true)
	_btnTabSkins.setSelected(false)
	_btnTabGears.setPressCallback(_onBtnTabGearsPressed)
	_btnTabSkins.setPressCallback(_onBtnTabSkinsPressed)


## (already on the gears: nothing)
func _onBtnTabGearsPressed(_sender = null) -> void:
	pass


func _onBtnTabSkinsPressed(_sender = null) -> void:
	if _endlessBossLayer:
		_endlessBossLayer.gotoSkinTab()


func _ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var btn: Control = ui("_imgBtnQuickEquip")
	TextUtils.fitTextWidth(ui("_txtQuickEquip"), btn.size.x * 0.9)
	_adjust()
	# (the labels have their layout now)
	_btnTabGears.alignCenterIconName()
	_btnTabSkins.alignCenterIconName()
	var createCell := func():
		var item := EndlessBossGearItem.create()
		item.setUseEquippedState(true)
		item.setUseUpgradeState(true)
		item.setUseNewState(true)
		item.setPressedCallback(_onGearItemPressed)
		return item
	var updateCell := func(item, idx):
		var d = _gearsData[idx]
		item.setData(d.getType(), d)
	_grid = EndlessBossUi.Grid.new(ui("_tableViewGearItems"), CELL, createCell, updateCell)
	var maxCol := 5
	if _grid.fitsColumns(maxCol + 1, -2.5):
		maxCol += 1
	_grid.setMaxColumn(maxCol)
	_grid.setPaddingBottom(130)
	_gearsData = _inventory.getGears()
	_sortGearsData()
	_reloadTableView()


func setEndlessBossLayer(layer) -> void:
	super(layer)
	_evolveTab.setEndlessBossLayer(layer)


func setSelected(isSelected: bool) -> void:
	super(isSelected)
	if isSelected:
		reloadAll()
		_totalStatContainer.reloadPower(false)
		_evolveTab.visible = false
		_evolveTab.hideQuickEvolvePopup()
		if _endlessBossLayer:
			_endlessBossLayer.enableInfoIconCallback(_onInfoIconPressed)


func _onInfoIconPressed() -> void:
	EndlessBossEquipmentGuide.showPopup()


func reloadAll(isFullData: bool = false) -> void:
	_inventory.updateStats()
	if isFullData:
		_gearsData = _inventory.getGears()
		_updateRedDots()
	_reloadSelectedGears()
	_reloadStats()
	_reloadSkins()
	_sortGearsData()
	_reloadTableView()
	if _evolveTab.visible:
		_evolveTab.reloadAll(true)
	if is_instance_valid(_gearPopup):
		var gearData := _inventory.getGear(_gearPopup.getID())
		if gearData:
			_gearPopup.setData(gearData)


func _reloadSelectedGears() -> void:
	var selected := _inventory.getSelectedGears()
	for type in _selectedGearItems:
		_selectedGearItems[type].setData(type, selected.get(type))


func _reloadStats() -> void:
	_totalStatContainer.reloadStats()
	if is_instance_valid(_totalStatPopup):
		_totalStatPopup.updateData()


func _reloadSkins() -> void:
	_nodePlayerSkin.setSkins(_inventory.getSelectedSkinIDs())


func _adjust() -> void:
	var bgr: Control = ui("_imgBgrGearItems")
	# (setContentSize keeps the anchor point: these grow up from their bottom)
	EndlessBossSkinTab._setHeight(ui("_imgBgrGearItemsInside"), bgr.size.y - 95)
	EndlessBossSkinTab._setHeight(ui("_tableViewGearItems"), bgr.size.y - 125)
	EventUiUtils.setY(ui("_imgLine"), bgr.size.y - 3)
	EventUiUtils.setY(ui("_layoutBtnTabs"), bgr.size.y + 2)


func _onBtnSortPressed() -> void:
	_currentSortType = SortType.Type if _currentSortType == SortType.Rarity else SortType.Rarity
	_sortGearsData()
	_reloadTableView()


## (the button no longer shows the next sort: commented out in the JS)
func _sortGearsData() -> void:
	if not _currentSortType:
		_currentSortType = SortType.Rarity
	if _currentSortType == SortType.Rarity:
		EndlessBossUtils.sortGearsDataByRarity(_gearsData)
	else:
		EndlessBossUtils.sortGearsDataByType(_gearsData)


func _reloadTableView() -> void:
	if _grid:
		_grid.reloadData(_gearsData.size())
	(ui("_txtGearItemsEmpty") as Control).visible = _gearsData.is_empty()


## per type: highest level, then highest rarity; only the ones that change
func _onBtnQuickEquipPressed() -> void:
	var byType := {}
	for type in EndlessBossConfig.EBGear.getGameGearTypes():
		byType[type] = []
	for g in _gearsData:
		if byType.has(g.getType()):
			byType[g.getType()].append(g)
	var selected := _inventory.getSelectedGears()
	for type in byType:
		var gears: Array = byType[type]
		if gears.is_empty():
			continue
		gears.sort_custom(func(a, b):
			if a.getLevel() != b.getLevel():
				return a.getLevel() > b.getLevel()
			return a.getRarityType() > b.getRarityType())
		var best: EndlessBossGearData = gears[0]
		var current: EndlessBossGearData = selected.get(type)
		if not current or current.getID() != best.getID():
			_network.sendGearSelect(best.getID())
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(_totalStatContainer):
			_totalStatContainer.reloadPower(true))


func _onBtnMergePressed() -> void:
	(ui("_imgBtnMergeRedDot") as Control).visible = false
	_evolveTab.reloadAll(true)
	_evolveTab.visible = true


func _onBtnViewShopPressed() -> void:
	if _endlessBossLayer:
		_endlessBossLayer.gotoShopEquipmentTab()


func _updateRedDots() -> void:
	(ui("_imgBtnMergeRedDot") as Control).visible = _inventory.hasGearToEvolve()


func _onTotalStatContainerPressed() -> void:
	_totalStatPopup = EndlessBossTotalStatPopup.showPopup(self)


func _onGearItemPressed(item: EndlessBossGearItem) -> void:
	var data = item.getData()
	if data:
		data.setIsNew(false)
		item.updateNewState()
		if not is_instance_valid(_gearPopup):
			_gearPopup = EndlessBossGearPopup.showPopup(self, data)
			_gearPopup.setHideCallback(func():
				_gearPopup = null
				_totalStatContainer.reloadPower(true, 0.5))
	elif _endlessBossLayer:
		_endlessBossLayer.gotoShopEquipmentTab(item.getType())


func onGearSelectResponse(response) -> void:
	reloadAll()
	if is_instance_valid(_gearPopup):
		_gearPopup.onGearSelectResponse(response)


func onGearDeselectResponse(response) -> void:
	reloadAll()
	if is_instance_valid(_gearPopup):
		_gearPopup.onGearDeselectResponse(response)


func onGearChangeLevel(protoGear, isUpgrade: bool) -> void:
	reloadAll()
	if is_instance_valid(_gearPopup):
		_gearPopup.onGearChangeLevel(protoGear, isUpgrade)


func onGearEvolveResponse(response) -> void:
	reloadAll(true)
	_evolveTab.onGearEvolveResponse(response)


## no reset success popup here: the confirm popup already told the pearl recovered
func onGearUpgradeWithResetResponse(response) -> void:
	reloadAll()
	if is_instance_valid(_gearPopup):
		_gearPopup.onGearChangeLevel(response.upgradeGear, true)


func onGearPreviewResponse(response) -> void:
	_evolveTab.onGearPreviewResponse(response)


func onGearQuickEvolvePreviewResponse() -> void:
	_evolveTab.onGearQuickEvolvePreviewResponse()


func onGearQuickEvolveResponse(response) -> void:
	reloadAll(true)
	_evolveTab.onGearQuickEvolveResponse(response)


func onGearResetResponse(response) -> void:
	onGearChangeLevel(response.gear, false)
	var data := _inventory.getGear(int(response.gear.id))
	if data:
		var pearl := float(response.pearlReceived)
		EndlessBossResetSuccessPopup.showPopup(self, data, pearl, func():
			if _endlessBossLayer:
				_endlessBossLayer.animCollectItems([], EndlessBossUtils.createPearlAsItemArray(pearl)))


func onErrorResponse(_response) -> void:
	if is_instance_valid(_gearPopup):
		_gearPopup.setCloseEnabled(true)
