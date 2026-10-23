## EndlessBossBoss03 — ported from EndlessBossBoss03 in src/game/endless-boss/view/play/EndlessBossMonster.js
## The crab: phase skins (transition animation, skin swap after a delay), Skill03 (road to the wall, claw throw),
## fires water columns from the boss to the wall, one snapped under the player (its warning pulses), each
## announced LINEAR_STREAM_WARNING_LEAD_MS before it falls.
class_name EndlessBossBoss03
extends EndlessBossBoss

const LINEAR_STREAM_SNAP_TO_PLAYER := true
const LINEAR_STREAM_WARNING_LEAD_MS := 1000

var _ownSkillType: int = ProtoEnum.endless_boss.SkillType.Skill03
var _spineSkill03Road: EndlessBossSpine = null
var _pendingSkinName = null
var _phaseTween: Tween = null
var _bodyTween: Tween = null


func getScreenRotation() -> float:
	return EndlessBossUtils.getRotationFromTo(getPosition(), _playLayer.getPlayer().getPosition())


func addSkill(skillID: int) -> void:
	super(skillID)
	if skillID != _ownSkillType:
		return
	var c = EndlessBossConfig.EBSkill.getConfig(skillID)
	if c == null or not c.get("spine"):
		return
	var anims := [_getSpineAnimIdleName(), _getSpineAnimAtkName(), _getSpineAnimHitName()]
	for k in ["step1", "step1_idle", "step2"]:
		if c.spine.get(k):
			_spineBoss.setAnimationsMix(anims, c.spine[k], 0.05)
	if c.spine.get("road_atlas") and not _spineSkill03Road:
		var nodeSprite: Control = ui("_nodeSprite")
		_spineSkill03Road = EndlessBossSpine.make(c.spine.road_atlas)
		nodeSprite.add_child(_spineSkill03Road)
		nodeSprite.move_child(_spineSkill03Road, 0)
		_spineSkill03Road.position = _nodeSpriteCenter()
		_spineSkill03Road.rotation_degrees = 180
		_spineSkill03Road.visible = false
		_spineSkill03Road.scale.x = _spineBoss.scale.x
		_spineSkill03Road.setAnimation(0, c.spine.road, true)


func getOwnSkill():
	return getSkill(_ownSkillType)


## the transition animation of the old skin, the new skin after phaseSkinDelay, idle after phaseTransitionTime
func _transitionToPhase(phase: int) -> void:
	var prevPhase := _currentPhase
	super(phase)
	if phase >= _phaseSkins.size():
		return
	_isTransitioningPhase = true
	_pendingSkinName = _phaseSkins[phase]
	var anims = _config.get("phaseTransitionAnims")
	var animName: String = anims[prevPhase] if anims and prevPhase < anims.size() and anims[prevPhase] else _getSpineAnimIdleName()
	_spineBoss.setTimeScale(1)
	_spineBoss.setAnimation(0, animName, false)
	var skinDelay: float = float(_config.get("phaseSkinDelay", 0.2))
	var transitionTime: float = float(_config.get("phaseTransitionTime", 0.5))
	if _phaseTween:
		_phaseTween.kill()
	_phaseTween = create_tween()
	_phaseTween.tween_interval(skinDelay)
	_phaseTween.tween_callback(_applyPendingSkin)
	_phaseTween.tween_interval(maxf(0, transitionTime - skinDelay))
	_phaseTween.tween_callback(_finishPhaseTransition)


func _applyPendingSkin() -> void:
	if _pendingSkinName:
		_spineBoss.changeSkin(_pendingSkinName)
		_pendingSkinName = null


func _finishPhaseTransition() -> void:
	if not _isTransitioningPhase:
		return
	_applyPendingSkin()
	_isTransitioningPhase = false
	if _phaseTween:
		_phaseTween.kill()
		_phaseTween = null
	findNewFollowingOrbitIndex()
	_animIdle()


## dying during a phase transition: the transition tween would call _finishPhaseTransition -> idle over the defeat
func _runCaughtAction() -> void:
	if _phaseTween:
		_phaseTween.kill()
		_phaseTween = null
	_isTransitioningPhase = false
	_applyPendingSkin()
	if _spineSkill03Road:
		_spineSkill03Road.visible = false
	super()


func canFire(curTimestamp: float) -> bool:
	if _isTransitioningPhase or _isSkillActive():
		return false
	return super(curTimestamp)


func _canPlayAnimFire() -> bool:
	return not _isTransitioningPhase and not _isSkillActive()


func _canPlayAnimIdle() -> bool: return not _isSkillActive()
func _canPlayAnimCriticalHit() -> bool: return not _isSkillActive()


func onSkillCastStart(skillID: int) -> void:
	if _isTransitioningPhase:
		_finishPhaseTransition()
	super(skillID)
	playAnimCast()


func onSkillActiveStart(skillID: int) -> void:
	if _isTransitioningPhase:
		_finishPhaseTransition()
	super(skillID)
	playAnimThrowClaw()
	if _spineSkill03Road:
		_spineSkill03Road.visible = false


