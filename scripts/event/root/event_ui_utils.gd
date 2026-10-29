## EventUiUtils — layout helpers shared by the event views:
## - adopt(): a converted layout instances a nested ccs widget (e.g. Event30Popup._map = Event30MapContainer) as a
##   plain zero-size node; adopt() puts the BaseNode subclass in its place and makes the instance its root node.
## - setPos / getPos: Cocos parent-space points (y up) for nodes added in code (their origin is their anchor point:
##   pivot_offset), parents of any size (zero-size Cocos nodes included).
## - meow.utils.layoutHorizontal / layoutGrid, UIUtils.fitMin / fitMax.
class_name EventUiUtils
extends RefCounted


## replace `placeholder` (an instanced nested layout) by `component`, which takes it as its root node
static func adopt(component: BaseNode, placeholder: Control) -> BaseNode:
	var parent := placeholder.get_parent()
	var idx := placeholder.get_index()
	component.name = placeholder.name
	component.anchor_left = placeholder.anchor_left
	component.anchor_right = placeholder.anchor_right
	component.anchor_top = placeholder.anchor_top
	component.anchor_bottom = placeholder.anchor_bottom
	component.offset_left = placeholder.offset_left
	component.offset_right = placeholder.offset_right
	component.offset_top = placeholder.offset_top
	component.offset_bottom = placeholder.offset_bottom
	component.pivot_offset = placeholder.pivot_offset
	component.scale = placeholder.scale
	component.rotation = placeholder.rotation
	component.visible = placeholder.visible
	component.z_index = placeholder.z_index
	component.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.remove_child(placeholder)
	parent.add_child(component)
	parent.move_child(component, idx)
	placeholder.name = "Node"
	placeholder.set_anchors_preset(Control.PRESET_TOP_LEFT)
	placeholder.position = Vector2.ZERO
	placeholder.scale = Vector2.ONE
	placeholder.rotation = 0
	placeholder.visible = true
	placeholder.owner = null
	component.add_child(placeholder)
	component._rootNode = placeholder
	component._action = placeholder.get_node_or_null("AnimationPlayer") as AnimationPlayer
	# a nested screen-sized layout (the generated _ccs.* cc.Layer: its size is cc.winSize, at the parent's origin)
	# fills the screen like a BaseNode.syncAllChild layout of at least 640x1136
	var ds := BaseNode.DESIGN_SIZE
	if placeholder.size.x >= ds.x and placeholder.size.y >= ds.y and is_equal_approx(component.anchor_left, component.anchor_right) 			and is_equal_approx(component.anchor_top, component.anchor_bottom):
		component.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		component.pivot_offset = Vector2.ZERO
		placeholder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	component._nodes.clear()
	component._collect(placeholder)
	return component


## node.setPosition(p): p is a Cocos point in the parent (y up from its bottom-left)
static func setPos(node: CanvasItem, p: Vector2) -> void:
	var parent := node.get_parent()
	var g := UIUtils.cocosToLocal(parent, p)
	if node is Control:
		(node as Control).position = g - UIUtils.pivotOf(node as Control)
	elif node is Node2D:
		(node as Node2D).position = g


static func getPos(node: CanvasItem) -> Vector2:
	var parent := node.get_parent()
	var ph := (parent as Control).size.y if parent is Control else 0.0
	if node is Control:
		var c := node as Control
		var pv := UIUtils.pivotOf(c)
		return Vector2(c.position.x + pv.x, ph - c.position.y - pv.y)
	var n := node as Node2D
	return Vector2(n.position.x, ph - n.position.y)


static func setX(node: CanvasItem, x: float) -> void:
	setPos(node, Vector2(x, getPos(node).y))


static func setY(node: CanvasItem, y: float) -> void:
	setPos(node, Vector2(getPos(node).x, y))


## meow.utils.layoutHorizontal(nodes, originPoint, dx, leftIdx, rightIdx, maxCol, anchorX)
static func layoutHorizontal(nodes: Array, originPoint: Vector2, dx: float, leftIdx: int = 0, rightIdx: int = -1,
		maxCol: int = 0, anchorX: float = 0.5) -> void:
	if rightIdx < 0:
		rightIdx = nodes.size() - 1
	rightIdx = mini(rightIdx, nodes.size() - 1)
	var nNode := rightIdx - leftIdx + 1
	if maxCol > 0:
		nNode = mini(nNode, maxCol)
	var totalDx := (nNode - 1) * dx
	var xFirst := originPoint.x - anchorX * totalDx
	for i in nNode:
		var n = nodes[leftIdx + i] if leftIdx + i < nodes.size() else null
		if is_instance_valid(n):
			setPos(n, Vector2(xFirst + dx * i, originPoint.y))


