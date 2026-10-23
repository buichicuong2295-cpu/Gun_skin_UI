## EffectGlowRect — ported from src/game/effect/EffectGlowRect.js, the highlight3 effect only (sparkles running
## around a width x height rectangle: 4 x POINT_NUMBER additive "wheel_eff_congrate.png" sprites whose scales shrink
## and restart, so a wave travels along the border). One MultiMesh: the shader shrinks each sparkle from its phase and
## TIME, nothing runs on the CPU per frame (the per-frame loop + 800 draw_texture_rect made the lobby stutter).
## Node2D: origin = rectangle centre (Cocos position of the widget).
## highlight3 also shows the outer glow 9-slice (_glowOut4).
## TODO: highlight / highlight2 (inner glow 9-slices + moving highlights) — not used by the ported events.
class_name EffectGlowRect
extends Node2D

const POINT_NUMBER := 200
const DURATION := 1.0
const SCALE := 0.05

var _width := 0.0
var _height := 0.0
var _points: PackedVector2Array = PackedVector2Array()  # Godot coords (y down)
var _tex: Texture2D = null
var _running := false


static func create(width: float, height: float) -> EffectGlowRect:
	var e := EffectGlowRect.new()
	e._width = width
	e._height = height
	e._tex = ResMgr.getFrame("wheel_eff_congrate.png")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	e.material = mat
	e._initHighlight3()
	e._initGlowOut()
	e.stopHighlight()
	return e


## _glowOut4: the outer glow 9-slice (default Scale9Sprite insets = a third), sized like JS from the difference
## between the rectangle and GLow_In_Rect; highlight3 keeps it shown (additive, over the sparkles)
var _glowOut4: NinePatchRect = null


func _initGlowOut() -> void:
	var outTex := ResMgr.getFrame("GLow_Out_Rect.png")
	var inTex := ResMgr.getFrame("GLow_In_Rect.png")
	if outTex == null or inTex == null:
		return
	var os := outTex.get_size()
	var sz := os + Vector2(_width, _height) - inTex.get_size()
	_glowOut4 = NinePatchRect.new()
	_glowOut4.name = "_glowOut4"
	_glowOut4.texture = outTex
	_glowOut4.patch_margin_left = int(os.x / 3)
	_glowOut4.patch_margin_right = int(os.x / 3)
	_glowOut4.patch_margin_top = int(os.y / 3)
	_glowOut4.patch_margin_bottom = int(os.y / 3)
	_glowOut4.size = sz
	_glowOut4.position = -sz * 0.5
	_glowOut4.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glowOut4.use_parent_material = true
	add_child(_glowOut4)


## initHighlight3: left side top -> bottom, bottom left -> right, right bottom -> top, top right -> left (Cocos y up)
func _initHighlight3() -> void:
	var pts := []
	var step := _height / POINT_NUMBER
	var i := 0.0
	while i < _height:
		pts.append(Vector2(-_width * 0.5, _height * 0.5 - i))
		i += step
	step = _width / POINT_NUMBER
	i = 0.0
	while i < _width:
		pts.append(Vector2(-_width * 0.5 + i, -_height * 0.5))
		i += step
	step = _height / POINT_NUMBER
	i = 0.0
	while i < _height:
		pts.append(Vector2(_width * 0.5, -_height * 0.5 + i))
		i += step
	step = _width / POINT_NUMBER
	i = 0.0
	while i < _width:
		pts.append(Vector2(_width * 0.5 - i, _height * 0.5))
		i += step
	_points = PackedVector2Array()
	for p in pts:
		_points.append(Vector2(p.x, -p.y))
	_initSparkles()


const SPARKLE_SHADER := """
shader_type canvas_item;
render_mode blend_add;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float scale_max = 0.05;
uniform float duration = 1.0;
void vertex() {
	// JS updateHighlight3: the scale drops SCALE -> 0 in DURATION then restarts at SCALE; INSTANCE_CUSTOM.r = the
	// part of that cycle already gone at the start (resetHighlight3: k % 400 steps of SCALE / 400)
	VERTEX *= scale_max * (1.0 - fract(INSTANCE_CUSTOM.r + TIME / duration));
	UV = region.xy + UV * region.zw;
}
"""
static var _shader: Shader = null
var _sparkles: MultiMeshInstance2D = null


## the 4 x POINT_NUMBER sparkles: one instance each at its point, its cycle phase in the custom data
func _initSparkles() -> void:
	if _tex == null or _points.is_empty():
		return
	var ts := _tex.get_size()
	var quad := QuadMesh.new()
	quad.size = Vector2(ts.x, -ts.y)  # y down: the texture upright
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = _points.size()
	for k in _points.size():
		mm.set_instance_transform_2d(k, Transform2D(0.0, _points[k]))
		var s0 := float(k % (POINT_NUMBER * 2)) / (POINT_NUMBER * 2)  # resetHighlight3: start scale / SCALE
		mm.set_instance_custom_data(k, Color(1.0 - s0, 0, 0, 0))
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SPARKLE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	var region := Rect2(Vector2.ZERO, Vector2.ONE)
	var tex: Texture2D = _tex
	if _tex is AtlasTexture and (_tex as AtlasTexture).atlas:
		var at := _tex as AtlasTexture
		var full := at.atlas.get_size()
		region = Rect2(at.region.position / full, at.region.size / full)
		tex = at.atlas
	mat.set_shader_parameter("region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
	mat.set_shader_parameter("scale_max", SCALE)
	mat.set_shader_parameter("duration", DURATION)
	_sparkles = MultiMeshInstance2D.new()
	_sparkles.name = "_sparkles"
	_sparkles.multimesh = mm
	_sparkles.texture = tex
	_sparkles.material = mat
	add_child(_sparkles)


func highlight3() -> void:
	visible = true
	_running = true


func stopHighlight() -> void:
	visible = false
	_running = false
