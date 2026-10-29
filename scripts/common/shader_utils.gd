## ShaderUtils — ported subset of src/utils/ShaderUtils.js (+ AnimationUtils.lightSweep, CKAnimationUtils.js):
## lightSweep (LightSweep.fsh, a band running forever), lightSweep2 (LightSweep2.fsh, one band at u_pivot),
## animLightSweep = AnimationUtils.lightSweep (u_pivot -1 -> 2 in timeEach, then delay, `repeat` times or forever),
## clearGLProgramState. The shaders read the node's local position / its rect (v_transformTexCoord: the sprite frame),
## so a Control (TextureRect, button, 9-slice), a Label or a centred Sprite2D all work.
class_name ShaderUtils
extends RefCounted

const META_TWEEN := &"_lightSweepTween"


## ShaderUtils.lightSweep(widgetOrSprite)
static func lightSweep(node: CanvasItem) -> ShaderMaterial:
	return _apply(node, Res.shader_light_sweep)


## ShaderUtils.lightSweep2(widgetOrSprite, pivot, angle, width, bright): keeps the material when it is already there
static func lightSweep2(node: CanvasItem, pivot: float = 0.5, angle: float = 60, width: float = 1, bright: float = 0.7) -> ShaderMaterial:
	var mat := node.material as ShaderMaterial
	if mat == null or mat.shader == null or mat.shader.resource_path != Res.shader_light_sweep2:
		mat = _apply(node, Res.shader_light_sweep2)
	if mat:
		mat.set_shader_parameter("u_pivot", pivot)
		mat.set_shader_parameter("u_angle", angle)
		mat.set_shader_parameter("u_width", width)
		mat.set_shader_parameter("u_bright", bright)
	return mat


## AnimationUtils.lightSweep(widgetOrSprite, timeEach = 1.5, delay = 1, angle = 60, repeat = -1, width = 1, bright = 0.7):
## each sweep moves the pivot -1 -> 2 in timeEach (the pivot keeps going during the delay, off the node); repeat > 0
## stops after that many sweeps (the band left off the node)
static func animLightSweep(node: CanvasItem, timeEach: float = 1.5, delay: float = 1, angle: float = 60, repeat: int = -1,
		width: float = 1, bright: float = 0.7) -> void:
	if not is_instance_valid(node):
		return
	_killTween(node)
	var mat := lightSweep2(node, -1, angle, width, bright)
	if mat == null or timeEach <= 0:
		return
	var total := timeEach + delay
	var t := node.create_tween()
	if repeat > 0:
		t.set_loops(repeat)
	else:
		t.set_loops()
	t.tween_method(func(v: float): mat.set_shader_parameter("u_pivot", v), -1.0, 3.0 * total / timeEach - 1.0, total)
	node.set_meta(META_TWEEN, t)


## ShaderUtils.clearGLProgramState(widgetOrSprite): back to the default shader
static func clearGLProgramState(node: CanvasItem) -> void:
	if not is_instance_valid(node):
		return
	_killTween(node)
	node.material = null


static func _killTween(node: CanvasItem) -> void:
	if node.has_meta(META_TWEEN):
		var t = node.get_meta(META_TWEEN)
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
		node.remove_meta(META_TWEEN)


## the node's rect in its local space: a Control its size, a Sprite2D / TextureRect-like node its texture
static func _apply(node: CanvasItem, shaderPath: String) -> ShaderMaterial:
	if not is_instance_valid(node):
		return null
	var mat := ShaderMaterial.new()
	mat.shader = load(shaderPath)
	var rect := _localRect(node)
	mat.set_shader_parameter("u_size", rect.size)
	mat.set_shader_parameter("u_origin", rect.position)
	node.material = mat
	if node is Control and not (node as Control).resized.is_connected(_onResized.bind(node)):
		(node as Control).resized.connect(_onResized.bind(node))
	return mat


static func _onResized(node: Control) -> void:
	var mat := node.material as ShaderMaterial
	if mat and mat.shader and mat.shader.resource_path in [Res.shader_light_sweep, Res.shader_light_sweep2]:
		mat.set_shader_parameter("u_size", node.size)


static func _localRect(node: CanvasItem) -> Rect2:
	if node is Control:
		return Rect2(Vector2.ZERO, (node as Control).size)
	if node is Sprite2D:
		return (node as Sprite2D).get_rect()
	return Rect2(Vector2.ZERO, Vector2(100, 100))
