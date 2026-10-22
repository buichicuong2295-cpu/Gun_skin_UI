## CollapseHelper — ported from src/game/cheat/views/CollapseHelper.js
## A header row of the cheat menu list toggles its content block (tap the header): collapsed = content hidden
## (the ScrollList skips hidden items, like height 0 + refreshView), _imgExpand / _imgCollapse arrows follow.
## Header taps go through CheatMenuUtils.onTap (ignores drags of the list).
class_name CollapseHelper
extends RefCounted

var _header: Control = null
var _content: Control = null
var _container: ScrollList = null
var _imgExpand: Control = null
var _imgCollapse: Control = null
var _isCollapsed := false


static func create(header: Control, content: Control, container: ScrollList) -> CollapseHelper:
	var h := CollapseHelper.new()
	h._setup(header, content, container)
	return h


func _setup(header: Control, content: Control, container: ScrollList) -> void:
	_header = header
	_content = content
	_container = container
	if header == null or content == null:
		return
	_imgExpand = header.get_node_or_null("_imgExpand")
	_imgCollapse = header.get_node_or_null("_imgCollapse")
	CheatMenuUtils.onTap(header, _onHeaderPressed)
	collapse()


func _onHeaderPressed() -> void:
	if _isCollapsed:
		expand()
	else:
		collapse()


func isCollapsed() -> bool:
	return _isCollapsed


func expand() -> CollapseHelper:
	_isCollapsed = false
	_content.visible = true
	_refresh()
	if _imgCollapse:
		_imgCollapse.visible = false
	if _imgExpand:
		_imgExpand.visible = true
	return self


func collapse() -> CollapseHelper:
	_isCollapsed = true
	_content.visible = false
	_refresh()
	if _imgCollapse:
		_imgCollapse.visible = true
	if _imgExpand:
		_imgExpand.visible = false
	return self


## ListView.refreshView
func _refresh() -> void:
	if _container and _container.is_inside_tree():
		_container._relayout.call_deferred()
