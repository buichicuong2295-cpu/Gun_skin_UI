## EndlessBossRankingSkin — ported from src/game/endless-boss/view/ranking/EndlessBossRankingSkin.js
## Another player's skins by category (gun skin / wings / trail), 3 columns, read only.
class_name EndlessBossRankingSkin
extends BaseNode

const CELL := Vector2(141, 195)

var _userInfo: EndlessBossOtherUserInfo = null
var _categories: Array = []
var _selectableCategories: Array = []
var _btns: Array = []
var _currentCategory: String = ItemConstants.CATEGORY.NONE
var _skinsData: Array = []
var _grid: EndlessBossUi.Grid = null


static func adoptFrom(placeholder: Control) -> EndlessBossRankingSkin:
	var s := EndlessBossRankingSkin.new()
	EventUiUtils.adopt(s, placeholder)
	var C := ItemConstants.CATEGORY
	s._categories = [C.GUN_SKIN, C.WING, C.TRAIL]
	s._selectableCategories = [C.GUN_SKIN, C.WING, C.TRAIL]
	s._currentCategory = s._categories[0]
	return s


## the buttons and the table need the laid out node
func _ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_initButtons()
	_initTableView()
	if _userInfo:
		activeTabCategory(_currentCategory)


func _initTableView() -> void:
	var createCell := func():
		var holder := Control.new()
		holder.size = CELL
		holder.custom_minimum_size = CELL
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		var item := EndlessBossSkinTabItem.new()
		item.setSkinTab(self)
		item.position = CELL * 0.5
		holder.add_child(item)
		holder.set_meta(&"item", item)
		return holder
	var updateCell := func(holder, idx):
		if idx < _skinsData.size():
			holder.get_meta(&"item").setInfo(_skinsData[idx], idx, self)
	_grid = EndlessBossUi.Grid.new(ui("_tableViewSkins"), CELL, createCell, updateCell)
	_grid.setMaxColumn(3, 6.0)
	_grid.list.separation = 12
	_grid.setPaddingBottom(130)


func _initButtons() -> void:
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
	var total := 10.0 * (_btns.size() - 1)
	for b in _btns:
		total += b.getWidth()
	var x := pnl.size.x * 0.5 - total * 0.5
	for b in _btns:
		b.position = Vector2(x, pnl.size.y)
		x += b.getWidth() + 10


func activeTabCategory(category: String) -> void:
	_currentCategory = category
	if _grid and not _skinsData.is_empty():
		_grid.list._scroll_offset = 0
	_reloadSkins()
	for btn in _btns:
		btn.activate(btn.getCategory() == category)


func updateUserInfo(userInfo: EndlessBossOtherUserInfo) -> void:
	_userInfo = userInfo
	if userInfo:
		activeTabCategory(_currentCategory)


func _reloadSkins() -> void:
	if not _userInfo:
		return
	_skinsData = []
	for skin in _userInfo.getSkins():
		var config := ItemsManager.getInstance().getItemConfig(skin.getId())
		if config and config.getCategory() == _currentCategory:
			_skinsData.append(skin)
	if _grid:
		_grid.reloadData(_skinsData.size())
	(ui("_txtEmpty") as Control).visible = _skinsData.size() < 1


## the cells' tips (EndlessBossSkinTabItem asks its skin tab)
func showTip(_p: Vector2, _s: String) -> void:
	pass


func hideTip() -> void:
	pass
