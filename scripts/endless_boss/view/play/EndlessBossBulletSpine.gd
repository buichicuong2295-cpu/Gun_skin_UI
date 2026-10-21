## EndlessBossBulletSpine — ported from EndlessBossBulletSpine in src/game/endless-boss/view/play/EndlessBossBullet.js
## A spine bullet (boss 3): the atlas + animation of the bullet config; the animation restarts when reused.
class_name EndlessBossBulletSpine
extends EndlessBossBullet

var _spine: EndlessBossSpine = null


func _init_bullet(from: int, type: int) -> void:
	_from = from
	_type = type
	_config = EndlessBossConfig.EBBullet.getConfig(from, type)
	if _config == null:
		push_warning("[EndlessBossBullet] <_init> config not found %d %d" % [from, type])
		return
	_addSpine()
	setScale(EndlessBossUtils.getPlayElementsScale())


func _addSpine() -> void:
	var spineConfig = _config.get("spine")
	if not spineConfig:
		push_warning("[EndlessBossBullet] <_addSpine> spine is null")
		return
	_spine = EndlessBossSpine.make(spineConfig.atlas)
	(ui("_nodeBullet") as Control).add_child(_spine)
	_runAnimation(spineConfig.animation)
	setScale(float(_config.scale))


func _runAnimation(animation: String) -> void:
	_spine.runAnimation(animation)


func remove() -> void:
	poolPut(self)


func onGetFromPool() -> void:
	super()
	if not _spine or not _config or not _config.get("spine"):
		return
	_spine.resumeAnimation()
	_runAnimation(_config.spine.animation)


func onHitPlayer() -> void:
	_removeDebugCircles()
