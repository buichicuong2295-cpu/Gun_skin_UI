## EffectGlowRect — ported from src/game/effect/EffectGlowRect.js, the highlight3 effect only (sparkles running
## around a width x height rectangle: 4 x POINT_NUMBER additive "wheel_eff_congrate.png" sprites whose scales shrink
## and restart, so a wave travels along the border). Drawn in _draw instead of 800 sprites.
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
var _scales: PackedFloat32Array = PackedFloat32Array()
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
	_scales.resize(_points.size())


func _resetHighlight3() -> void:
	var deltaScale := SCALE / (POINT_NUMBER * 2)
	for k in _scales.size():
		_scales[k] = deltaScale * (k % (POINT_NUMBER * 2))


func highlight3() -> void:
	visible = true
	_resetHighlight3()
	_running = true
	queue_redraw()


## updateHighlight3, scheduled every 0.01 s in JS: each scale shrinks by dt / DURATION * SCALE, restarts at SCALE
func _process(dt: float) -> void:
	if not _running:
		return
	var deltaScale := dt / DURATION * SCALE
	for k in _scales.size():
		_scales[k] = SCALE if _scales[k] <= 0 else _scales[k] - deltaScale
	queue_redraw()


func _draw() -> void:
	if not _running or _tex == null:
		return
	var ts := _tex.get_size()
	for k in _points.size():
		var s := _scales[k]
		if s <= 0:
			continue
		var sz := ts * s
		draw_texture_rect(_tex, Rect2(_points[k] - sz * 0.5, sz), false)


func stopHighlight() -> void:
	visible = false
	_running = false
	queue_redraw()
