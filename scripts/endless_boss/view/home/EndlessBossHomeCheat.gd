## EndlessBossHomeCheat — ported from src/game/endless-boss/view/home/EndlessBossHomeCheat.js
## Dev tool of the boss home tab (EndlessBossHomeTab _btnTool, non-live only): play scale (EndlessBossUtils.PLAY_SCALE),
## pearl / flame / energy set (the difference to the inventory amount) or add (ENDLESSBOSSADDITEM;<id>;<n>), scenario
## (ENDLESSBOSSSCENARIO;<n>), all skins / clear skins (ENDLESSBOSSSKINS / ENDLESSBOSSCLEARSKINS), debug circles / path
## toggles, and the "add gear" sub-popup: a 4-column table of every gear type x rarity (preview gears), one selectable,
## "add" sends ENDLESSBOSSADDITEM;<gear item id>;1. Close (button / back) closes the sub-popup first.
class_name EndlessBossHomeCheat
extends PopupBehavior

const MAX_COL := 4
const CELL := Vector2(122, 125)

var _manager: EndlessBossManager = null
var _inventory: EndlessBossInventoryData = null
var _gearsData: Array = []
var _grid: EndlessBossUi.Grid = null
var _editBoxPlayScale: EditBox = null
var _editBoxPearl: EditBox = null
var _editBoxFlame: EditBox = null
var _editBoxEnergy: EditBox = null
var _editBoxScenario: EditBox = null


static func create() -> EndlessBossHomeCheat:
	var p := EndlessBossHomeCheat.new()
	p.syncAllChild(Ccs.EndlessBossHomeCheat)
	EndlessBossUi.preferOwnNodes(p)
	p._manager = EndlessBossManager.getInstance()
	p._inventory = p._manager.getData().getInventory()
	p._editBoxPlayScale = EditBox.new(p.ui("_editBoxPlayScale"))
	p._editBoxPearl = EditBox.new(p.ui("_editBoxPearl"))
	p._editBoxFlame = EditBox.new(p.ui("_editBoxFlame"))
	p._editBoxEnergy = EditBox.new(p.ui("_editBoxEnergy"))
	p._editBoxScenario = EditBox.new(p.ui("_editBoxScenario"))
	p._initPopup()
	p._initUI()
	p._initEvents()
	return p


func _ready() -> void:
	super()
	await get_tree().process_frame
	if is_inside_tree():
		_initTableView()


func _initUI() -> void:
	_editBoxPlayScale.setText(str(EndlessBossUtils.PLAY_SCALE))
	_editBoxScenario.setText("1")
	(ui("_popupAddGears") as Control).visible = false
	_updateBtnDebugCircles()
	_updateBtnDebugPath()


func _initEvents() -> void:
	_editBoxPlayScale.returnListener = _editBoxPlayScaleReturn
	_editBoxPearl.returnListener = func(): _setEditBoxTextInt(_editBoxPearl)
	_editBoxFlame.returnListener = func(): _setEditBoxTextInt(_editBoxFlame)
	_editBoxEnergy.returnListener = func(): _setEditBoxTextInt(_editBoxEnergy)
	_editBoxScenario.returnListener = _editBoxScenarioReturn

	GameUtils.initPressableWidget(ui("_btnPlayScaleSet"), _onPlayScaleSet)
	GameUtils.initPressableWidget(ui("_btnPearlSet"), func(): _sendItemSet(_editBoxPearl, ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL))
	GameUtils.initPressableWidget(ui("_btnFlameSet"), func(): _sendItemSet(_editBoxFlame, ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME))
	GameUtils.initPressableWidget(ui("_btnEnergySet"), func(): _sendItemSet(_editBoxEnergy, ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY))
	GameUtils.initPressableWidget(ui("_btnScenarioSet"), _onScenarioSet)

	GameUtils.initPressableWidget(ui("_btnPearlAdd"), func(): _sendItemAdd(_editBoxPearl, ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL))
	GameUtils.initPressableWidget(ui("_btnFlameAdd"), func(): _sendItemAdd(_editBoxFlame, ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME))
	GameUtils.initPressableWidget(ui("_btnEnergyAdd"), func(): _sendItemAdd(_editBoxEnergy, ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY))

	GameUtils.initPressableWidget(ui("_btnAddAllSkins"), func(): CheatModule.getInstance().sendCmd("ENDLESSBOSSSKINS"))
	GameUtils.initPressableWidget(ui("_btnClearAllSkins"), func(): CheatModule.getInstance().sendCmd("ENDLESSBOSSCLEARSKINS"))
	GameUtils.initPressableWidget(ui("_btnAddGear"), func(): (ui("_popupAddGears") as Control).visible = true)
	GameUtils.initPressableWidget(ui("_btnCloseAddGears"), func(): (ui("_popupAddGears") as Control).visible = false)
	GameUtils.initPressableWidget(ui("_btnAddGear2"), _onAddGear2)
	GameUtils.initPressableWidget(ui("_btnDebugCircles"), _onDebugCircles)
	GameUtils.initPressableWidget(ui("_btnDebugPath"), _onDebugPath)


func _editBoxPlayScaleReturn() -> void:
	var value := _getValueEditBox(_editBoxPlayScale)
	if value == 0:
		value = 0.7
	_editBoxPlayScale.setText(str(value))


