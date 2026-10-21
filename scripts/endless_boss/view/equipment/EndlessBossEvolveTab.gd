## EndlessBossEvolveTab — ported from src/game/endless-boss/view/equipment/EndlessBossEvolveTab.js
## Merge 3 similar gears (type + rarity) into the next rarity: the 3 chosen slots, the result preview (max level,
## max stats), the batteries / hint of what is missing, merge, quick merge; the success / fail popups in place.
class_name EndlessBossEvolveTab
extends BaseNode

const NAME := "EndlessBossEvolveTab"
const REQUIRED_GEARS := 3
const CELL := Vector2(122, 125)

var _inventory: EndlessBossInventoryData = null
var _network: EndlessBossNetworkHandler = null
var _endlessBossLayer = null
var _quickEvolvePopup = null
var _gearsData: Array = []
var _chosenGearItems: Array = []
var _resultGearItem: EndlessBossGearItem = null
var _cntChosenGears := 0
var _evolvedGearData: EndlessBossGearData = null
var _imgBatteries: Array = []
var _statItems: Array = []
var _statItemMaxLevel: EndlessBossStatItem = null
var _successPopup: EndlessBossEvolveResultPopup = null
var _failPopup: EndlessBossEvolveResultPopup = null
var _grid: EndlessBossUi.Grid = null
var _exitCallback: Callable = Callable()


static func adoptFrom(placeholder: Control) -> EndlessBossEvolveTab:
	var t := EndlessBossEvolveTab.new()
	EventUiUtils.adopt(t, placeholder)
	EndlessBossUi.preferOwnNodes(t)
	t._initTab()
	return t


func _initTab() -> void:
	var mgr := EndlessBossManager.getInstance()
	_inventory = mgr.getData().getInventory()
	_network = mgr.getNetwork()
	_statItems = [EndlessBossStatItem.adoptFrom(ui("_statItem1"), 6), EndlessBossStatItem.adoptFrom(ui("_statItem2"), 6)]
	_statItemMaxLevel = EndlessBossStatItem.adoptFrom(ui("_statItemMaxLevel"), 6)
	_chosenGearItems = [EndlessBossGearItem.adoptFrom(ui("_chosenGearItem1")), EndlessBossGearItem.adoptFrom(ui("_chosenGearItem2")),
		EndlessBossGearItem.adoptFrom(ui("_chosenGearItem3"))]
	for item in _chosenGearItems:
		_initGearItem(item)
	_resultGearItem = EndlessBossGearItem.adoptFrom(ui("_resultGearItem"))
	_resultGearItem.visible = false
	(ui("_imgResultTooltip") as Control).visible = false
	_imgBatteries = [ui("_imgBattery1"), ui("_imgBattery2"), ui("_imgBattery3")]
	for b in _imgBatteries:
		b.visible = false
	(ui("_imgBtnMerge") as Control).visible = false
	(ui("_imgQuickMergeTooltip") as Control).visible = false
	_successPopup = EndlessBossEvolveResultPopup.adoptFrom(ui("_successPopup"), true)
	_failPopup = EndlessBossEvolveResultPopup.adoptFrom(ui("_failPopup"), false)
	_successPopup.setEvolveTab(self)
	_failPopup.setEvolveTab(self)
	GameUtils.initPressableWidget(ui("_imgBtnExit"), _onBtnExitPressed)
	GameUtils.initPressableWidget(ui("_imgBtnMerge"), _onBtnMergePressed)
	GameUtils.initPressableWidget(ui("_imgBtnQuickMerge"), _onBtnQuickMergePressed)
	_updateMergeProgress()
	_updateQuickEvolve(false)


## the list is built once the layout has its size
func _ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_adjust()
	var createCell := func():
		var item := EndlessBossGearItem.create()
		_initGearItem(item)
		item.visible = true
		item.setUseEvolveState(true)
		return item
	var updateCell := func(item, idx):
		var d = _gearsData[idx]
		item.setData(d.getType(), d)
	_grid = EndlessBossUi.Grid.new(ui("_tableViewGearItems"), CELL, createCell, updateCell)
	var maxCol := 5
	if _grid.fitsColumns(maxCol + 1, -2.5):
		maxCol += 1
	_grid.setMaxColumn(maxCol)
	_grid.setPaddingBottom(125)
	_grid.reloadData(_gearsData.size())


func _initGearItem(item: EndlessBossGearItem) -> void:
	item.visible = false
	item.setPressedCallback(_onGearItemPressed)


func setEndlessBossLayer(layer) -> void: _endlessBossLayer = layer


func reloadAll(isFullData: bool = false) -> void:
	if isFullData:
		_gearsData = _inventory.getGears()
	_cntChosenGears = 0
	for g in _gearsData:
		g.setIsEvolveChosen(false)
	for item in _chosenGearItems:
		item.setData(0, null)
	_reloadData()
	_updateResultTooltip()
	_updateMergeProgress()
	_updateQuickEvolve(true)


