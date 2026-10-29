## EndlessBossBullet — ported from src/game/endless-boss/view/play/EndlessBossBullet.js (+ EndlessBossBulletPool from
## EndlessBossBulletGroup.js as the static pool here) A bullet: sprite from the bullet config (turned up), direction,
## speed per expected frame, homing on a monster for the player's normal bullet, server config (speed, body).
## The spine bullets are EndlessBossBulletSpine / LinearStream / Bounce.
## TODO(GĐ6): VIP bullet trails (rainbow streak, sun particles, BulletTrailPool) of the player's bullets
class_name EndlessBossBullet
extends EndlessBossEntity

## key "from_type" -> pooled bullets
static var _pools := {}
const MAX_PER_KEY := 30

var _manager: EndlessBossManager = null
var _id := 0
var _from := 0
var _type := 0
var _sprite: Sprite2D = null
var _config = null
var _direction := Vector2.ZERO
var _speed := 0.0
var _targetMonster = null


## EndlessBossBullet._create: always a new one (the pool calls it)
static func _create(from: int, type: int) -> EndlessBossBullet:
	var b: EndlessBossBullet
	match type:
		ProtoEnum.endless_boss.BulletType.BulletLinearStream:
			b = EndlessBossBulletLinearStream.new()
		ProtoEnum.endless_boss.BulletType.BulletBounce:
			b = EndlessBossBulletBounce.new()
		_:
			b = EndlessBossBullet.new()
	b.syncAllChild(Ccs.EndlessBossBullet)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._manager = EndlessBossManager.getInstance()
	b._init_bullet(from, type)
	return b


## EndlessBossBullet.create: from the pool when possible
static func create(from: int, type: int) -> EndlessBossBullet:
	var pool: Array = _pools.get(_key(from, type), [])
	while not pool.is_empty():
		var b = pool.pop_back()
		if is_instance_valid(b):
			b.onGetFromPool()
			return b
	return _create(from, type)


static func _key(from: int, type: int) -> String:
	return "%d_%d" % [from, type]


static func poolPut(bullet: EndlessBossBullet) -> void:
	if not is_instance_valid(bullet):
		return
	var key := _key(bullet._from, bullet._type)
	if not _pools.has(key):
		_pools[key] = []
	if _pools[key].size() >= MAX_PER_KEY:
		bullet.queue_free()
		return
	bullet.resetForPool()
	if bullet.get_parent():
		bullet.get_parent().remove_child(bullet)
	_pools[key].append(bullet)


static func poolPutGroup(bulletGroup) -> void:
	var bullets: Array = bulletGroup.getBullets()
	var i := bullets.size()
	while i > 0:
		i -= 1
		poolPut(bullets[i])
	bullets.clear()


static func poolClear() -> void:
	for key in _pools:
		for b in _pools[key]:
			if is_instance_valid(b):
				PoolIngame.freeOrphan(b)  # pooled = out of the tree: freed now (an app kill flushes the queue too late)
	_pools = {}


func _init_bullet(from: int, type: int) -> void:
	_from = from
	_type = type
	_config = EndlessBossConfig.EBBullet.getConfig(from, type)
	if _config == null:
		push_warning("[EndlessBossBullet] <_init> config not found %d %d" % [from, type])
		return
	_addSprite()


func _addSprite() -> void:
	var frames = _config.get("frames")
	if not frames:
		push_warning("[EndlessBossBullet] <_addSprite> frames is null")
		return
	_sprite = Sprite2D.new()
	_sprite.texture = ResMgr.getTexture(frames[0])
	(ui("_nodeBullet") as Control).add_child(_sprite)
	# the bullet art goes left -> right: turned to go up
	_sprite.rotation_degrees = -90
	setScale(float(_config.scale) * EndlessBossUtils.getPlayElementsScale())


func setID(id: int) -> void: _id = id
func getID() -> int: return _id
func setSpeed(speed: float) -> void: _speed = speed
func setTargetMonster(monster) -> void: _targetMonster = monster


func isFromPlayer() -> bool:
	return _from == ProtoEnum.endless_boss.ActorType.ActorPlayer


func getScreenRotation() -> float:
	return getRotation()


func setDirection(v: Vector2) -> void:
	_direction = v.normalized() if v.length() > 0 else Vector2.ZERO
	setRotation(90 - rad_to_deg(atan2(_direction.y, _direction.x)))


## TODO(GĐ6): the trail of the player's bullets
func createTrail() -> void:
	pass


## homing: re-aim at the target until it is dead / off screen or the bullet went past it
func _updateHomingDirection() -> void:
	var target = _targetMonster
	if target == null:
		return
	if not is_instance_valid(target) or target.isDead() or not target.isInsideScreen():
		_targetMonster = null
		return
	var bulletPos: Vector2 = getPosition()
	var targetPos = target.getPosition()
	if targetPos == null:
		_targetMonster = null
		return
	var player = _manager.getPlayLayer().getPlayer()
	var playerPos = player.getPosition() if player else null
	if playerPos != null and bulletPos.distance_to(playerPos) >= (targetPos as Vector2).distance_to(playerPos):
		_targetMonster = null
		return
	setDirection(targetPos - bulletPos)


func updatePosition(dt: float) -> void:
	_updateHomingDirection()
	var curPos: Vector2 = getPosition()
	var timeScale := dt / EndlessBossUtils.EXPECTED_DT
	setPosition(Vector2(_direction.x * _speed * timeScale + curPos.x, _direction.y * _speed * timeScale + curPos.y))
	_updateDebugCircles()


func resetForPool() -> void:
	visible = false
	setRotation(0)
	_speed = 0
	_direction = Vector2.ZERO
	_targetMonster = null
	_id = 0
	_removeDebugCircles()


func onGetFromPool() -> void:
	visible = true


func remove() -> void:
	poolPut(self)


func hit() -> void:
	_stop()


func onHitPlayer() -> void:
	remove()


## elapsedTime: ms
func setElapsedTime(_elapsedTime: float) -> void:
	pass


func isExpired() -> bool:
	return false


## extra data of the BulletGroup proto (bounce) or null
func getProtobufExtra():
	return null


func restoreFromProtobuf(_bulletGroupInfo) -> void:
	pass


func _stop() -> void:
	_speed = 0
	_direction = Vector2.ZERO


## endless_boss.BulletConfig
func setConfig(config) -> void:
	var normalConfig = config.get("normal") if config else null
	if not normalConfig:
		return
	setSpeed(float(normalConfig.get("speed", 0)))
	setBodyId(int(normalConfig.get("bodyID", 0)))


func setConfigByType(bulletConfig, type: int) -> void:
	var B := ProtoEnum.endless_boss.BulletType
	var activeConfig
	match type:
		B.BulletLaser: activeConfig = bulletConfig.get("laser")
		B.BulletChain: activeConfig = bulletConfig.get("chain")
		B.BulletLaserChain: activeConfig = bulletConfig.get("laserChain")
		_: activeConfig = bulletConfig.get("normal")
	if not activeConfig:
		return
	setSpeed(float(activeConfig.get("speed", 0)))
	setBodyId(int(activeConfig.get("bodyID", 0)))


func canBeHitByPlayer() -> bool:
	return true


## still in its damage window for the player
func canDamagePlayer() -> bool:
	return true
