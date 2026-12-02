## InventoryTabUI — ported from src/game/inventory/view/InventoryTabUI.js (+ CKTableViewDelegate grid of TableView.js)
## Drives the `_tab` sub-layout (Ccs.InventoryTabUI instanced inside a tab layout): container frame, category buttons
## (InventoryTabButtonUI) and a grid of InventoryItemUI (cc.TableView -> ScrollList of rows: slot height + dy, cells
## laid out like CKTableViewDelegate.align, left aligned when a row is not full).
## The `_tab` node's origin is the container's bottom centre (Cocos anchor (0.5, 0)).
class_name InventoryTabUI
extends RefCounted

const DX := 10.0
const DY := 10.0

var _root: Control = null  # the `_tab` instance
var _imgContainer: Control = null
var _pnlBtns: Control = null
var _scroll: ScrollList = null
## the equipable tabs the skin prototype shows: gun skins, wings and bullet trails
const PROTOTYPE_CATEGORIES := [ItemConstants.CATEGORY.GUN_SKIN, ItemConstants.CATEGORY.WING, ItemConstants.CATEGORY.TRAIL]
var _group: String = ItemConstants.GROUP.NONE
var _categories: Array = []
var _currentCategory: String = ItemConstants.CATEGORY.NONE
var _btns: Array = []  # InventoryTabButtonUI
var _itemsData: Array = []  # ItemData
var _infos: Array = []
var _cells: Array = []  # InventoryItemUI
var _numColumns := 4
var _cellScale := 1.0  # the skin preview draws smaller cards (see setCellScale)
var _delegate = null


func _init(root: Control) -> void:
	_root = root
	_imgContainer = root.get_node("_imgContainer")
	_pnlBtns = _imgContainer.get_node("_pnlBtns")
	_pnlBtns.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_pnlBtns, true, true)
	_imgContainer.move_child(_pnlBtns, -1)  # setLocalZOrder(2)
	var sv := _imgContainer.get_node("_scrollView") as Control
	sv.visible = false  # replaced by the table view (removeFromParent)
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_imgContainer.add_child(_scroll)
	_imgContainer.move_child(_scroll, _pnlBtns.get_index())
	_layoutScroll(sv.position, sv.size)


## setPanelSize(width, height): the buttons row (if any) is taken from the height; table 30 px under the top,
## 10 px above the bottom; columns = floor(view width / (cell width + 10))
func setPanelSize(width: float, height: float) -> Vector2:
	if _pnlBtns.visible:
		height -= _pnlBtns.size.y
	_imgContainer.offset_left = -width * 0.5
	_imgContainer.offset_right = width * 0.5
	_imgContainer.offset_top = -height
	_imgContainer.offset_bottom = 0
	_pnlBtns.size.x = width - 30
	_pnlBtns.position = Vector2(15, -_pnlBtns.size.y)  # (15, container height): on top of the container
	_layoutScroll(Vector2(0, 30), Vector2(width, height - 40))
	return Vector2(width, height)


func _layoutScroll(pos: Vector2, sz: Vector2) -> void:
	_scroll.position = pos
	_scroll.size = sz
	_numColumns = maxi(1, floori(sz.x / (InventoryItemUI.SIZE.x + DX)))


func getTabSize() -> Vector2:
	return Vector2(_imgContainer.offset_right - _imgContainer.offset_left, _imgContainer.offset_bottom - _imgContainer.offset_top)


func setGroup(group: String) -> void:
	_group = group
	if group == ItemConstants.GROUP.EQUIPABLE:
		_categories = [ItemConstants.CATEGORY.GUN_SKIN, ItemConstants.CATEGORY.WING, ItemConstants.CATEGORY.HUD,
			ItemConstants.CATEGORY.TRAIL, ItemConstants.CATEGORY.GEM, ItemConstants.CATEGORY.SHIELD]
		if PrototypeQA.enabled():
			_categories = PROTOTYPE_CATEGORIES.duplicate()
	syncTabs()


## The skin preview shows only some categories (wings and bullet trails): call before reload().
func setCategories(categories: Array) -> void:
	_categories = categories.duplicate()
	syncTabs()


## Draws the cards smaller (0.7 = 30% smaller) with more of them per row: call before reload().
func setCellScale(scale: float) -> void:
	_cellScale = scale
	_numColumns = maxi(1, int(4.0 / scale))


