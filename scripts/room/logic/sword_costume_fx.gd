extends RefCounted

const SHADER := preload("res://shaders/elemental_palette.gdshader")
const SLOTS := {"1":["swordR_fx","swordR_fx3","swordR_fx2","swordL_fx","swordL_fx3","swordL_fx2","fx_strike_06","fx_strike_6"],"2":["swordR_fx3","swordR_fx4","fx_electric_3","swordL_fx","swordL_fx2","fx_electric_02","fx_electric_2","fx_electric_4","fx_strike_06","fx_strike_6"],"3":["fire","fire4","fire3","fire2","fire5","fire6","fire_slash3","fire_slash","fx_strike_06","fx_strike_6"]}
const COLORS := {
	"ninja": [Color("a850ff"),Color("a850ff")],
	"celestial": [Color("3fbfff"),Color("3fbfff")],
	"candy": [Color("ff458f"),Color("9b5cff")],
	"prestige": [Color("ff4b24"),Color("1ee5a1")],
}
static var _materials: Dictionary = {}
static var _add_shader: Shader
static var _normal_shader: Shader

static func material_for(skin: String, side: int, additive: bool) -> ShaderMaterial:
	var key := skin+str(side)+str(additive)
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		if _normal_shader == null:
			_normal_shader = Shader.new()
			_normal_shader.code = SHADER.code.replace("rgb * vertex_tint.rgb", "rgb")
		if additive:
			if _add_shader == null:
				_add_shader = Shader.new()
				_add_shader.code = _normal_shader.code.replace("render_mode unshaded;","render_mode unshaded, blend_add;")
			material.shader = _add_shader
		else:
			material.shader = _normal_shader
		var color: Color = COLORS[skin][side]
		material.set_shader_parameter("edge_color",color.darkened(0.15))
		material.set_shader_parameter("core_color",color.lightened(0.25))
		_materials[key] = material
	return _materials[key]

static func apply(spine: SpineSprite, skin: String) -> void:
	if not COLORS.has(skin):
		return
	var mode := spine.skeleton_data_res.atlas_res.resource_path.get_file().get_basename().get_slice("_",1)
	for slot_name: String in SLOTS.get(mode,[]):
		var side := 0 if slot_name.contains("swordL") or slot_name in ["fire2","fire5","fire6","fx_electric_02","fx_electric_4"] else 1
		if mode == "2":
			side = 1-side
		if slot_name in ["fx_strike_06","fire_slash3","fx_electric_4"]:
			side = 0
		elif slot_name in ["fx_strike_6","fire_slash","fx_electric_2"]:
			side = 1
		var slot := SpineSlotNode.new()
		slot.name = "SwordCostume_"+slot_name
		spine.add_child(slot)
		slot.set("slot_name",slot_name)
		slot.normal_material = material_for(skin,side,false)
		slot.additive_material = material_for(skin,side,true)
		slot.screen_material = material_for(skin,side,true)
