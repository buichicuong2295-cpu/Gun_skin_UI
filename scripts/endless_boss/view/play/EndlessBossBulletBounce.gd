## EndlessBossBulletBounce — ported from EndlessBossBulletBounce in src/game/endless-boss/view/play/EndlessBossBullet.js
## The boss 3 claw: goes through the player, turns back at a wall toward the player up to maxBounce times (each
## segment hurts the player once), then leaves the screen.
class_name EndlessBossBulletBounce
extends EndlessBossBulletSpine

var _maxBounce := 0
var _bounceCount := 0
var _hasHitThisSegment := false
var _onBounceCallback: Callable = Callable()


func resetForPool() -> void:
	super()
	_maxBounce = 0
	_bounceCount = 0
	_hasHitThisSegment = false
	_onBounceCallback = Callable()


func setMaxBounce(value: int) -> void: _maxBounce = value
func getMaxBounce() -> int: return _maxBounce
func getBounceCount() -> int: return _bounceCount
func setBounceCount(value: int) -> void: _bounceCount = value
func setOnBounceCallback(callback: Callable) -> void: _onBounceCallback = callback


func getProtobufExtra():
	return {bulletBounce = {bounceCount = _bounceCount}}


func setConfig(config) -> void:
	var c = config.get("bounce") if config else null
	if not c:
		return
	setSpeed(float(c.get("speed", 0)))
	setBodyId(int(c.get("bodyID", 0)))
	setMaxBounce(int(c.get("maxBounce", 0)))


func setConfigByType(config, _type_: int) -> void:
	setConfig(config)


## the base rotation convention (90 - deg) for the proto, so getDirectionByRotation restores it
func getScreenRotation() -> float:
	return 90 - rad_to_deg(atan2(_direction.y, _direction.x))


func restoreFromProtobuf(bulletGroupInfo) -> void:
	var extra = bulletGroupInfo.get("bulletBounce")
	if extra:
		_bounceCount = int(extra.get("bounceCount", 0))


func _getRotationByDirection() -> float:
	return 270 - rad_to_deg(atan2(_direction.y, _direction.x))


func setDirection(v: Vector2) -> void:
	_direction = v.normalized() if v.length() > 0 else Vector2.ZERO
	setRotation(_getRotationByDirection())


func updatePosition(dt: float) -> void:
	super(dt)
	_checkWallBounce()


func _checkWallBounce() -> void:
	if _bounceCount >= _maxBounce:
		return
	var win := EndlessBossUtils.visibleSize()
	var pos: Vector2 = getPosition()
	var bounced := false
	if pos.x <= 0:
		pos.x = 0
		bounced = true
	elif pos.x >= win.x:
		pos.x = win.x
		bounced = true
	if pos.y <= 0:
		pos.y = 0
		bounced = true
	elif pos.y >= win.y:
		pos.y = win.y
		bounced = true
	if bounced:
		_bounceCount += 1
		_hasHitThisSegment = false
		setPosition(pos)
		# back toward the player (no reflection)
		var player = EndlessBossManager.getInstance().getPlayLayer().getPlayer()
		if player:
			setDirection(player.getPosition() - pos)
		else:
			setRotation(_getRotationByDirection())
		if _onBounceCallback.is_valid():
			_onBounceCallback.call(self)


func canBeHitByPlayer() -> bool:
	return not _hasHitThisSegment


func markHitPlayer() -> void:
	_hasHitThisSegment = true


## inside until the last bounce, then the real check
func isInsideScreen() -> bool:
	if _bounceCount < _maxBounce:
		return true
	return super()


func onHitPlayer() -> void:
	pass


func hit() -> void:
	pass


func _runAnimation(animation: String) -> void:
	_spine.runAnimation(animation, true)