func _adjust() -> void:
	var bgr: Control = ui("_imgBgrGearItems")
	(ui("_imgBgrGearItemsInside") as Control).size.y = bgr.size.y - 95
	(ui("_tableViewGearItems") as Control).size.y = bgr.size.y - 125


func _reloadData() -> void:
	_gearsData = _gearsData.filter(func(g): return not g.isMaxRarity())
	EndlessBossUtils.sortGearsDataByRarity(_gearsData)
	var chosenGear: EndlessBossGearData = null
	for item in _chosenGearItems:
		var data = item.getData()
		if not data:
			item.visible = false
			continue
		if not data.isEvolveChosen():
			item.setData(0, null)
			item.visible = false
		if item.getData():
			chosenGear = item.getData()
	for g in _gearsData:
		g.setIsEvolveEnabled(EndlessBossUtils.isSimilarGear(chosenGear, g) if chosenGear else true)
	if _grid:
		_grid.reloadData(_gearsData.size())


func setExitCallback(cb: Callable) -> void: _exitCallback = cb


func _onBtnExitPressed() -> void:
	visible = false
	if _exitCallback.is_valid():
		_exitCallback.call()


func _onBtnMergePressed() -> void:
	_network.sendGearEvolve(_chosenGearItems.map(func(i): return i.getID()))


func _onBtnQuickMergePressed() -> void:
	if _inventory.hasGearToEvolve():
		if not is_instance_valid(_quickEvolvePopup):
			_quickEvolvePopup = EndlessBossQuickEvolvePopup.showPopup(self)
			_quickEvolvePopup.setHideCallback(func(): _quickEvolvePopup = null)
	else:
		EndlessBossUi.showThenHideTooltip(ui("_imgQuickMergeTooltip"))


func _onGearItemPressed(item: EndlessBossGearItem) -> void:
	var data = item.getData()
	if not data:
		return
	if not data.isEvolveChosen():
		if not _isValidChosenGear(item):
			return
		data.toggleIsEvolveChosen()
		var chosenItem = null
		for c in _chosenGearItems:
			if not c.getData():
				chosenItem = c
				break
		if chosenItem:
			chosenItem.setData(data.getType(), data)
			chosenItem.visible = true
			_cntChosenGears += 1
			if _cntChosenGears == 1:
				for s in _statItems:
					s.visible = false
				_evolvedGearData = _inventory.getTempEvolvedGear(data)
				if _evolvedGearData:
					var isSent := _network.sendGearPreviewOne(_evolvedGearData.getType(), _evolvedGearData.getRarityType(), NAME)
					if not isSent:
						onGearPreviewFromCache()
	else:
		data.toggleIsEvolveChosen()
		_cntChosenGears -= 1
	_reloadData()
	if _evolvedGearData and _cntChosenGears > 0:
		var maxLevel := 0
		for c in _chosenGearItems:
			if c.getData():
				maxLevel = maxi(maxLevel, c.getData().getLevel())
		_evolvedGearData.setLevel(maxLevel)
		_resultGearItem.setData(_evolvedGearData.getType(), _evolvedGearData)
	_updateResultTooltip()
	_updateMergeProgress()


func _firstChosen():
	for c in _chosenGearItems:
		if c.getData():
			return c
	return null


func _isValidChosenGear(item: EndlessBossGearItem) -> bool:
	var data = item.getData()
	if not data:
		return false
	if _cntChosenGears == 0:
		return true
	if _cntChosenGears >= REQUIRED_GEARS:
		return false
	var chosen = _firstChosen()
	return chosen != null and EndlessBossUtils.isSimilarGear(chosen.getData(), data)


func _updateResultTooltip() -> void:
	var chosen = _firstChosen()
	if not chosen or not _evolvedGearData:
		_resultGearItem.visible = false
		(ui("_imgResultTooltip") as Control).visible = false
		return
	_resultGearItem.visible = true
	(ui("_imgResultTooltip") as Control).visible = true
	_statItemMaxLevel.setData(EndlessBossConfig.EBStat.getMaxLevelConfig(), chosen.getData().getMaxLevel(), _evolvedGearData.getMaxLevel())


