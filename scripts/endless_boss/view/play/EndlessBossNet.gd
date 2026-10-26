## EndlessBossNet — ported from src/game/endless-boss/view/play/EndlessBossNet.js (+ EndlessBossNetPool)
## The net where a bullet hits: pops (1.4 / 0.9 / 1.1 x play scale) while fading out, then back to the pool.
class_name EndlessBossNet
extends BaseNode

const POOL_MAX := 20
static var _pool: Array = []

var _tween: Tween = null
var _cpos := Vector2.ZERO


static func create() -> EndlessBossNet:
	while not _pool.is_empty():
		var n = _pool.pop_back()
		if is_instance_valid(n):
			n.visible = true
			return n
	var net := EndlessBossNet.new()
	net.syncAllChild(Ccs.EndlessBossNet)
	net.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return net


static func poolPut(net: EndlessBossNet) -> void:
	if not is_instance_valid(net):
		return
	if _pool.size() >= POOL_MAX:
		net.queue_free()
		return
	net.resetForPool()
	if net.get_parent():
		net.get_parent().remove_child(net)
	_pool.append(net)


static func poolClear() -> void:
	for n in _pool:
		if is_instance_valid(n):
			PoolIngame.freeOrphan(n)  # pooled = out of the tree: freed now (an app kill flushes the queue too late)
	_pool = []


## Cocos (play space)
func setPosition(p: Vector2) -> void:
	_cpos = p
	position = EndlessBossEntity.toView(p)


func setImgNetScale(s: float = 1) -> void:
	(ui("_imgNet") as Control).scale = Vector2.ONE * (s if s else 1.0)


func show_net(callback: Callable) -> void:
	modulate.a = 1
	if _tween:
		_tween.kill()
	var es := EndlessBossUtils.getPlayElementsScale()
	# spawn(fadeOut 0.5, scale 1.4 -> 0.9 -> 1.1 in 0.1 s steps) then the callback
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	_tween.tween_property(self, "scale", Vector2.ONE * 1.4 * es, 0.1)
	_tween.tween_property(self, "scale", Vector2.ONE * 0.9 * es, 0.1).set_delay(0.1)
	_tween.tween_property(self, "scale", Vector2.ONE * 1.1 * es, 0.1).set_delay(0.2)
	_tween.chain().tween_callback(callback)


func resetForPool() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	visible = false
	modulate.a = 1
	scale = Vector2.ONE
	rotation = 0
