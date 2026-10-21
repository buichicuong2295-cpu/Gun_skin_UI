## EndlessBossMonster — ported from src/game/endless-boss/view/play/EndlessBossMonster.js (EndlessBossMonster)
## A monster on its orbit: spine of the monster config, follows the orbit points (DEFAULT_FPS points a second x
## speed), turns along it, red flash when hit, caught = shrinks and fades; drops orbs / fragments when killed.
## The bosses are EndlessBossBoss (+ Boss01 / 02 / 03).
class_name EndlessBossMonster
extends EndlessBossActor

var _playLayer = null
var _id := 0
var _spineMonster: EndlessBossSpine = null
var _config = null
var _isMovingDone := false
var _dropOrbs: Array = []
var _dropOrbsFullHp: Array = []
## 1 = the orbit speed, 2 = twice, 0.5 = half
var _speed := 1.0
var _currentOrbitIndex := 0
var _followingOrbitIndex := 0
## seconds since the current point
var _followingOrbitTime := 0.0
var _isAppeared := false
var _fragments := 0
var listPoints: Array = []
## ms
var appearTime := 0.0
var _timePerOrbitMoveToPath := 0.0
var _isMovingToPath := false
var _hitTween: Tween = null


static func create(type: int) -> EndlessBossMonster:
	var m: EndlessBossMonster
	match type:
		ProtoEnum.endless_boss.ActorType.MonsterBoss1:
			m = EndlessBossBoss01.new()
		ProtoEnum.endless_boss.ActorType.MonsterBoss2:
			m = EndlessBossBoss02.new()
		ProtoEnum.endless_boss.ActorType.MonsterBoss3:
			m = EndlessBossBoss03.new()
		_:
			m = EndlessBossMonster.new()
	m.syncAllChild(Ccs.EndlessBossMonster)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m._playLayer = EndlessBossManager.getInstance().getPlayLayer()
	# no buff for the monsters: the phase bonuses only
	m._buffData = EndlessBossBuffData.Monster.new()
	m._init_monster(type)
	return m


func _init_monster(type: int) -> void:
	_setType(type)
	_addSpine()
	_addAura()
	setScale(EndlessBossUtils.getPlayElementsScale())
	_onCreated()


## the bosses add their own skills here
func _onCreated() -> void:
	pass


func _setType(type: int) -> void:
	super(type)
	_config = EndlessBossConfig.EBMonster.getConfig(type)
	if _config == null:
		push_warning("[EndlessBossMonster] <_setType> config not found %d" % type)


func _nodeSpriteCenter() -> Vector2:
	return (ui("_nodeSprite") as Control).size * 0.5


func _addSpine() -> void:
	var atlas = _config.get("atlas") if _config else null
	if not atlas:
		return
	_spineMonster = EndlessBossSpine.make(atlas, "idle", true)
	(ui("_nodeSprite") as Control).add_child(_spineMonster)
	_spineMonster.position = _nodeSpriteCenter()
	var adjust = _config.get("adjustSpine")
	if adjust:
		if adjust.get("position"):
			_spineMonster.position = Vector2(adjust.position.x, (ui("_nodeSprite") as Control).size.y - adjust.position.y)
		if adjust.get("scale"):
			_spineMonster.scale = Vector2(adjust.scale.x, adjust.scale.y)
		if adjust.get("rotation"):
			_spineMonster.rotation_degrees = adjust.rotation


func _addAura() -> void:
	(ui("_nodeAura") as Control).visible = false


func getPlayLayer(): return _playLayer


func setPos(pos: Vector2) -> void:
	if _cpos == pos:
		return
	setPosition(pos)
	_updateDebugCircles()


func getScreenRotation() -> float:
	return (ui("_root") as Control).rotation_degrees


func getCurrentOrbitIndex() -> int: return _currentOrbitIndex
func setID(id: int) -> void: _id = id
func getID() -> int: return _id


func isBoss() -> bool:
	return false


