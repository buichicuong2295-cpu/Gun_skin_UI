## MemberShipNameEffect — ported from src/game/member-ship/view/MemberShipNameEffect.js
## The effect on the player NAME of the top members (Than Long: an iridescent diamond foil; Con Bang: a light band
## sweeping across it, again and again), shared by the broadcast bar (BroadcastWidget2 / 3), the room profile popup
## (InteractPopup) and the share boards (ShareBoard) so they use the same parameters.
## Godot: no bake to a sprite is needed (the JS bakes because a Cocos label can't carry its own shader): the shader
## goes straight on the Label (shaders/member_ship_diamond_foil / member_ship_light_sweep, uv = the label rect). The
## label gets the rank's name colour + outline; clearFromText restores what it had.
class_name MemberShipNameEffect
extends RefCounted

const FOIL_SHADER := "res://shaders/member_ship_diamond_foil.gdshader"
const SWEEP_SHADER := "res://shaders/member_ship_light_sweep.gdshader"

## the padding around the text of the JS bake (the outline and the light not cut at the edges)
const BAKE_PADDING := 12
## the Than Long diamond foil
const FOIL := {speed = 0.30, bands = 26.0, specSharp = 18.0, sat = 0.45, bright = 1.25}
## the Con Bang light sweep (AnimationUtils.lightSweep arguments)
const SWEEP := {timeEach = 1.1, delay = 0.35, angle = 60.0, repeat = -1, width = 0.6, bright = 0.95}
## the member name outline, as the broadcast bar's (black, 2): the bright colours of these ranks vanish without it
const OUTLINE := {color = "#000000", size = 2}
## a name with the effect is a step bigger than the place's normal font size (the effect is barely seen when small)
const FONT_SCALE := 1.15

const _M := MemberShipConstants.MEMBER_ID
## the name style of each rank with an effect: nameColor = the colour the name MUST have (the same everywhere);
## Than Long white (the foil multiplies the glyph colour: only white shows the foil's real colours), Con Bang light
## blue (the broadcast's TXT_SLOT3_BROADCAST colour)
const CONFIG := {
	_M.THAN_LONG: {nameColor = "#FFFFFF", effect = "foil"},
	_M.CON_BANG: {nameColor = "#A0E9ED", effect = "sweep"},
}


## hasEffect(memberShipLevel): the rank (MEMBER_SHIP_CONSTANTS.MEMBER_ID) has a name effect
static func hasEffect(memberShipLevel) -> bool:
	return memberShipLevel != null and CONFIG.has(int(memberShipLevel))


## the colour the name must have (defaultColor when the rank doesn't ask one)
static func getNameColor(memberShipLevel, defaultColor: Color) -> Color:
	if not hasEffect(memberShipLevel):
		return defaultColor
	return Color(CONFIG[int(memberShipLevel)]["nameColor"])


## the outline the name must have {color: Color, size: int} (defaultOutline without an effect)
static func getOutline(memberShipLevel, defaultOutline = null):
	if not hasEffect(memberShipLevel):
		return defaultOutline
	return {"color": Color(OUTLINE["color"]), "size": int(OUTLINE["size"])}


## the font size to use: a rank with the effect gets a bigger one
static func getFontSize(baseFontSize: int, memberShipLevel) -> int:
	if not hasEffect(memberShipLevel):
		return baseFontSize
	return int(round(baseFontSize * FONT_SCALE))


## apply(node, memberShipLevel): the rank's shader on a node showing the name (size: the node's rect; a Control's own
## size when zero). Returns the material (null without an effect).
static func apply(node: CanvasItem, memberShipLevel, size: Vector2 = Vector2.ZERO) -> ShaderMaterial:
	if not hasEffect(memberShipLevel) or not is_instance_valid(node):
		return null
	if size == Vector2.ZERO and node is Control:
		size = (node as Control).size
	var mat := ShaderMaterial.new()
	mat.set_shader_parameter("u_size", size)
	match str(CONFIG[int(memberShipLevel)]["effect"]):
		"foil":
			mat.shader = load(FOIL_SHADER)
			for k in FOIL:
				mat.set_shader_parameter("u_" + str(k), FOIL[k])
		"sweep":
			mat.shader = load(SWEEP_SHADER)
			mat.set_shader_parameter("u_time_each", SWEEP["timeEach"])
			mat.set_shader_parameter("u_delay", SWEEP["delay"])
			mat.set_shader_parameter("u_angle", SWEEP["angle"])
			mat.set_shader_parameter("u_width", SWEEP["width"])
			mat.set_shader_parameter("u_bright", SWEEP["bright"])
	# (the JS effects start when applied: the shader time starts now)
	mat.set_shader_parameter("u_time_offset", -float(Time.get_ticks_msec()) / 1000.0)
	node.material = mat
	return mat


## applyToText(label, memberShipLevel): the label showing a name gets the rank's effect (its font kept, the colour /
## outline / effect of the rank). Callable again (popups reused for someone else): clears the previous one first; a
## rank without an effect just gets the label back as it was. Call it AFTER the label has its final text and font
## size (the caller makes it bigger with getFontSize first). Returns the label, null without an effect.
static func applyToText(label: Label, memberShipLevel) -> Label:
	if not is_instance_valid(label):
		return null
	clearFromText(label)
	if not hasEffect(memberShipLevel):
		return null
	var ls := Utility._settings(label)
	label.set_meta(&"_memberShipName", {"color": ls.font_color, "outline_color": ls.outline_color,
		"outline_size": ls.outline_size, "material": label.material})
	ls.font_color = getNameColor(memberShipLevel, ls.font_color)
	var outline: Dictionary = getOutline(memberShipLevel)
	ls.outline_color = outline["color"]
	ls.outline_size = int(outline["size"]) * Utility.OUTLINE_FACTOR
	var size := label.size
	if size == Vector2.ZERO:
		size = label.get_minimum_size()
	apply(label, memberShipLevel, size)
	return label


## clearFromText(label): the label as before applyToText (nothing when it never had the effect)
static func clearFromText(label: Label) -> void:
	if not is_instance_valid(label) or not label.has_meta(&"_memberShipName"):
		return
	var saved: Dictionary = label.get_meta(&"_memberShipName")
	label.remove_meta(&"_memberShipName")
	var ls := Utility._settings(label)
	ls.font_color = saved["color"]
	ls.outline_color = saved["outline_color"]
	ls.outline_size = saved["outline_size"]
	label.material = saved["material"]
