## EndlessBossBulletGroup — ported from src/game/endless-boss/view/play/EndlessBossBulletGroup.js
## The bullets of one fire: id, from actor, type, damage per bullet, crit factor, spawn time, the reserved bullets
## (ids + positions before they appear), the owner skill, chain state; collisions, damage, the proto.
class_name EndlessBossBulletGroup
extends RefCounted

var _id := 0
var _from := 0
var _type := 0
var _bullets: Array = []
## damage of one bullet
var _damage := 0.0
var _critDamage := 1.0
var _isCritical := false
## ms of play (0 = now)
var _spawnTime := 0
## [{id, position (Cocos)}] or null
var _reservedBullets = null
var _isInsideScreen := true
var _ownerSkill = null
var _pulseWarning := false
## chain bullets / laser chain
var _chainCount := 0
var _visitedMonsters: Array = []
var _chainDamageRatio = null


static func create(from: int, type: int) -> EndlessBossBulletGroup:
	var g := EndlessBossBulletGroup.new()
	g._from = from
	g._type = type
	return g


func setOwnerSkill(skill) -> void: _ownerSkill = skill
func getOwnerSkill(): return _ownerSkill
func setID(id: int) -> void: _id = id
func getID() -> int: return _id
func setDamage(damage: float) -> void: _damage = damage
func setCritDamage(critDamage: float) -> void: _critDamage = critDamage
func setSpawnTime(spawnTime) -> void: _spawnTime = int(spawnTime) if spawnTime else 0
func getSpawnTime() -> int: return _spawnTime
func setPulseWarning(value: bool) -> void: _pulseWarning = value
func getPulseWarning() -> bool: return _pulseWarning
func reserveBullets(dataList: Array) -> void: _reservedBullets = dataList
func getReservedBullets(): return _reservedBullets
func clearReservedBullets() -> void: _reservedBullets = null
func isCritical() -> bool: return _isCritical
func getFrom() -> int: return _from
func getType() -> int: return _type
func getBullets() -> Array: return _bullets
func addBullet(bullet) -> void: _bullets.append(bullet)


func updateBullets(dt: float) -> void:
	if checkAndClearBullet():
		return
	var cntOutMap := 0
	for bullet in _bullets:
		bullet.updatePosition(dt)
		if not bullet.isInsideScreen():
			cntOutMap += 1
	_isInsideScreen = cntOutMap < _bullets.size()


## the laser bullets are symbolic: no node
func checkAndClearBullet() -> bool:
	if EndlessBossConfig.EBBullet.isIgnoreCreateAndUpdate(_type):
		var i := _bullets.size()
		while i > 0:
			i -= 1
			_bullets[i].remove()
		_bullets = []
		return true
	return false


func isInsideScreen() -> bool: return _isInsideScreen


func remove() -> void:
	EndlessBossBullet.poolPutGroup(self)


func isInCollisionWith(entity) -> bool:
	if EndlessBossConfig.EBBullet.isIgnoreCreateAndUpdate(_type):
		return false
	# a chain bullet skips the monsters it already hit
	if _type == ProtoEnum.endless_boss.BulletType.BulletChain and entity.getID() in _visitedMonsters:
		return false
	for b in _bullets:
		if entity.isInCollisionWith(b):
			return true
	return false


## a LinearStream group hurts only during its lifetime
func isCollidableWithPlayer() -> bool:
	for b in _bullets:
		if b.canDamagePlayer():
			return true
	return false


func getTotalDamage(isCritical_: bool) -> float:
	_isCritical = isCritical_
	var damage := 0.0
	for _b in _bullets:
		damage += _getDamage(isCritical_)
	return damage


func _getDamage(isCritical_: bool) -> float:
	var damage := _damage
	if isCritical_:
		damage *= _critDamage
	return roundf(damage)


func hit() -> void:
	for b in _bullets:
		b.hit()


func onHitPlayer() -> void:
	for b in _bullets:
		b.onHitPlayer()


func isFromPlayer() -> bool:
	return _from == ProtoEnum.endless_boss.ActorType.ActorPlayer


## endless_boss.BulletGroup
func createProtobuf() -> Dictionary:
	var data := {id = _id, from = _from, type = _type, bullets = _createProtobufBullets(), spawnTime = _spawnTime}
	if not _bullets.is_empty():
		var extra = _bullets[0].getProtobufExtra()
		if extra:
			data.merge(extra, true)
	return data


func _createProtobufBullets() -> Array:
	if _reservedBullets != null:
		return _reservedBullets.map(func(d): return {id = d.id,
			position = EndlessBossUtils.getProtoPositionFromScreenPos(d.position, 0)})
	return _bullets.map(func(b): return {id = b.getID(),
		position = EndlessBossUtils.getProtoPositionFromScreenPos(b.getPosition(), b.getScreenRotation())})