## endless_boss.MonsterConfig
func setServerMonsterConfig(monsterConfig) -> void:
	setServerConfig(monsterConfig, _buffData)
	_updateBossHP()
	_currentOrbitIndex = 0
	_followingOrbitIndex = _currentOrbitIndex + 1
	_followingOrbitTime = 0


## ms
func getFollowingOrbitTime() -> float:
	return _followingOrbitTime


## path: logic orbit points; appearSec: seconds
func setPath(path, appearSec: float) -> void:
	if path == null:
		push_warning("[EndlessBossMonster] <setPath> path is null")
		return
	listPoints = []
	for p in path:
		listPoints.append(_transformPoint(p))
	appearTime = appearSec * 1000
	if _followingOrbitIndex >= listPoints.size():
		_followingOrbitIndex = 0
	resetCurrentPosition()


func getTimePerOrbitPoint() -> float:
	if _isMovingToPath:
		return _timePerOrbitMoveToPath
	return 1.0 / (EndlessBossConfig.EBOrbit.DEFAULT_FPS * _speed) if _speed != 0 else INF


func getCurrentOrbitPosition():
	return listPoints[_currentOrbitIndex] if _currentOrbitIndex >= 0 and _currentOrbitIndex < listPoints.size() else null


func getFollowingOrbitPosition():
	return listPoints[_followingOrbitIndex] if _followingOrbitIndex >= 0 and _followingOrbitIndex < listPoints.size() else null


func resetCurrentPosition() -> void:
	var pointIndex := _currentOrbitIndex
	if pointIndex >= 0 and pointIndex < listPoints.size() - 1:
		var curPoint: Vector2 = listPoints[pointIndex]
		var nextPoint: Vector2 = listPoints[pointIndex + 1]
		setPos(curPoint)
		_updateRotation(curPoint, nextPoint)
		updateAfterMoving()
	else:
		_setPositionAfterDone()


func setDropOrbs(dropOrbs: Array) -> void: _dropOrbs = dropOrbs
func setDropOrbsFullHp(dropOrbs: Array) -> void: _dropOrbsFullHp = dropOrbs
func setFragments(fragments: int) -> void: _fragments = fragments
func getFragments() -> int: return _fragments


func updateClock(dt: float) -> void:
	if _isMovingDone:
		_setPositionAfterDone()
		return
	updateFollowingOrbit(dt)
	if _canStillMove():
		recheckOrbitIndex(dt)
		updatePositionAndRotation(dt)
		drawMovingPath(dt)
	else:
		_isMovingDone = true
		_setPositionAfterDone()


func recheckOrbitIndex(_dt: float) -> void:
	if _currentOrbitIndex >= listPoints.size():
		_currentOrbitIndex -= listPoints.size()
	if _followingOrbitIndex >= listPoints.size():
		_followingOrbitIndex -= listPoints.size()


func updatePositionAndRotation(_dt: float) -> void:
	var timePerPoint := getTimePerOrbitPoint()
	var currentPosition = getCurrentOrbitPosition()
	var followingPosition = getFollowingOrbitPosition()
	if currentPosition == null or followingPosition == null:
		return
	var lerpT := _followingOrbitTime / timePerPoint if timePerPoint > 0 and is_finite(timePerPoint) else 0.0
	var progressPosition: Vector2 = (currentPosition as Vector2).lerp(followingPosition, lerpT)
	if currentPosition != progressPosition:
		setPos(progressPosition)
		_updateRotation(currentPosition, progressPosition)


func updateFollowingOrbit(dt: float) -> void:
	var timePerPoint := getTimePerOrbitPoint()
	if timePerPoint <= 0 or not is_finite(timePerPoint):
		return
	_followingOrbitTime += dt
	while _followingOrbitTime >= timePerPoint:
		_currentOrbitIndex = _followingOrbitIndex
		_followingOrbitIndex += 1
		_followingOrbitTime -= timePerPoint
		_isMovingToPath = false


## (debug path off)
func drawMovingPath(_dt: float) -> void:
	pass


