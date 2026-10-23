## EffectGlowRect — ported from src/game/effect/EffectGlowRect.js, the highlight3 effect only (sparkles running
## around a width x height rectangle: 4 x POINT_NUMBER additive "wheel_eff_congrate.png" sprites whose scales shrink
## and restart, so a wave travels along the border). One MultiMesh: the shader shrinks each sparkle from its phase and
## TIME, nothing runs on the CPU per frame (the per-frame loop + 800 draw_texture_rect made the lobby stutter).
## Node2D: origin = rectangle centre (Cocos position of the widget).
## highlight3 also shows the outer glow 9-slice (_glowOut4).
## highlight: the 2 inner glow 9-slices (GLow_In_Rect) pulse out every 2 s, the 2 HighLight.png streaks run along the
## top / bottom edges every 3 s, the outer glow shown, the sparkles hidden; highlight2: only the streaks, the
## sparkles still (their reset sizes). Everything additive.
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
	e._initGlowIn()
	e._initGlowOut()
	e._initHighlights()
	e.stopHighlight()
	return e


## _glowIn1 (z 0, under the sparkles) / _glowIn2 (z 1): GLow_In_Rect 9-slices of width x height, scaled from the centre
var _glowIn1: NinePatchRect = null
var _glowIn2: NinePatchRect = null
var _highlight1: Sprite2D = null
var _highlight2: Sprite2D = null
var _posHighlight := Vector2.ZERO  # Cocos (y up)
var _tweens: Array = []


func _initGlowIn() -> void:
	var inTex := ResMgr.getFrame("GLow_In_Rect.png")
	if inTex == null:
		return
	var ts := inTex.get_size()
	for k in 2:
		var g := NinePatchRect.new()
		g.name = "_glowIn%d" % (k + 1)
		g.texture = inTex
		g.patch_margin_left = int(ts.x / 3)
		g.patch_margin_right = int(ts.x / 3)
		g.patch_margin_top = int(ts.y / 3)
		g.patch_margin_bottom = int(ts.y / 3)
		g.size = Vector2(_width, _height)
		g.position = -g.size * 0.5
		g.pivot_offset = g.size * 0.5
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.use_parent_material = true
		add_child(g)
		if k == 0:
			_glowIn1 = g
			move_child(g, 0)
		else:
			_glowIn2 = g


## _highlight1 (z 4) / _highlight2 (z 5, flipped): HighLight.png at the top right / bottom left corner
func _initHighlights() -> void:
	var tex := ResMgr.getFrame("HighLight.png")
	for k in 2:
		var h := Sprite2D.new()
		h.name = "_highlight%d" % (k + 1)
		h.texture = tex
		h.use_parent_material = true
		add_child(h)
		if k == 0:
			_highlight1 = h
		else:
			_highlight2 = h
	var hw := tex.get_size().x if tex else 0.0
	_posHighlight = Vector2(_width * 0.5 - hw * 0.4 * 0.5 - 10, _height * 0.5 + 2.49)


func _resetGlowIn(g: NinePatchRect) -> void:
	if g:
		g.scale = Vector2.ONE
		g.modulate.a = 0


func _resetHighlight(h: Sprite2D, flip: bool) -> void:
	if h == null:
		return
	h.modulate.a = 0
	h.scale = Vector2(0.4, -0.7 if flip else 0.7)
	var p := -_posHighlight if flip else _posHighlight
	h.position = Vector2(p.x, -p.y)


## resetEffect: glows / highlights back to their start, the sparkles to their reset sizes, the outer glow shown
func _resetEffect() -> void:
	for t in _tweens:
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	_tweens = []
	_resetGlowIn(_glowIn1)
	_resetGlowIn(_glowIn2)
	_resetHighlight(_highlight1, false)
	_resetHighlight(_highlight2, true)
	if _glowOut4:
		_glowOut4.scale = Vector2.ONE
		_glowOut4.modulate.a = 1
	_setSparklesRunning(false)


func _loop(node: Node) -> Tween:
	var t := node.create_tween().set_loops()
	_tweens.append(t)
	return t