func onSkillBackswingStart(skillID: int) -> void:
	super(skillID)
	_animIdle()


func onSkillCooldownStart(skillID: int) -> void:
	super(skillID)
	findNewFollowingOrbitIndex()
	_isMovingToPath = false
	_animIdle()


func updateFollowingOrbit(dt: float) -> void:
	super(dt)
	if _isSkillActive() or _isTransitioningPhase:
		_currentOrbitIndex = -1


func getCurrentOrbitPosition():
	if _currentOrbitIndex < 0:
		return getPosition()
	return super()


func _thenAnim(delay: float, cb: Callable) -> void:
	if _bodyTween:
		_bodyTween.kill()
	_bodyTween = _spineBoss.create_tween()
	_bodyTween.tween_interval(delay)
	_bodyTween.tween_callback(cb)


func playAnimCast() -> void:
	var skill = getOwnSkill()
	if not skill or not skill.getSkillConfig():
		return
	var c = skill.getSkillConfig()
	_spineBoss.setTimeScale(2)
	_spineBoss.runAnimation(c.spine.step1)
	_thenAnim(0.5, func(): _spineBoss.setAnimation(0, c.spine.step1_idle, true))
	# the road from the boss to the wall toward the player
	if _spineSkill03Road:
		var bossPos: Vector2 = getFirePositions()[0]
		var playerPos: Vector2 = _playLayer.getPlayer().getPosition()
		var direction := (playerPos - bossPos).normalized()
		_spineSkill03Road.visible = true
		_spineSkill03Road.scale.y = _getDistanceToWall(bossPos, direction) / (float(c.spine.default_road_range) * getScale())


func playAnimThrowClaw() -> void:
	var skill = getOwnSkill()
	if not skill or not skill.getSkillConfig():
		return
	var c = skill.getSkillConfig()
	_spineBoss.setTimeScale(3)
	_spineBoss.runAnimation(c.spine.step2)
	_thenAnim(2.0 / 9, func(): _animIdle())


func updateClock(dt: float) -> void:
	super(dt)
	var skill = getOwnSkill()
	if _spineSkill03Road and _spineSkill03Road.visible and skill and skill.getStartPosition() != null \
			and skill.getTargetPosition() != null:
		var d: float = (getPosition() as Vector2).distance_to(skill.getStartPosition())
		_spineSkill03Road.position.y = _nodeSpriteCenter().y + d / getScale()


## the water columns from the boss to the wall, spaced by speed x delay frames; one snapped under the player
func fire() -> void:
	var playLayer = _playLayer
	var bossPos: Vector2 = getFirePositions()[0]
	var playerPos: Vector2 = playLayer.getPlayer().getPosition()
	var direction := (playerPos - bossPos).normalized()
	var distance := _getDistanceToWall(bossPos, direction)
	var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(playLayer.getStageConfig().bulletConfigs, getType(), getBulletType())
	if not bulletConfig or not bulletConfig.get("linearStream"):
		return
	var speed: float = float(bulletConfig.linearStream.get("speed", 0))
	var delayBetween: float = float(bulletConfig.linearStream.get("delayBetween", 0)) / 1000
	var delayFrame := delayBetween / EndlessBossUtils.EXPECTED_DT
	var spacing := speed * delayFrame
	if spacing <= 0:
		return
	var bulletCount := maxi(1, floori(distance / spacing))
	var currentTimestamp: float = playLayer.getCurTimestamp()
	var delta := 0.0
	var snapIndex := -1
	if LINEAR_STREAM_SNAP_TO_PLAYER:
		var playerDist := (playerPos - bossPos).dot(direction)
		var k := maxi(1, ceili(playerDist / spacing))
		delta = playerDist - spacing * k
		bulletCount = floori((distance - delta) / spacing)
		snapIndex = k - 1
	var pending := []
	for i in bulletCount:
		pending.append({position = bossPos + direction * (spacing * (i + 1) + delta),
			spawnTime = currentTimestamp + LINEAR_STREAM_WARNING_LEAD_MS + delayBetween * i * 1000})
	var bulletGroups: Array = playLayer.reserveBulletGroups(self, pending)
	if snapIndex >= 0 and snapIndex < bulletGroups.size():
		bulletGroups[snapIndex].setPulseWarning(true)
	playLayer.spawnBossBulletsMulti(bulletGroups)
	playLayer.addPendingBulletGroups(bulletGroups)


func _getDistanceToWall(origin: Vector2, direction: Vector2) -> float:
	var win := EndlessBossUtils.visibleSize()
	var tMin := INF
	if direction.x > 0:
		tMin = minf(tMin, (win.x - origin.x) / direction.x)
	elif direction.x < 0:
		tMin = minf(tMin, -origin.x / direction.x)
	if direction.y > 0:
		tMin = minf(tMin, (win.y - origin.y) / direction.y)
	elif direction.y < 0:
		tMin = minf(tMin, -origin.y / direction.y)
	return 0.0 if tMin == INF else tMin