func _canStillMove() -> bool:
	return _currentOrbitIndex < listPoints.size() - 1 and getFollowingOrbitPosition() != null


func _updateRotation(curPoint: Vector2, nextPoint: Vector2) -> void:
	(ui("_root") as Control).rotation_degrees = EndlessBossUtils.getRotationFromTo(curPoint, nextPoint)


func updateAfterMoving() -> void:
	pass


func _transformPoint(logicPos) -> Vector2:
	return EndlessBossUtils.getScreenPos(logicPos)


func _setPositionAfterDone() -> void:
	setPos(Vector2(-2000, -2000))


func isMovingDone() -> bool:
	return _isMovingDone


func beHit(damage: float, isCritical: bool) -> void:
	_hp = maxf(0, _hp - damage)
	if isBoss():
		_updateBossHP()
		if isCritical:
			_animCriticalHit()
	else:
		_showShadowRed()
	_showTxtDamage(damage, isCritical)


func _updateBossHP() -> void:
	if isBoss():
		_playLayer.updateBossHP(_hp, _maxHP)


## ActionUtils.createHorizontalShake(1, 0.1, 0.1, 0, 10) + red
func _animCriticalHit() -> void:
	var node: Control = ui("_nodeSprite")
	var x := node.position.x
	var t := node.create_tween()
	t.tween_property(node, "position:x", x + 10, 0.05)
	t.tween_property(node, "position:x", x - 10, 0.1)
	t.tween_property(node, "position:x", x, 0.05)
	_showShadowRed()


## ActionUtils.beHitAction: red then back in 0.3 s
func _showShadowRed() -> void:
	var node: Control = ui("_nodeSprite")
	_resetColor()
	if _hitTween:
		_hitTween.kill()
	_hitTween = node.create_tween()
	_hitTween.tween_property(node, "modulate", Color(1, 0.3, 0.3), 0.1)
	_hitTween.tween_property(node, "modulate", Color.WHITE, 0.2)


func _resetColor() -> void:
	(ui("_nodeSprite") as Control).modulate = Color.WHITE


func isDead() -> bool:
	return _hp <= 0


func beCaught() -> void:
	_removeDebugCircles()
	_runCaughtAction()


## shrink to 0.1 and fade in 0.5 s, then gone
func _runCaughtAction() -> void:
	var root: Control = ui("_root")
	var t := root.create_tween().set_parallel(true)
	t.tween_property(root, "scale", Vector2.ONE * 0.1, 0.5)
	t.tween_property(root, "modulate:a", 0.0, 0.5)
	t.chain().tween_callback(root.queue_free)


func getNumBullets() -> int:
	return 1


func _getFirePoints() -> Array:
	return _config.get("firePoints", [[{x = 0, y = 0}]])


## the player stays under the boss
func isLimitTopOffset() -> bool:
	return bool(_config.get("isLimitTopOffset", false))


func getConfig(): return _config


## endless_boss.CurrentMonsterInfo (continue game)
func updateCurrentMonsterInfo(monsterInfo) -> void:
	if monsterInfo == null:
		return
	_currentOrbitIndex = int(monsterInfo.get("positionIdx", 0))
	_followingOrbitIndex = _currentOrbitIndex + 1
	_followingOrbitTime = float(monsterInfo.get("positionDTime", 0)) * 0.001
	recheckOrbitIndex(0)
	updatePositionAndRotation(0)
	drawMovingPath(0)
	updateAfterMoving()
	_hp = float(monsterInfo.get("hp", 0))
	_updateBossHP()
	setLastFire(float(monsterInfo.get("lastFireTimestamp", 0)))


func getDropOrbs(isFullHp: bool = true) -> Array:
	return _dropOrbsFullHp if isFullHp else _dropOrbs


func setSpeed(speed: float) -> void:
	_speed = speed


## the skill helpers asked on any monster (EndlessBossBoss overrides)
func findNewFollowingOrbitIndex() -> void:
	pass


func getHitPosition():
	return null
