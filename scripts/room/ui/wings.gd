## Wings — src/game/room/logic/Wing.js + wings/*.js: the wings item on a seat, rebuilt from wing_layout.json
## (tools/pipeline/gen_wings.js runs Wings.create / WingEffectShow.create in cc_sandbox: sprites, spine, flapping
## actions) and the spine skins of super modes (superModeSkins); the ATW wing particle.
class_name Wings
extends RefCounted

const LAYOUT_PATH := "res://assets/common/config/wing_layout.json"
## wings that unfold (WingEffectShow) before showing (GuiUserInRoom.updateWing animShowEffectIds)
const ID := ItemConstants.ITEM_ID
const ANIM_SHOW_IDS := [ID.BAT_WINGS, ID.ATW_WING, ID.DRAGON_WINGS, ID.BIRD_WINGS, ID.BUTTERFLY_WINGS, ID.FAIRY_WINGS,
	ID.DRAGON_KNIGHT_WING]

static var _layouts: Dictionary = {}


static func _load() -> void:
	if _layouts.is_empty() and FileAccess.file_exists(LAYOUT_PATH):
		_layouts = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))


static func has(type: int) -> bool:
	_load()
	return _layouts.has(str(type))


## Wings.create(type): the wings node (flapping actions running)
static func create(type: int) -> Node2D:
	_load()
	var e: Dictionary = _layouts.get(str(type), {})
	if e.is_empty():
		return null
	var n := CCNodeTree.build(e["wings"])
	n.name = "Wing"
	if type == ID.ATW_WING:
		_initATWWingParticle(n)
	return n


## _initATWWingParticle: particle_atw_wing.plist (additive) between the two wings, over them (z 10000)
static func _initATWWingParticle(wing: Node2D) -> void:
	var holder := wing.get_node_or_null("particle") as Node2D
	if holder == null:
		return
	var p := CCParticleSystem.create(Res.particle_atw_wing_plist)
	p.name = "atwParticle"
	p.setAutoRemoveOnFinish(true)
	p.blendDst = 1  # setBlendFunc(additive)
	p._updateBlend()
	CCZOrder.setLocalZOrder(holder, 10000)  # addChild(particle, 10000): last among the wing parts, inside the seat
	holder.add_child(p)


## WingEffectShow.create(type): the unfold animation, or null
static func createShow(type: int) -> Node2D:
	_load()
	var e: Dictionary = _layouts.get(str(type), {})
	if e.is_empty() or not (e.get("show") is Dictionary):
		return null
	var n := CCNodeTree.build(e["show"])
	n.name = "wingEffectShow"
	return n


## SpineWings (wings/SpineWings.js): its wings are under a "node" child (the other wings are children of the root)
static func isSpineWings(type: int) -> bool:
	_load()
	var kids: Array = _layouts.get(str(type), {}).get("wings", {}).get("children", [])
	return kids.size() == 1 and str(kids[0].get("name", "")) == "node"


## Wings.setWingRotation(r): rotation r - 90; SpineWings: 90 - r
static func setWingRotation(wing: Node2D, type: int, rotation: float) -> void:
	wing.rotation_degrees = 90 - rotation if isSpineWings(type) else rotation - 90


## Wings.adjustPosEndlessBoss: nothing; SpineWings: wingLeft 200 px lower, wingRight at its y
static func adjustPosEndlessBoss(wing: Node2D, type: int) -> void:
	if not isSpineWings(type):
		return
	var node := wing.get_node_or_null("node") as Node2D
	var wingLeft := node.get_node_or_null("wingLeft") as Node2D if node else null
	if wingLeft == null:
		return
	var y := CCNodeTree.toCocos(wingLeft, wingLeft.position).y - 200
	wingLeft.position = CCNodeTree.toLocal(wingLeft, Vector2(CCNodeTree.toCocos(wingLeft, wingLeft.position).x, y))
	var wingRight := node.get_node_or_null("wingRight") as Node2D
	if wingRight:
		wingRight.position = CCNodeTree.toLocal(wingRight, Vector2(CCNodeTree.toCocos(wingRight, wingRight.position).x, y))


## the scale showWing gives each wing
static func scaleFor(type: int) -> float:
	match type:
		ID.DRAGON_WINGS: return 0.9
		ID.FAIRY_WINGS: return 1.0
		ID.DRAGON_KNIGHT_WING: return 1.15
	return 0.85



## Wings.setSuperModeId(id): some spine wings change skin with the super mode (mode1..3 / lvl1..2 ...)
static func setSuperModeId(wing: Node, type: int, superModeId: int) -> void:
	_load()
	var e: Dictionary = _layouts.get(str(type), {})
	var bySm: Dictionary = e.get("superModeSkins", {})
	if wing == null or bySm.is_empty():
		return
	for it in bySm.get(str(clampi(superModeId, 0, 2)), []):
		var sp := _nodeAt(wing, e["wings"], it["path"]) as SpineSprite
		if sp:
			sp.get_skeleton().set_skin_by_name(str(it["skin"]))
			sp.get_skeleton().set_slots_to_setup_pose()


## the built node at a JS child-index path (CCNodeTree.build adds the children sorted by z)
static func _nodeAt(node: Node, tree: Dictionary, path: Array) -> Node:
	var n := node
	var t := tree
	for idx in path:
		var kids: Array = t.get("children", [])
		if idx >= kids.size():
			return null
		var child: Dictionary = kids[idx]
		var sorted := kids.duplicate()
		sorted.sort_custom(func(a, b): return int(a.get("z", 0)) < int(b.get("z", 0)))
		var gi := sorted.find(child)
		if gi < 0 or gi >= n.get_child_count():
			return null
		n = n.get_child(gi)
		t = child
	return n
