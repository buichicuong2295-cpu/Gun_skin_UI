## EndlessBossSkill01 — ported from EndlessBossSkill01 in src/game/endless-boss/view/play/EndlessBossSkill.js
class_name EndlessBossSkill01
extends EndlessBossSkillBehavior

var _startPosition = null
var _targetPosition = null
var _playerIsHit := false

func _init() -> void:
	super()
	setSkillID(ProtoEnum.endless_boss.SkillType.Skill01)

func getStartPosition(): return _startPosition
func getTargetPosition(): return _targetPosition

## stop, wind up, look at the player
func onSkillCastStart() -> void:
	_targetActor.setSpeed(0)
	_startPosition = _targetActor.getPosition()
	_targetPosition = getPlayer().getPosition()
	_targetActor.onSkillCastStart(_skillID)
	_playSound(_skillConfig, "cast")

## the dash: orbit speed so the target is reached in distance / dashSpeed
func onSkillCastDone() -> void:
	_targetPosition = getPlayer().getPosition()
	var distance: float = (_targetActor.getPosition() as Vector2).distance_to(_targetPosition)
	var timeToTarget: float = distance / float(_skillConfig.detail.dashSpeed)
	_targetActor.setSpeed(1 / (timeToTarget * EndlessBossConfig.EBOrbit.DEFAULT_FPS))
	_targetActor.onSkillCastDone(_skillID)
	activeClock.duration = timeToTarget * 1000
	activeClock.start(getCurTimestamp())

func getDistanceToTargetPosition() -> float:
	return (_targetActor.getPosition() as Vector2).distance_to(_targetPosition)

func onSkillActiveStart() -> void:
	if activeClock.elapsedTime == 0:
		getPlayLayer().pushAction(getActionDetailSkillMonsterActiveStart())
	_targetActor.onSkillActiveStart(_skillID)
	_playSound(_skillConfig, "dash")

func onSkillActiveDone() -> void:
	_targetActor.setSpeed(0)
	_targetActor.onSkillActiveDone(_skillID)
	backswingClock.duration = float(_skillConfig.detail.spinTime)
	backswingClock.start(getCurTimestamp())

func canHitPlayer() -> bool:
	return backswingClock.isRunning

func isHitPlayer() -> bool:
	if not canHitPlayer():
		return false
	var hitPosition = _targetActor.getHitPosition()
	if hitPosition == null or _playerIsHit:
		return false
	if _checkHitPlayer():
		_playerIsHit = true
		return true
	return false

func _checkHitPlayer() -> bool:
	var targetPos = _targetActor.getHitPosition()
	if targetPos == null:
		return false
	return getPlayer().isInCollisionWithPosAndRadius(targetPos, float(_skillConfig.detail.spinRadius))

func onSkillHitPlayer() -> void:
	var hitPosition = _targetActor.getHitPosition()
	if hitPosition == null:
		return
	var playLayer = getPlayLayer()
	playLayer._checkPushActionMonsterMove(_targetActor)
	playLayer._checkPushActionPlayerMove()
	var isCritical: bool = getPlayLayer().pollCriticalHit(_targetActor.getType(), 0)
	var damage: float = _targetActor.getDamage(isCritical, float(_skillConfig.detail.spinAttackBonus))
	getPlayer().beHitBySkill(damage, isCritical)
	playLayer.pushAction(getActionDetailSkillMonsterHitPlayer(isCritical, hitPosition))
	_spawnNet(getPlayer().getPosition())

func onSkillBackswingStart() -> void:
	super()
	_playSound(_skillConfig, "spin")

func onSkillBackswingDone() -> void:
	_targetActor.setSpeed(1)
	_targetActor.findNewFollowingOrbitIndex()
	_targetActor.onSkillBackswingDone(_skillID)
	_playerIsHit = false
	if _isPendingStop:
		_isPendingStop = false
		return
	cooldownClock.start(getCurTimestamp())

func onSkillCooldownStart() -> void:
	if cooldownClock.elapsedTime == 0:
		getPlayLayer().pushAction(getActionDetailSkillMonsterCooldownStart())
	_targetActor.onSkillCooldownStart(_skillID)

func onSkillCooldownDone() -> void:
	_targetActor.onSkillCooldownDone(_skillID)
	castClock.start(getCurTimestamp())