## JS highlight: glow in 1 fades 5 / 10 frames + grows to 1.4385 x 1.7 in 20 frames, glow in 2 the same 8 frames
## later (to 1.5069 x 2), both every 60 frames; the outer glow shown; then the streaks (highlight2)
func highlight() -> void:
	_resetEffect()
	visible = true
	if _sparkles:
		_sparkles.visible = false
	_showParts(true)
	for k in 2:
		var g: NinePatchRect = _glowIn1 if k == 0 else _glowIn2
		if g == null:
			continue
		var d := 0.0 if k == 0 else 8 / FPS
		var a := _loop(g)
		if d > 0:
			a.tween_interval(d)
		a.tween_property(g, "modulate:a", 1.0, 5 / FPS)
		a.tween_property(g, "modulate:a", 0.0, (10 if k == 0 else 9) / FPS)
		a.tween_interval((45 if k == 0 else 38) / FPS)
		var sc := _loop(g)
		if d > 0:
			sc.tween_interval(d)
		sc.tween_property(g, "scale", Vector2(1.4385, 1.7) if k == 0 else Vector2(1.5069, 2), 20 / FPS)
		sc.tween_interval((40 if k == 0 else 32) / FPS)
		sc.tween_callback(_resetGlowIn.bind(g))
	_runHighlights()


## JS highlight2: the streaks only (the glows stay transparent), the sparkles shown still
func highlight2() -> void:
	_resetEffect()
	visible = true
	if _sparkles:
		_sparkles.visible = true
	_showParts(true)
	_runHighlights()


const FPS := 30.0


## each streak every 90 frames: fades in 10, stays 25, fades out 15; runs 60 frames to the other side (5 px further);
## scale 0.4 x 0.7 -> 1.1 x 0.7 (20 frames) -> 0.6 x 0.3 (40 frames); _highlight2 mirrored (bottom edge, y flipped)
func _runHighlights() -> void:
	for k in 2:
		var h: Sprite2D = _highlight1 if k == 0 else _highlight2
		if h == null:
			continue
		var sy := 1.0 if k == 0 else -1.0
		var from := _posHighlight if k == 0 else -_posHighlight
		var to := Vector2(-(_posHighlight.x + 5), _posHighlight.y) if k == 0 else Vector2(_posHighlight.x + 5, -_posHighlight.y)
		var a := _loop(h)
		a.tween_callback(func(): h.modulate.a = 0)
		a.tween_property(h, "modulate:a", 1.0, 10 / FPS)
		a.tween_interval(25 / FPS)
		a.tween_property(h, "modulate:a", 0.0, 15 / FPS)
		a.tween_interval(40 / FPS)
		var m := _loop(h)
		m.tween_callback(func(): h.position = Vector2(from.x, -from.y))
		m.tween_property(h, "position", Vector2(to.x, -to.y), 60 / FPS)
		m.tween_interval(30 / FPS)
		var sc := _loop(h)
		sc.tween_callback(func(): h.scale = Vector2(0.4, 0.7 * sy))
		sc.tween_property(h, "scale", Vector2(1.1, 0.7 * sy), 20 / FPS)
		sc.tween_property(h, "scale", Vector2(0.6, 0.3 * sy), 40 / FPS)
		sc.tween_interval(30 / FPS)


func _showParts(v: bool) -> void:
	for n in [_glowIn1, _glowIn2, _glowOut4, _highlight1, _highlight2]:
		if n:
			n.visible = v


func _setSparklesRunning(v: bool) -> void:
	if _sparkles and _sparkles.material:
		(_sparkles.material as ShaderMaterial).set_shader_parameter("running", 1.0 if v else 0.0)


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
uniform float running = 1.0;  // 0: still at the resetHighlight3 sizes (highlight2)
void vertex() {
	// JS updateHighlight3: the scale drops SCALE -> 0 in DURATION then restarts at SCALE; INSTANCE_CUSTOM.r = the
	// part of that cycle already gone at the start (resetHighlight3: k % 400 steps of SCALE / 400)
	VERTEX *= scale_max * (1.0 - fract(INSTANCE_CUSTOM.r + running * TIME / duration));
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
	_resetEffect()
	_showParts(false)
	if _glowOut4:
		_glowOut4.visible = true
	if _sparkles:
		_sparkles.visible = true
	_setSparklesRunning(true)
	visible = true
	_running = true


func stopHighlight() -> void:
	for t in _tweens:
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	_tweens = []
	_showParts(false)
	visible = false
	_running = false
