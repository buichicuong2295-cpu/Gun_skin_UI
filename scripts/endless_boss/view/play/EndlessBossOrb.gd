## EndlessBossOrb — ported from src/game/endless-boss/view/play/EndlessBossOrb.js (EndlessBossOrb)
## A dropped orb: its picture, body from the server orb config; eaten = jumps once then flies to the player
## (1500 px/s) and tells it (onEatOrbDone). The HUD one is EndlessBossHudOrb.
class_name EndlessBossOrb
extends EndlessBossEntity

var _id := 0
var _type := 0
var _config = null
var _nodeTo = null
var _flying := false
var _spineLevelUp: EndlessBossSpine = null
var _spineLevelMax: EndlessBossSpine = null


static func create(id: int, type: int) -> EndlessBossOrb:
	var orb := EndlessBossOrb.new()
	orb._build()
	orb.setData(id, type)
	orb.setScale(EndlessBossUtils.getPlayElementsScale())
	return orb


## the layout (+ the 2 orb spines of the _ccs ctor), fillContainer(_layoutRoot)
func _build() -> void:
	syncAllChild(Ccs.EndlessBossOrb)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var root: Control = ui("_layoutRoot")
	size = root.size
	pivot_offset = size * 0.5  # the orb's anchor is its centre
	# alignCenter(_layoutRoot): the layout fills the orb (the converter left it around the zero-size root's origin)
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.position = Vector2.ZERO
	_spineLevelUp = _attachSpine("_spineLevelUp", "fx_orb", 0.8)
	_spineLevelMax = _attachSpine("_spineLevelMax", "fx_max", 0.6)
	(ui("_imgFrame") as Control).visible = false
	(ui("_imgBlack") as Control).visible = false
	(ui("_txtLevel") as Control).visible = false
	(ui("_txtMax") as Control).visible = false
	_spineLevelUp.setTimeScale(0)
	_spineLevelMax.setTimeScale(0)


func _attachSpine(holderName: String, anim: String, s: float) -> EndlessBossSpine:
	var holder: Control = ui(holderName)
	var sp := EndlessBossSpine.make(Res.spine_endless_boss_ingame_orb, anim, true)
	holder.add_child(sp)
	sp.position = holder.pivot_offset
	sp.scale = Vector2.ONE * s
	holder.visible = false
	return sp


func setData(id: int, type: int) -> void:
	_id = id
	_type = type
	_config = EndlessBossConfig.EBOrb.getConfig(type)
	if _config:
		UIUtils.loadTexture(ui("_imgOrb"), _config.img)
		if _config.get("imgSkill"):
			UIUtils.loadTexture(ui("_imgOrbSkill"), _config.imgSkill)


## endless_boss.OrbConfig
func setServerConfig(serverConfig) -> void:
	setBodyId(int(serverConfig.get("bodyID", 0)))


## the orb's centre at p (Cocos)
func setPosition(p: Vector2) -> void:
	_cpos = p
	position = toView(p) - pivot_offset


func getID() -> int: return _id
func getType() -> int: return _type


func getScreenRotation() -> float:
	return 0


## cc.jumpTo(0.5, x +- 20, y, 20, 1) then flies to nodeTo
func runEffectEat(nodeTo) -> void:
	_nodeTo = nodeTo
	var p: Vector2 = getPosition()
	var to := Vector2(p.x + randi_range(-20, 20), p.y)
	var t := create_tween()
	t.tween_method(func(k: float):
		var x := lerpf(p.x, to.x, k)
		var y := lerpf(p.y, to.y, k) + 20 * 4 * k * (1 - k)
		setPosition(Vector2(x, y)), 0.0, 1.0, 0.5)
	t.tween_callback(func():
		_updateDebugCircles()
		_flying = true)


func finishTutorial() -> void:
	if _nodeTo:
		_flying = true


func _process(dt: float) -> void:
	if not _flying:
		return
	if not is_instance_valid(_nodeTo):
		_removeDebugCircles()
		queue_free()
		return
	var orbPos: Vector2 = getPosition()
	var toPos: Vector2 = _nodeTo.getPosition()
	var dir := toPos - orbPos
	var dist := dir.length()
	if dist < 10:
		if _nodeTo.has_method("onEatOrbDone"):
			_nodeTo.onEatOrbDone(self)
		_removeDebugCircles()
		_flying = false
		queue_free()
		return
	var stepDistance := 1500 * dt
	var finalStep := dir if dist < stepDistance else dir.normalized() * stepDistance
	setPosition(orbPos + finalStep)
	_updateDebugCircles()