func _editBoxScenarioReturn() -> void:
	var value := _getValueEditBoxInt(_editBoxScenario)
	if value <= 0:
		value = 1
	_editBoxScenario.setText(str(value))


func _setEditBoxTextInt(editBox: EditBox) -> void:
	editBox.setText(str(_getValueEditBoxInt(editBox)))


func _onPlayScaleSet() -> void:
	EndlessBossUtils.PLAY_SCALE = _getValueEditBox(_editBoxPlayScale)
	NotificationLayer.getInstance().notifyBot("CHEAT SUCCESSFUL")


func _onScenarioSet() -> void:
	CheatModule.getInstance().sendCmd("ENDLESSBOSSSCENARIO;%d" % _getValueEditBoxInt(_editBoxScenario))


## the difference to what the user has
func _sendItemSet(editBox: EditBox, itemID: int) -> void:
	var value := _getValueEditBoxInt(editBox) - int(_inventory.getCurrency(itemID))
	CheatModule.getInstance().sendCmd("ENDLESSBOSSADDITEM;%d;%d" % [itemID, value])


func _sendItemAdd(editBox: EditBox, itemID: int) -> void:
	CheatModule.getInstance().sendCmd("ENDLESSBOSSADDITEM;%d;%d" % [itemID, _getValueEditBoxInt(editBox)])


## parseFloat / parseInt of the text, 0 when it is not a number
func _getValueEditBox(editBox: EditBox) -> float:
	var t := editBox.getText().strip_edges()
	return t.to_float() if t.is_valid_float() or t.is_valid_int() else 0.0


func _getValueEditBoxInt(editBox: EditBox) -> int:
	var m := RegEx.create_from_string("^\\s*[-+]?\\d+").search(editBox.getText())
	return m.get_string().strip_edges().to_int() if m else 0


func _onAddGear2() -> void:
	for gear in _gearsData:
		if gear.isSelected():
			CheatModule.getInstance().sendCmd("ENDLESSBOSSADDITEM;%d;1" % gear.getItemID())
			return


func _onDebugCircles() -> void:
	EndlessBossUtils.USE_DEBUG_CIRCLES = not EndlessBossUtils.USE_DEBUG_CIRCLES
	_updateBtnDebugCircles()


func _updateBtnDebugCircles() -> void:
	(ui("_txtDebugCircles") as Label).text = "Debug circles: On" if EndlessBossUtils.getUseDebugCircles() else "Debug circles: Off"


func _onDebugPath() -> void:
	EndlessBossUtils.USE_DEBUG_PATH = not EndlessBossUtils.USE_DEBUG_PATH
	_updateBtnDebugPath()


func _updateBtnDebugPath() -> void:
	(ui("_txtDebugPath") as Label).text = "Debug path: On" if EndlessBossUtils.getUseDebugPath() else "Debug path: Off"


## @override: the add-gear sub-popup closes first
func _onBtnCloseClicked() -> void:
	var sub: Control = ui("_popupAddGears")
	if sub.visible:
		sub.visible = false
	else:
		super()


## ck.TableView of 4 columns (content centred, cells left aligned, margin filling the width), every type x rarity
func _initTableView() -> void:
	var createCell := func():
		var item := EndlessBossGearItem.create()
		item.setPressedCallback(_onGearItemPressed)
		item.setUseCheatState(true)
		return item
	var updateCell := func(item, idx):
		var d = _gearsData[idx]
		item.setData(d.getType(), d)
	_grid = EndlessBossUi.Grid.new(ui("_tableViewGears"), CELL, createCell, updateCell)
	_grid.setMaxColumn(MAX_COL)
	for rarity in range(1, 9):
		for type in range(1, 7):
			var gear = _inventory.createPreviewGearData(type, rarity)
			if gear != null:  # no gear config (endless boss info not received yet): no cell
				_gearsData.append(gear)
	_grid.reloadData(_gearsData.size())


func _onGearItemPressed(item: EndlessBossGearItem) -> void:
	var data = item.getData()
	if data == null:
		return
	if data.isSelected():
		data.setIsSelected(false)
	else:
		for gear in _gearsData:
			gear.setIsSelected(gear == data)
	_grid.reloadData(_gearsData.size())


## ck.EditBox of the layout (_layoutEditBoxBackground / _layoutEditBoxText/_txtEditBoxTextDisplay): a LineEdit over
## the box takes the typing, the display label shows the text; Enter / focus lost = the return listener
class EditBox extends RefCounted:
	var edit: LineEdit = null
	var display: Label = null
	var returnListener: Callable = Callable()

	func _init(box: Control) -> void:
		display = box.get_node_or_null("_layoutEditBoxText/_txtEditBoxTextDisplay") as Label
		edit = LineEdit.new()
		edit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		edit.flat = true
		edit.add_theme_color_override("font_color", Color(1, 1, 1, 0))
		edit.add_theme_color_override("caret_color", Color(1, 1, 1, 0.8))
		edit.text_changed.connect(func(t): _show(t))
		edit.text_submitted.connect(func(_t): _onReturn())
		edit.focus_exited.connect(_onReturn)
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(edit)

	func _onReturn() -> void:
		if returnListener.is_valid():
			returnListener.call()

	func _show(t: String) -> void:
		if display:
			display.text = t

	func getText() -> String:
		return edit.text

	func setText(t: String) -> void:
		edit.text = t
		_show(t)
