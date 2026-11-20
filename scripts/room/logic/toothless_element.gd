extends RefCounted

const SHADER := preload("res://shaders/elemental_palette.gdshader")
const PALETTES := {
	"ocean": [Color("0074ff"), Color("41bcff")],
	"nature": [Color("15951e"), Color("54f572")],
	"inferno": [Color("ff2708"), Color("ff801a")],
	"thunder": [Color("13e5d6"), Color("ffe94a")],
}
static var _materials: Dictionary = {}
static var _add_shader: Shader

static func material_for(skin: String, additive := false) -> ShaderMaterial:
	if not PALETTES.has(skin):
		return null
	var key := skin + ("_add" if additive else "")
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		if additive:
			if _add_shader == null:
				_add_shader = Shader.new()
				_add_shader.code = SHADER.code.replace("render_mode unshaded;", "render_mode unshaded, blend_add;")
			material.shader = _add_shader
		else:
			material.shader = SHADER
		material.set_shader_parameter("edge_color", PALETTES[skin][0])
		material.set_shader_parameter("core_color", PALETTES[skin][1])
		material.set_shader_parameter("dual_tone", skin == "thunder")
		_materials[key] = material
	return _materials[key]

static func apply_visual(node: Node, skin: String) -> void:
	if node is CanvasItem:
		if PALETTES.has(skin):
			if not node.has_meta(&"toothless_original_material"):
				node.set_meta(&"toothless_original_material", [node.material])
			var original: Material = node.get_meta(&"toothless_original_material")[0]
			var additive: bool = original is CanvasItemMaterial and original.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
			node.material = material_for(skin, additive)
		elif node.has_meta(&"toothless_original_material"):
			node.material = node.get_meta(&"toothless_original_material")[0]
			node.remove_meta(&"toothless_original_material")
	for child in node.get_children():
		apply_visual(child, skin)


static func apply_spine_fx(spine: SpineSprite, skin: String) -> void:
	if not PALETTES.has(skin):
		return
	for slot_name: String in ["fire_vortex", "fx_fire", "fx_fire2"]:
		var slot := SpineSlotNode.new()
		slot.name = "Element_" + slot_name
		spine.add_child(slot)
		slot.set("slot_name", slot_name)
		slot.normal_material = material_for(skin)
		slot.additive_material = material_for(skin, true)
		slot.screen_material = material_for(skin, true)
