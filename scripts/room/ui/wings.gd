## Wings — src/game/room/logic/Wing.js + wings/*.js: the wings item on a seat, rebuilt from wing_layout.json
## (tools/pipeline/gen_wings.js runs Wings.create / WingEffectShow.create in cc_sandbox: sprites, spine, flapping
## actions). TODO(GĐ2): super mode wing changes (setSuperModeId), ATW wing particle.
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
	return n


## WingEffectShow.create(type): the unfold animation, or null
static func createShow(type: int) -> Node2D:
	_load()
	var e: Dictionary = _layouts.get(str(type), {})
	if e.is_empty() or not (e.get("show") is Dictionary):
		return null
	var n := CCNodeTree.build(e["show"])
	n.name = "wingEffectShow"
	return n


## the scale showWing gives each wing
static func scaleFor(type: int) -> float:
	match type:
		ID.DRAGON_WINGS: return 0.9
		ID.FAIRY_WINGS: return 1.0
		ID.DRAGON_KNIGHT_WING: return 1.15
	return 0.85
