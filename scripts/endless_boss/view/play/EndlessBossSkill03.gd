## EndlessBossSkill03 — ported from EndlessBossSkill03 in src/game/endless-boss/view/play/EndlessBossSkill.js
class_name EndlessBossSkill03
extends EndlessBossSkillBehavior

var _startPosition = null
var _targetPosition = null

func _init() -> void:
	super()
	setSkillID(ProtoEnum.endless_boss.SkillType.Skill03)

func getStartPosition(): return _startPosition
func getTargetPosition(): return _targetPosition

func getDistanceToTargetPosition() -> float:
	return (_targetActor.getPosition() as Vector2).distance_to(_targetPosition)

func onSkillCastStart() -> void:
	_targetActor.setSpeed(0)
	_startPosition = _targetActor.getPosition()
	_targetPosition = getPlayer().getPosition()
	_targetActor.onSkillCastStart(_skillID)
	_playSound(_skillConfig, "cast")

func onSkillCastDone() -> void:
	_targetPosition = getPlayer().getPosition()
	_targetActor.onSkillCastDone(_skillID)
	activeClock.start(getCurTimestamp())

func onSkillActiveStart() -> void:
	if activeClock.elapsedTime == 0:
		getPlayLayer().pushAction(getActionDetailSkillMonsterActiveStart())
	_spawnBounceBullet()
	_targetActor.onSkillActiveStart(_skillID)
	_playSound(_skillConfig, "active")

func _spawnBounceBullet() -> void:
	var bossPos: Vector2 = _targetActor.getFirePositions()[0]
	var playerPos: Vector2 = getPlayer().getPosition()
	var direction := (playerPos - bossPos).normalized()
	var attackBonus = _skillConfig.detail.get("attackBonus", 0)
	getPlayLayer().spawnSkillBounceBulletGroup(_targetActor, self, bossPos, direction,
		float(attackBonus) if attackBonus else 1.0)

func _checkBulletGroupHitPlayer(bulletGroup) -> void:
	var player = getPlayer()
	if not player.canBeHit():
		return
	for bullet in bulletGroup.getBullets():
		if not bullet.canBeHitByPlayer():
			continue
		if player.isInCollisionWith(bullet):
			_onBulletHitPlayer(bulletGroup, bullet)

func _onBulletHitPlayer(bulletGroup, bullet) -> void:
	Sound.playSoundEffect(SoundEffects.hit)
	var isCritical: bool = getPlayLayer().pollCriticalHit(bulletGroup.getFrom(), 0)
	var damage: float = bulletGroup.getTotalDamage(isCritical)
	getPlayer().beHitBySkill(damage, isCritical)
	var hitPosition := EndlessBossUtils.getProtoPositionFromScreenPos(bullet.getPosition(), bullet.getScreenRotation())
	getPlayLayer().pushAction(getActionDetailSkillMonsterHitPlayer(isCritical, hitPosition, bulletGroup.getID()))
	_spawnNet(bullet.getPosition())
	bullet.markHitPlayer()

## the bounce bullet stays (no remove on hit)
func onBulletGroupHitPlayer(bulletGroup) -> bool:
	_checkBulletGroupHitPlayer(bulletGroup)
	return false

func onSkillActiveDone() -> void:
	_targetActor.onSkillActiveDone(_skillID)
	backswingClock.start(getCurTimestamp())

func onSkillBackswingStart() -> void:
	_targetActor.onSkillBackswingStart(_skillID)

func onSkillBackswingDone() -> void:
	_targetActor.setSpeed(1)
	_targetActor.onSkillBackswingDone(_skillID)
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
