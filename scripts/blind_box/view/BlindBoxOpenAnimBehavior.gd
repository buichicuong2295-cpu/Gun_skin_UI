## BlindBoxOpenAnimBehavior — ported from src/game/blind-box/view/BlindBoxOpenAnimBehavior.js
## The box sprites of the open animation (BlindBoxOpenAnim, nested in BlindBoxOpenPopup) per box id: the wings box
## (ItemConstants BLIND_BOX_WINGS) has its own textures, the others the default ones. A key whose node the layout
## lacks (Tuimu_Black_1 is only in BlindBoxCombineAnim) is skipped, like the JS null check.
class_name BlindBoxOpenAnimBehavior
extends RefCounted

const DEFAULT_TEXTURES := {
	"black": "blind_box_black.png",
	"step1": "blind_box_step_1.png",
	"step2": "blind_box_step_2.png",
	"step3": "blind_box_step_3.png",
}

const BLIND_BOX_WINGS_ID := 50010

const WINGS_TEXTURES := {
	"black": "blind_box_black_wings.png",
	"step1": "blind_box_wings_step_1.png",
	"step2": "blind_box_wings_step_2.png",
	"step3": "blind_box_wings_step_3.png",
}

const TEXTURE_NODES := {
	"black": "Tuimu_Black_1",
	"step1": "step_1_1",
	"step2": "step_2_2",
	"step3": "step_3_4",
}

var _anim: Node = null


func _init(anim: Node) -> void:
	_anim = anim


func applyBoxId(boxId: int) -> void:
	applyTextures(BlindBoxOpenAnimBehavior.getTextures(boxId))


func applyTextures(textures: Dictionary) -> void:
	if not is_instance_valid(_anim) or textures.is_empty():
		return
	for key in textures:
		var nodeName: String = TEXTURE_NODES.get(key, "")
		var node: Node = _anim.find_child(nodeName, true, false) if nodeName != "" else null
		if node == null:
			continue
		_setSpriteTexture(node, textures[key])


## UIUtils.setSpriteTexture: the new frame, the anchor point kept (a converted Sprite2D carries it in its offset)
static func _setSpriteTexture(node: Node, frame: String) -> void:
	var tex: Texture2D = ResMgr.getTexture(frame)
	if tex == null:
		push_warning("<BlindBoxOpenAnimBehavior> sprite frame not found %s" % frame)
		return
	if node is Sprite2D:
		var sprite := node as Sprite2D
		var oldSize: Vector2 = sprite.texture.get_size() if sprite.texture else Vector2.ZERO
		var newSize: Vector2 = tex.get_size()
		if oldSize.x > 0 and oldSize.y > 0:
			sprite.offset = sprite.offset * newSize / oldSize
		sprite.texture = tex
	elif node is Control:
		Utility.reloadImageTexture(node as Control, frame)


static func getBlindBoxWingsId() -> int:
	return ItemConstants.ITEM_ID.BLIND_BOX_WINGS


static func getTextures(boxId: int) -> Dictionary:
	if boxId == getBlindBoxWingsId():
		return WINGS_TEXTURES
	return DEFAULT_TEXTURES
