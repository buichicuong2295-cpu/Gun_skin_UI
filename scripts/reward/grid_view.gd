## GridView — ported from src/ui/GridView.js
## Lays same-size cells out in rows / columns (size of the first cell = cell size). Cells are zero-size nodes whose
## origin is their centre (ItemCell); getContentSize() of the cell gives its Cocos size.
## The grid itself is a Control whose size is the grid size; place it with UIUtils.setCocosPosition (anchor 0.5, 0.5).
class_name GridView
extends Control

var _maxColumn := 5
var _margin := 15.0
var _cellWidth := 150.0
var _cellHeight := 150.0
var _nCols := 0
var _widgets: Array = []
var _delegate: Object = null


static func create(maxColumn: int = 5) -> GridView:
	var g := GridView.new()
	g._maxColumn = maxColumn
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func setCellSize(width: float, height: float) -> void:
	_cellWidth = width
	_cellHeight = height


func setMargin(margin: float) -> void: _margin = margin
func getMargin() -> float: return _margin
func setMaxColumn(maxColumn: int) -> void: _maxColumn = maxColumn
func getMaxColumn() -> int: return _maxColumn
func getCells() -> Array: return _widgets
func setDelegate(delegate: Object) -> void: _delegate = delegate


func setCells(widgets, ignoreAction: bool = false) -> void:
	_removeWidgets()
	if widgets == null or widgets.is_empty() or _maxColumn < 1:
		return
	_updateCellSize(widgets[0])
	_updateSize(widgets.size())
	_addWidgets(widgets, ignoreAction)


func addCell(widget: Node, ignoreAction: bool = false) -> void:
	if not is_instance_valid(widget):
		return
	var widgets := _widgets.duplicate()
	widgets.append(widget)
	for w in _widgets:
		if is_instance_valid(w) and w.get_parent() == self:
			remove_child(w)
	_widgets = []
	_updateCellSize(widgets[0])
	_updateSize(widgets.size())
	_addWidgets(widgets, ignoreAction)


func _removeWidgets() -> void:
	for c in get_children():
		c.queue_free()
	_widgets = []


static func _cellSize(widget) -> Vector2:
	if widget.has_method("getContentSize"):
		return widget.getContentSize()
	return (widget as Control).size if widget is Control else Vector2.ZERO


func _updateCellSize(widget) -> void:
	if not widget:
		return
	var s := _cellSize(widget)
	_cellWidth = s.x * widget.scale.x
	_cellHeight = s.y * widget.scale.y


func _updateSize(nWidgets: int) -> void:
	var nRows := ceili(float(nWidgets) / _maxColumn)
	var nCols: int = _maxColumn if nWidgets > _maxColumn else nWidgets
	var width := nCols * _cellWidth + (nCols + 1) * _margin
	var height := nRows * _cellHeight + (nRows + 1) * _margin
	_nCols = nCols
	# setContentSize keeps the anchor point (0.5, 0.5)
	var c := position + pivot_offset
	size = Vector2(width, height)
	pivot_offset = size * 0.5
	position = c - pivot_offset


func _addWidgets(widgets: Array, ignoreAction: bool) -> void:
	var index := 0
	var duration := 0.1
	var delay := 0.0
	for widget in widgets:
		if not widget:
			continue
		var row := index / _nCols
		var col := index % _nCols
		var x := (col + 0.5) * _cellWidth + (col + 1) * _margin
		var y := size.y - (row + 0.5) * _cellHeight - (row + 1) * _margin
		if widget.get_parent():
			widget.get_parent().remove_child(widget)
		add_child(widget)
		widget.position = Vector2(x, size.y - y)  # cell origin = centre
		index += 1
		_widgets.append(widget)
		delay = index * 0.1
		widget.set_meta(&"__gridBaseScale", widget.scale.x)
		if not ignoreAction:
			_scaleInCell(widget, duration, delay)
	var t := create_tween()
	t.tween_interval(duration * 2 + delay)
	t.tween_callback(_onCellsLoadDone)


func _onCellsLoadDone() -> void:
	if _delegate and _delegate.has_method("onGridLoadCellsDone"):
		_delegate.onGridLoadCellsDone(self)


func clear() -> void:
	_removeWidgets()


func reactionInit() -> void:
	var index := 0
	for widget in _widgets:
		if widget:
			index += 1
			_scaleInCell(widget, 0.1, index * 0.1)


func _scaleInCell(widget: CanvasItem, duration: float, delay: float) -> void:
	RewardActions.stop(widget)
	var base: float = widget.get_meta(&"__gridBaseScale", widget.scale.x)
	widget.scale = Vector2(base, base)
	RewardActions.scaleIn(widget, duration, delay, 0.2)
