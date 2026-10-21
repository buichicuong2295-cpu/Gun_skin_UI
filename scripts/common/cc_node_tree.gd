## CCNodeTree — builds Godot nodes from a node tree recorded by tools/pipeline/cc_sandbox.js (kind node / image /
## spine / text, position = anchor point from the parent's bottom-left, rotation clockwise, z order, actions).
## image -> Sprite2D (texture offset by the anchor), node -> Node2D, spine -> SpineSprite; children with z < 0 draw
## behind their parent like Cocos. The recorded actions start right away (CCAction).
class_name CCNodeTree
extends RefCounted


static func build(tree: Dictionary, runActions: bool = true) -> Node2D:
	return _build(tree, {"w": 0.0, "h": 0.0, "anchorX": 0.0, "anchorY": 0.0}, runActions)


static func _build(n: Dictionary, parent: Dictionary, runActions: bool) -> Node2D:
	var kind: String = n.get("kind", "node")
	var node: Node2D
	match kind:
		"image", "button":
			var s := Sprite2D.new()
			var frame: String = n.get("frame", "")
			if frame != "":
				s.texture = ResMgr.getFrame(frame)
			s.centered = false
			var w: float = n.get("w", 0.0)
			var h: float = n.get("h", 0.0)
			s.offset = Vector2(-n.get("anchorX", 0.5) * w, -(1.0 - n.get("anchorY", 0.5)) * h)
			node = s
		"spine":
			var path := SpineUtils.resolveAtlas(str(n.get("atlas", "")))
			var sp: SpineSprite = SpineUtils.createFromAtlas(path) if path != "" else null
			if sp:
				var anim = n.get("anim")
				if str(n.get("skin", "")) != "":
					sp.get_skeleton().set_skin_by_name(str(n["skin"]))  # setSkin
				if anim is Dictionary:
					sp.get_animation_state().set_animation(anim.get("name", "idle"), anim.get("loop", true), 0)
				node = sp
			else:
				node = Node2D.new()
		_:
			node = Node2D.new()
	if str(n.get("name", "")) != "":
		node.name = str(n["name"]).validate_node_name()
	node.set_meta(&"cc_parent", parent)
	node.position = toLocal(node, Vector2(n.get("x", 0.0), n.get("y", 0.0)))
	node.rotation_degrees = n.get("rotation", 0.0)
	node.scale = Vector2(n.get("scaleX", 1.0), n.get("scaleY", 1.0))
	node.visible = n.get("visible", true)
	node.modulate.a = float(n.get("opacity", 255)) / 255.0
	var c = n.get("color")
	if c is Dictionary and c.has("r"):
		node.self_modulate = Color8(int(c["r"]), int(c["g"]), int(c["b"]), 255)
	var z := int(n.get("z", 0))
	node.set_meta(&"cc_z", z)
	if z < 0:
		node.show_behind_parent = true
	var me := {"w": n.get("w", 0.0), "h": n.get("h", 0.0), "anchorX": n.get("anchorX", 0.5), "anchorY": n.get("anchorY", 0.5)}
	if kind == "node":
		me["anchorX"] = n.get("anchorX", 0.0) if n.get("w", 0.0) > 0 else 0.0
		me["anchorY"] = n.get("anchorY", 0.0) if n.get("h", 0.0) > 0 else 0.0
	var kids: Array = n.get("children", []).duplicate()
	kids.sort_custom(func(a, b): return int(a.get("z", 0)) < int(b.get("z", 0)))  # stable for equal z
	for k in kids:
		node.add_child(_build(k, me, runActions))
	if runActions:
		for a in n.get("actions", []):
			CCAction.run(node, a)
	return node


## a Cocos point of the node's parent (from its bottom-left) -> Godot position (origin = the parent's anchor point)
static func toLocal(node: Node, p: Vector2) -> Vector2:
	var pa: Dictionary = node.get_meta(&"cc_parent", {})
	var w: float = pa.get("w", 0.0)
	var h: float = pa.get("h", 0.0)
	return Vector2(p.x - pa.get("anchorX", 0.0) * w, -(p.y - pa.get("anchorY", 0.0) * h))


static func toCocos(node: Node, local: Vector2) -> Vector2:
	var pa: Dictionary = node.get_meta(&"cc_parent", {})
	var w: float = pa.get("w", 0.0)
	var h: float = pa.get("h", 0.0)
	return Vector2(local.x + pa.get("anchorX", 0.0) * w, -local.y + pa.get("anchorY", 0.0) * h)