func syncTabs() -> void:
	_btns = []
	for c in _pnlBtns.get_children():
		c.queue_free()
	if _categories.is_empty():
		_pnlBtns.visible = false
		return
	var x := 0.0
	for i in _categories.size():
		var category: String = _categories[i]
		var button := InventoryTabButtonUI.new()
		_pnlBtns.add_child(button)
		button.setText(InventoryUtils.getCategoryName(category))
		button.setCategory(category)
		button.position = Vector2(x, _pnlBtns.size.y)  # anchor (0, 0) at (x, 0)
		x += button.getWidth() + 5
		button.setCallback(activeTabCategory.bind(category))
		button.activate(i == 0)
		if i == 0:
			button.setType(InventoryTabButtonUI.TYPE_LEFT)
		elif i == _categories.size() - 1:
			button.setType(InventoryTabButtonUI.TYPE_RIGHT)
		else:
			button.setType(InventoryTabButtonUI.TYPE_MIDDLE)
		_btns.append(button)
	_currentCategory = _categories[0]
	_pnlBtns.visible = true


func reload(items: Array) -> void:
	_itemsData = items
	var infos := []
	for itemData in items:
		if itemData == null or not checkItem(itemData):
			continue
		var config := ItemsManager.getInstance().getItemConfig(itemData.getId())
		if config == null:
			continue
		if _currentCategory != ItemConstants.CATEGORY.NONE and config.getCategory() != _currentCategory:
			continue
		infos.append(itemData)
	_infos = infos
	reloadData()


## rows of _numColumns cells (slot height + DY), DY on top of each slot
func reloadData() -> void:
	if not _scroll.is_inside_tree():
		reloadData.call_deferred()
		return
	_scroll.clear_items()
	_cells = []
	var w := _scroll.size.x
	var rows := ceili(float(_infos.size()) / _numColumns)
	for r in rows:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(w, InventoryItemUI.SIZE.y * _cellScale + DY)
		row.size = row.custom_minimum_size
		_scroll.add_item(row)
		var rowCells := []
		for c in _numColumns:
			var i := r * _numColumns + c
			if i >= _infos.size():
				break
			var cell := InventoryItemUI.new()
			row.add_child(cell)
			cell.setInfo(_infos[i], i, self)
			cell.scale = Vector2.ONE * _cellScale
			rowCells.append(cell)
			_cells.append(cell)
		_align(row, rowCells)


## CKTableViewDelegate.align: full rows centred, the last row left aligned on the full row's grid
func _align(row: Control, cells: Array) -> void:
	var cellW := InventoryItemUI.SIZE.x * _cellScale
	var dx := cellW + DX
	var fullWidth := cellW * _numColumns + DX * (_numColumns - 1)
	var bx := row.size.x * 0.5 - fullWidth * 0.5 + cellW * 0.5
	var cy := DY + InventoryItemUI.SIZE.y * _cellScale * 0.5  # slot centred in the bottom SIZE.y of the row
	for i in cells.size():
		(cells[i] as Control).position = Vector2(bx + dx * i, cy)


func checkItem(_item: ItemData) -> bool:
	return true


func getCurrentItemUIs() -> Array:
	return _cells.filter(func(c): return is_instance_valid(c))


func getItem(itemId: int) -> InventoryItemUI:
	for item in getCurrentItemUIs():
		if item.getId() == itemId:
			return item
	return null


func selectItem(itemId: int) -> void:
	for item in getCurrentItemUIs():
		item.select(item.getId() == itemId)


func activeTabCategory(category: String) -> void:
	if PrototypeQA.enabled() and _group == ItemConstants.GROUP.EQUIPABLE and not PROTOTYPE_CATEGORIES.has(category):
		return
	if _currentCategory == category:
		return
	_currentCategory = category
	reload(_itemsData)
	show()
	for btn in _btns:
		btn.activate(btn.getCategory() == category)
	if _delegate and _delegate.has_method(&"reloadTrialState"):
		_delegate.reloadTrialState()


func setDelegate(d) -> void:
	_delegate = d


func show() -> void:
	var items := getCurrentItemUIs()
	for i in items.size():
		items[i].show_item(i * 0.05)


func isScrolling() -> bool:
	return _scroll._drag_active or _scroll._inertia_active
