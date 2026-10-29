## GuiRoomLayoutFeature — ported from src/game/room/ui/layout/GuiRoomLayoutFeature.js (layout Ccs.FreemodeFeatureLayout):
## the column of feature icons on the left edge of the room (offers, quest, lucky star, event icons, guild quest ...).
## Other modules add their icon with RoomScene.instance.addFeatureNode(node, preferred): folded, only the preferred
## icons show; the arrow at the bottom unfolds it (when more than 2 icons). Rows of 90 px, the icons centred at x 50.
## An icon may span several rows (getNIcons(), e.g. the offer container) and call setOnIconHideCallback's callback
## when it hides. The node's origin is the left edge, middle of the column.
class_name GuiRoomLayoutFeature
extends BaseNode

const ROW_H := 90.0
const COL_W := 100.0

var _isShown := false
var _isMoving := false
var _featureNodes: Array = []  # Node2D / Control, centred on their origin
var _preferred: Dictionary = {}  # node -> true
var _padding := 0.0
var _onLayoutChange := Callable()
var _layoutRoot: Control
var _layoutInner: Control
var _layoutItems: Control
var _layoutToggle: Control
var _imgArrow: Control


static func create() -> GuiRoomLayoutFeature:
	return GuiRoomLayoutFeature.new()


func _init() -> void:
	super()
	name = "_featureLayout"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Ccs.FreemodeFeatureLayout)
	_layoutRoot = ui("_layoutRoot")
	_layoutInner = ui("_layoutInner")
	_layoutItems = ui("_layoutItems")
	_layoutToggle = ui("_layoutToggle")
	_imgArrow = ui("_imgArrow")
	# top-left anchors for layoutNodes, keeping the layout's rect (its parent has no size before the tree: the rect
	# from the inner panel's fixed size)
	var innerSize := _layoutInner.size
	var itemsPos := Vector2(_layoutItems.anchor_left, _layoutItems.anchor_top) * innerSize
	var itemsEnd := Vector2(_layoutItems.anchor_right, _layoutItems.anchor_bottom) * innerSize
	_layoutItems.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_layoutItems.position = itemsPos
	_layoutItems.size = itemsEnd - itemsPos
	_layoutInner.mouse_filter = Control.MOUSE_FILTER_IGNORE  # setTouchEnabled(false): taps between icons go through
	_layoutToggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_layoutToggle.gui_input.connect(func(e): if InteractPopup._isClick(e): _toggleVisible(true))


func isShown() -> bool:
	return _isShown


func _toggleVisible(_writeLog: bool = false) -> void:
	if _isMoving:
		return
	_isShown = not _isShown
	layoutNodes()
	_imgArrow.rotation_degrees = 180 if _isShown else 0


## addNodeFeature(node, preferred): preferred icons stay when the column is folded
func addNodeFeature(node: Node, preferred: bool = false) -> void:
	if node == null:
		return
	_featureNodes.append(node)
	if preferred:
		_preferred[node] = true
	if node.has_method(&"setOnIconHideCallback"):
		node.setOnIconHideCallback(onIconHide)
	if node.get_parent():
		node.get_parent().remove_child(node)
	_layoutItems.add_child(node)


func getNodes() -> Array:
	return _featureNodes


func _nIcons(node: Node) -> int:
	return int(node.getNIcons()) if node.has_method(&"getNIcons") else 1


## layoutNodes: one column; the inner panel fits the rows (+ the toggle), at least 130 high
func layoutNodes() -> void:
	_featureNodes = _featureNodes.filter(func(n): return is_instance_valid(n))
	var shown := []
	var nItemExtend := 0
	var numNodeHasExtend := 0
	for node in _featureNodes:
		if node.has_method(&"getNIcons"):
			numNodeHasExtend += 1
			if node.getNIcons() <= 0:
				continue
			nItemExtend += node.getNIcons() - 1
		if _isShown or _preferred.has(node):
			node.visible = true
			shown.append(node)
		else:
			node.visible = false
	var nRow := shown.size() + nItemExtend
	var layoutW := COL_W + _padding
	_layoutToggle.visible = _featureNodes.size() - numNodeHasExtend + nItemExtend > 2
	var dheight := _layoutToggle.size.y if _layoutToggle.visible else 0.0
	var layoutH := maxf(nRow * ROW_H + dheight, 130)
	# _layoutInner: anchored at the left middle of _layoutRoot
	_layoutInner.offset_left = 0
	_layoutInner.offset_right = layoutW
	_layoutInner.offset_top = -layoutH * 0.5
	_layoutInner.offset_bottom = layoutH * 0.5
	var itemsH := nRow * ROW_H
	_layoutItems.size = Vector2(layoutW, itemsH)
	var bottom := (layoutH - itemsH) * 0.5 + dheight * 0.5  # Cocos y of the items' bottom (anchor y 0)
	_layoutItems.position = Vector2(0, layoutH - bottom - itemsH)
	# rows from the top, each icon centred in its rows at x 50
	var topY := 0.0  # Godot y from the top of _layoutItems
	for node in shown:
		var n := _nIcons(node)
		topY += n * ROW_H * 0.5
		_setCentre(node, Vector2(50, topY))
		topY += n * ROW_H * 0.5
	if _onLayoutChange.is_valid():
		_onLayoutChange.call()


## the node's centre (Cocos anchor 0.5, 0.5) on p; a Control scales around its pivot_offset (an EventItem's is its
## centre, the layouts' 0): its centre is at position + pivot + (size / 2 - pivot) * scale
func _setCentre(node: Node, p: Vector2) -> void:
	if node is Control and not node.has_meta(&"origin_centre"):
		var c := node as Control
		c.position = p - c.pivot_offset - (c.size * 0.5 - c.pivot_offset) * c.scale if c.size != Vector2.ZERO else p
	else:
		node.position = p


func setOnLayoutChange(cb: Callable) -> void:
	_onLayoutChange = cb


## getInnerTopWorldPos: the top centre of the column (global canvas position), for an icon above it
func getInnerTopWorldPos() -> Vector2:
	return _layoutInner.get_global_transform_with_canvas() * Vector2(_layoutInner.size.x * 0.5, 0)


## show(showToggle): pops in then unfolds (or only unfolds)
func show_(showToggle: bool = false) -> void:
	if showToggle:
		_isShown = false
	visible = true
	if not showToggle:
		ActionGame.showPopup(_layoutRoot, func(): _toggleVisible(false), 0.25)
	else:
		_toggleVisible(false)


func onIconHide() -> void:
	(func():
		if not is_instance_valid(self):
			return
		_featureNodes = _layoutItems.get_children()
		layoutNodes()).call_deferred()
