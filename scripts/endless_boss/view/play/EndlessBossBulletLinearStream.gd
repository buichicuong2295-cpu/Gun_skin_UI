## EndlessBossBulletLinearStream — ported from EndlessBossBulletLinearStream in src/game/endless-boss/view/play/EndlessBossBullet.js
## A water column (boss 3): stays where it falls, hurts the player only during its lifetime, shown until its
## animation ends (the animation is scaled to the lifetime: REFERENCE_LIFETIME_MS / lifetime).
class_name EndlessBossBulletLinearStream
extends EndlessBossBulletSpine

const REFERENCE_LIFETIME_MS := 400.0

## ms: the damage window
var _lifeTime := 0.0
## ms: the animation length at its time scale (usually longer than the lifetime)
var _animDuration := 0.0
var _delayBetween := 0.0
var _elapsedTime := 0.0
var _isExpired := false


func resetForPool() -> void:
	super()
	_lifeTime = 0
	_animDuration = 0
	_delayBetween = 0
	_elapsedTime = 0
	_isExpired = false


## fixed: no direction
func setDirection(_v: Vector2) -> void:
	pass


func getScreenRotation() -> float:
	return 0


func _getTotalDuration() -> float:
	return maxf(_lifeTime, _animDuration)


func getLifeTime() -> float: return _lifeTime


func setLifeTime(value: float) -> void:
	_lifeTime = value
	if not _spine:
		return
	var timeScale := REFERENCE_LIFETIME_MS / value if value > 0 else 1.0
	_spine.setTimeScale(timeScale)
	var naturalDuration := _spine.getCurrentAnimationDuration()
	_animDuration = (naturalDuration / timeScale) * 1000 if timeScale > 0 else naturalDuration * 1000


func getDelayBetween() -> float: return _delayBetween
func setDelayBetween(value: float) -> void: _delayBetween = value


## no move: counts its time
func updatePosition(dt: float) -> void:
	if _isExpired:
		return
	_elapsedTime += dt * 1000
	if _elapsedTime >= _getTotalDuration():
		_isExpired = true
	_updateDebugCircles()


func canDamagePlayer() -> bool:
	return _elapsedTime < _lifeTime


func isExpired() -> bool:
	return _isExpired


## expired = out of the screen (the group removes it)
func isInsideScreen() -> bool:
	return not _isExpired


func onHitPlayer() -> void:
	pass


func hit() -> void:
	pass


## continue game: the animation jumps forward and stays paused
func setElapsedTime(elapsedTime: float) -> void:
	_elapsedTime = elapsedTime
	if _elapsedTime >= _getTotalDuration():
		_isExpired = true
		return
	if _spine and _animDuration > 0:
		_spine.jumpToAnimationPercent(_elapsedTime / _animDuration * 100)
		_spine.pauseAnimation()


func pauseAnim() -> void:
	if _spine:
		_spine.pauseAnimation()


func resumeAnim() -> void:
	if _spine:
		_spine.resumeAnimation()


func setConfig(config) -> void:
	var c = config.get("linearStream") if config else null
	if not c:
		return
	setSpeed(float(c.get("speed", 0)))
	setBodyId(int(c.get("bodyID", 0)))
	setLifeTime(float(c.get("lifetime", 0)))
	setDelayBetween(float(c.get("delayBetween", 0)))


func setConfigByType(bulletConfig, _type_: int) -> void:
	setConfig(bulletConfig)


func shouldRemoveOnHitPlayer() -> bool:
	return false
