## CCZOrder — Cocos sibling draw order (localZOrder) for Godot nodes: siblings sorted by (local z, arrival order),
## the converted layout's own children count as z 0 added first. Use it instead of z_index for orders among
## siblings: z_index adds up down the tree and sorts across the whole canvas (a z 5 icon of a seat would rise over
## the HUD and the popups), while the child order stays inside the parent like Cocos.
##   CCZOrder.addChild(parent, node, z)   = parent.addChild(node, z)
##   CCZOrder.setLocalZOrder(node, z)     = node.setLocalZOrder(z)
class_name CCZOrder
extends RefCounted

static var _arrival := 0


## parent.addChild(node, z)
static func addChild(parent: Node, node: Node, z: int = 0) -> void:
	node.set_meta(&"_ccz", z)
	_arrival += 1
	node.set_meta(&"_cca", _arrival)
	parent.add_child(node)
	_sort(parent)


## node.setLocalZOrder(z): its place among its siblings (Cocos also renews the arrival order)
static func setLocalZOrder(node: Node, z: int) -> void:
	node.set_meta(&"_ccz", z)
	_arrival += 1
	node.set_meta(&"_cca", _arrival)
	if node.get_parent():
		_sort(node.get_parent())


static func getLocalZOrder(node: Node) -> int:
	return int(node.get_meta(&"_ccz", 0))


## stable (z, arrival); children never tagged keep their current order before the tagged ones of the same z
static func _sort(parent: Node) -> void:
	var kids := parent.get_children()
	for i in kids.size():
		if not kids[i].has_meta(&"_cca"):
			kids[i].set_meta(&"_cca", i - 1000000000)
	kids.sort_custom(func(a: Node, b: Node):
		var za: int = a.get_meta(&"_ccz", 0)
		var zb: int = b.get_meta(&"_ccz", 0)
		if za != zb:
			return za < zb
		return int(a.get_meta(&"_cca")) < int(b.get_meta(&"_cca")))
	for i in kids.size():
		if kids[i].get_index() != i:
			parent.move_child(kids[i], i)
