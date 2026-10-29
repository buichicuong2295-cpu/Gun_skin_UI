## EndlessBossBulletWarning — ported from EndlessBossBulletWarning (+ EndlessBossBulletWarningPool) in
## src/game/endless-boss/view/play/EndlessBossBullet.js
## The mark where a water column will fall (boss aura spine sized to the bullet body), shown with its pending
## bullet group; the one under the player pulses. No damage, no collision.
class_name EndlessBossBulletWarning
extends Node2D

const LOGTAG := "[EndlessBossBulletWarning]"
const ANIM_NAME := "idle"
const PULSE_ANIM_NAME := "atk"
const SPINE_REFERENCE_SIZE := 240.0
const FALLBACK_SCALE := 1.0
const APPEAR_DURATION := 0.05
const PULSE_DURATION := 0.6
const PULSE_PEAK_FACTOR := 2.3
const SPINE_OPACITY := 180
const POOL_MAX := 50

static var _pool: Array = []

var _spine: EndlessBossSpine = null
var _pulseSpine: EndlessBossSpine = null
var _pulseActive := false
var _bulletGroupId := 0
var _targetScale := 1.0
var _radius := 0.0
var _cpos := Vector2.ZERO
var _tween: Tween = null
var _pulseTween: Tween = null


static func create() -> EndlessBossBulletWarning:
	while not _pool.is_empty():
		var w = _pool.pop_back()
		if is_instance_valid(w):
			w.visible = true
			return w
	var n := EndlessBossBulletWarning.new()
	n._spine = EndlessBossSpine.make(Res.spine_endless_boss_ingame_boss_aura)
	n.add_child(n._spine)
	n._spine.modulate.a = SPINE_OPACITY / 255.0
	n._pulseSpine = EndlessBossSpine.make(Res.spine_endless_boss_ingame_boss_aura)
	n._pulseSpine.visible = false
	n.add_child(n._pulseSpine)
	return n


static func poolPut(w: EndlessBossBulletWarning) -> void:
	if not is_instance_valid(w):
		return
	if _pool.size() >= POOL_MAX:
		w.queue_free()
		return
	w.resetForPool()
	if w.get_parent():
		w.get_parent().remove_child(w)
	_pool.append(w)


static func poolClear() -> void:
	for w in _pool:
		if is_instance_valid(w):
			PoolIngame.freeOrphan(w)  # pooled = out of the tree: freed now (an app kill flushes the queue too late)
	_pool = []


## position: Cocos (play space)
func setup(bulletGroupId: int, pos: Vector2, bodyId: int, pulseOnArrive: bool) -> void:
	_bulletGroupId = bulletGroupId
	_cpos = pos
	position = EndlessBossEntity.toView(pos)
	var body = EndlessBossConfig.EBBody.getBodyById(bodyId)
	if body and body.size() > 0 and float(body[0].radius) > 0:
		_radius = float(body[0].radius) * EndlessBossUtils.getPlayElementsScale()
		_targetScale = float(body[0].radius) * 2 / SPINE_REFERENCE_SIZE * EndlessBossUtils.getPlayElementsScale()
	else:
		push_warning(LOGTAG + " <setup> invalid bodyId, fallback scale %d" % bodyId)
		_radius = 0
		_targetScale = FALLBACK_SCALE
	_spine.setAnimation(0, ANIM_NAME, true)
	scale = Vector2.ZERO
	modulate.a = 0
	visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2.ONE * _targetScale, APPEAR_DURATION)
	_tween.tween_property(self, "modulate:a", 1.0, APPEAR_DURATION)
	_tween.chain().tween_callback(func():
		if pulseOnArrive:
			setPulseActive(true))


func getPosition() -> Vector2:
	return _cpos


func resetForPool() -> void:
	_bulletGroupId = 0
	if _tween:
		_tween.kill()
		_tween = null
	modulate.a = 1
	if _spine:
		_spine.clearTracks()
	setPulseActive(false)


## the pulse (atk loop, grows and fades) while the player stands on it
func setPulseActive(active: bool) -> void:
	if _pulseActive == active:
		return
	_pulseActive = active
	if not _pulseSpine:
		return
	if _pulseTween:
		_pulseTween.kill()
		_pulseTween = null
	if not active:
		_pulseSpine.visible = false
		return
	var spine := _pulseSpine
	spine.setAnimation(0, PULSE_ANIM_NAME, true)
	spine.visible = true
	_pulseTween = spine.create_tween().set_loops()
	_pulseTween.tween_callback(func():
		spine.scale = Vector2.ONE
		spine.modulate.a = 1.0)
	_pulseTween.tween_property(spine, "scale", Vector2.ONE * PULSE_PEAK_FACTOR, PULSE_DURATION)
	_pulseTween.parallel().tween_property(spine, "modulate:a", 0.0, PULSE_DURATION)


func getBulletGroupId() -> int: return _bulletGroupId
func getRadius() -> float: return _radius
func getTargetScale() -> float: return _targetScale