## meow.utils.layoutGrid(nodes, centerPoint, dx, dy, maxCol, nRow, align)
static func layoutGrid(nodes: Array, centerPoint: Vector2, dx: float, dy: float, maxCol: int, nRow: int = 0,
		align: int = 0) -> void:
	if nRow <= 0:
		nRow = ceili(float(nodes.size()) / maxCol)
	var yFirst := centerPoint.y + (nRow - 1) / 2.0 * dy
	for i in nRow:
		var hMaxCol := maxCol if align == 1 else 0
		var anchorX := 0.0 if align == 1 else 0.5
		layoutHorizontal(nodes, Vector2(centerPoint.x, yFirst - i * dy), dx, i * maxCol, i * maxCol + maxCol - 1, hMaxCol, anchorX)


## UIUtils.fitMin(node, w, h, force = true): scale to fit inside w x h
static func fitMin(node: Control, targetW: float, targetH: float, force: bool = true) -> float:
	if not is_instance_valid(node) or node.size.x <= 0 or node.size.y <= 0:
		return 0
	var s: float = min(targetW / node.size.x, targetH / node.size.y)
	if force or s < 1:
		node.scale = Vector2(s, s)
	return s


## UIUtils.fitMax(node, w, h)
static func fitMax(node: Control, targetW: float, targetH: float) -> float:
	if not is_instance_valid(node) or node.size.x <= 0 or node.size.y <= 0:
		return 0
	var s: float = max(targetW / node.size.x, targetH / node.size.y)
	node.scale = Vector2(s, s)
	return s


## Utility.reloadImageTexture keeps the anchor; UIUtils.loadTexture keeps the size: same as UIUtils.loadTexture
## but takes the frame's size when the layout image had ignoreContentAdaptWithSize (the frame's own size)
static func loadTextureAdapt(node: Control, frame: String) -> void:
	Utility.reloadImageTexture(node, frame)


## the Cocos world position (y up from the screen bottom-left) of a node's anchor point
static func worldPos(node: CanvasItem) -> Vector2:
	return GameUtils.getWorldPosition(node)


## node.setLocalZOrder(z): Cocos draws siblings by (localZOrder, order of arrival). Godot draws in tree order, and a
## z_index would also lift the node above popups added later on the scene, so the siblings are re-ordered instead.
static func setLocalZOrder(node: Node, z: int) -> void:
	var p := node.get_parent()
	node.set_meta(&"_lz", z)
	if p == null:
		return
	var kids := p.get_children()
	for i in kids.size():
		if not kids[i].has_meta(&"_lorder"):
			kids[i].set_meta(&"_lorder", i)
	kids.sort_custom(func(a: Node, b: Node):
		var la: int = a.get_meta(&"_lz", 0)
		var lb: int = b.get_meta(&"_lz", 0)
		if la != lb:
			return la < lb
		return a.get_meta(&"_lorder", 0) < b.get_meta(&"_lorder", 0))
	for i in kids.size():
		p.move_child(kids[i], i)


## playCCSAnimX(delay, callback, repeat, speed): play a converted ccs timeline `repeat` times (<= 0: forever) at
## `speed`, then the callback
static func playTimeline(node: BaseNode, animName: String, repeat: int = 1, speed: float = 1.0,
		callback: Callable = Callable()) -> void:
	var ap := node._action
	if ap == null or not ap.has_animation(animName):
		if callback.is_valid():
			callback.call()
		return
	ap.get_animation(animName).loop_mode = Animation.LOOP_LINEAR if repeat <= 0 else Animation.LOOP_NONE
	var left := [repeat]
	if ap.has_meta(&"_tl_cb"):
		var old: Callable = ap.get_meta(&"_tl_cb")
		if ap.animation_finished.is_connected(old):
			ap.animation_finished.disconnect(old)
	var onFinished := func(n: StringName):
		if String(n) != animName:
			return
		left[0] -= 1
		if left[0] > 0:
			ap.play(animName, -1, speed)
			ap.seek(0, true)
		elif callback.is_valid():
			callback.call()
	ap.set_meta(&"_tl_cb", onFinished)
	ap.animation_finished.connect(onFinished)
	ap.play(animName, -1, speed)
	ap.seek(0, true)


## PopupRuleManager.popupPayForToken() (out of token "buy more": the buy popups by the server's popup ids)
static func popupPayForToken() -> void:
	PopupRuleManager.popupPayForToken()