func _updateMergeProgress() -> void:
	if _canMerge():
		for b in _imgBatteries:
			b.visible = true
		(ui("_imgMergeTooltip") as Control).visible = false
		(ui("_imgBtnMerge") as Control).visible = true
		return
	(ui("_imgMergeTooltip") as Control).visible = true
	(ui("_imgBtnMerge") as Control).visible = false
	var chosen = _firstChosen()
	var remainGears := REQUIRED_GEARS - _cntChosenGears
	var evolveCost: float = chosen.getData().getEvolveCostPearl() if chosen else 0.0
	var hasEnoughPearl := _inventory.getPearl() >= evolveCost
	var remainPearl := evolveCost - _inventory.getPearl()
	for i in _imgBatteries.size():
		_imgBatteries[i].visible = i < _cntChosenGears
	var s := ""
	if _cntChosenGears == 0:
		s = Localization.text("txt_endless_boss_evolve_need_1")
	elif _cntChosenGears < REQUIRED_GEARS:
		s = Localization.text("txt_endless_boss_evolve_need_2" if not hasEnoughPearl else "txt_endless_boss_evolve_need_3")
	elif not hasEnoughPearl:
		s = Localization.text("txt_endless_boss_evolve_need_4")
	s = s.replace("@color@", "#E9781C").replace("{gearAmount}", MeowUtils.formatNumber(remainGears, 13))
	if not hasEnoughPearl:
		var pearlCost := "<stroke = 1;#000000><shadow = 0;-1;#000000>%s</shadow></stroke>" % MeowUtils.formatNumber(remainPearl, 4) \
			+ EndlessBossUtils.richImage(EndlessBossUtils.getPearlImgPath(), 0.3)
		s = s.replace("{pearlCost}", pearlCost)
	EndlessBossUi._setText(ui("_txtMergeTooltip"), HtmlText.richTextStrToHtmlStr(s))


func _canMerge() -> bool:
	var chosen = _firstChosen()
	if not chosen:
		return false
	return _cntChosenGears >= REQUIRED_GEARS and _inventory.getPearl() >= chosen.getData().getEvolveCostPearl()


func _updateQuickEvolve(isSendPreview: bool) -> void:
	var hasGearToEvolve := _inventory.hasGearToEvolve()
	GameUtils.setGrayScaleEnabled(ui("_imgBtnQuickMerge"), not hasGearToEvolve)
	if hasGearToEvolve and isSendPreview:
		_network.sendGearQuickEvolvePreview()


func hideQuickEvolvePopup() -> void:
	if is_instance_valid(_quickEvolvePopup):
		_quickEvolvePopup.hide_popup()


func onGearEvolveResponse(response) -> void:
	reloadAll(true)
	(ui("_layoutMain") as Control).visible = false
	var outputGear := _inventory.getGear(int(response.outputGear.id))
	var normalRewards := EndlessBossUtils.createPearlAsItemArray(float(response.pearlReceived))
	if response.isSuccess:
		_successPopup.setSuccessData(outputGear, float(response.pearlReceived))
		_successPopup.setHideCallback(func():
			(ui("_layoutMain") as Control).visible = true
			if _endlessBossLayer:
				_endlessBossLayer.animCollectItems([outputGear], normalRewards))
		_successPopup.showResult()
		Sound.playSoundEffect(SoundEffects.endless_boss_gear_evolve)
	else:
		var brokenGears := []
		for gearID in response.inputGearIDs:
			var gear := _inventory.getEvolveInputGears(int(gearID))
			if gear and outputGear and int(gearID) != outputGear.getID():
				brokenGears.append(gear)
		_failPopup.setFailData(brokenGears, outputGear, float(response.pearlReceived))
		_failPopup.setHideCallback(func():
			(ui("_layoutMain") as Control).visible = true
			if _endlessBossLayer:
				_endlessBossLayer.animCollectItems([], normalRewards))
		_failPopup.showResult()


func onGearPreviewResponse(response) -> void:
	if response.uiKey != NAME:
		return
	onGearPreviewFromCache()


func onGearPreviewFromCache() -> void:
	if not _evolvedGearData:
		return
	for s in _statItems:
		s.visible = false
	var maxBuffs := _inventory.getPreviewedGearMaxBuffs(_evolvedGearData.getType(), _evolvedGearData.getRarityType())
	for i in mini(maxBuffs.size(), _statItems.size()):
		_statItems[i].setData(EndlessBossConfig.EBStat.getConfig(maxBuffs[i].type), float(maxBuffs[i].value), 0, true)
		_statItems[i].visible = true


func onGearQuickEvolvePreviewResponse() -> void:
	if is_instance_valid(_quickEvolvePopup):
		_quickEvolvePopup.reloadData()


func onGearQuickEvolveResponse(response) -> void:
	reloadAll(true)
	(ui("_layoutMain") as Control).visible = false
	var gearsData := []
	for protoGear in response.outputGears:
		var g := _inventory.getGear(int(protoGear.id))
		if g:
			gearsData.append(g)
	var normalRewards := EndlessBossUtils.createPearlAsItemArray(float(response.pearlReceived))
	var popup := EndlessBossQuickEvolvePopup.showResultPopup(self, gearsData, normalRewards)
	popup.setHideCallback(func():
		(ui("_layoutMain") as Control).visible = true
		if _endlessBossLayer:
			_endlessBossLayer.animCollectItems(gearsData, normalRewards))
	Sound.playSoundEffect(SoundEffects.endless_boss_gear_evolve)
