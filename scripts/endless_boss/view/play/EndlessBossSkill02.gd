## EndlessBossSkill02 — ported from EndlessBossSkill02 in src/game/endless-boss/view/play/EndlessBossSkill.js
class_name EndlessBossSkill02
extends EndlessBossSkillBehavior

func _init() -> void:
	super()
	setSkillID(ProtoEnum.endless_boss.SkillType.Skill02)

## cooldown -> active (no cast, no backswing)
func _getPhasesAfterCooldown() -> Array:
	return [activeClock]

func onSkillActiveStart() -> void:
	if activeClock.elapsedTime == 0:
		getPlayLayer().pushAction(getActionDetailSkillMonsterActiveStart())
	activeClock.onTickCallback = onActiveTick
	_targetActor.onSkillActiveStart(_skillID)

func onActiveTick(dt: float) -> void:
	_updateFire(dt)

func _updateFire(_dt: float) -> void:
	if _targetActor.checkFire(getCurTimestamp()):
		_fireBullets()
		_playSound(_skillConfig, "shoot")

## cc.pRotateByAngle(dir, 0, +-30 deg): counter-clockwise in the y-up space
func _fireBullets() -> void:
	var mainDirection: Vector2 = _targetActor.getFireDirection()
	var directions := [mainDirection.rotated(deg_to_rad(30)), mainDirection, mainDirection.rotated(deg_to_rad(-30))]
	getPlayLayer().spawnSkillDirectionalBullets(_targetActor, self, directions, float(_skillConfig.detail.attackBonus))

func onBulletGroupHitPlayer(bulletGroup) -> bool:
	if not getPlayer().canBeHit():
		return false
	Sound.playSoundEffect(SoundEffects.hit)
	var isCritical: bool = getPlayLayer().pollCriticalHit(bulletGroup.getFrom(), 0)
	var damage: float = bulletGroup.getTotalDamage(isCritical)
	getPlayer().beHitBySkill(damage, isCritical)
	var bullet = bulletGroup.getBullets()[0]
	var hitPosition := EndlessBossUtils.getProtoPositionFromScreenPos(bullet.getPosition(), bullet.getScreenRotation())
	getPlayLayer().pushAction(getActionDetailSkillMonsterHitPlayer(isCritical, hitPosition, bulletGroup.getID()))
	for b in bulletGroup.getBullets():
		_spawnNet(b.getPosition())
	bulletGroup.hit()
	bulletGroup.remove()
	return true

func onSkillActiveDone() -> void:
	if _targetActor:
		_targetActor.onSkillActiveDone(_skillID)
	if _isPendingStop:
		_isPendingStop = false
		return
	cooldownClock.start(getCurTimestamp())

func onSkillCooldownStart() -> void:
	if cooldownClock.elapsedTime == 0:
		getPlayLayer().pushAction(getActionDetailSkillMonsterCooldownStart())
	_targetActor.onSkillCooldownStart(_skillID)

func onSkillCooldownDone() -> void:
	if _targetActor:
		_targetActor.onSkillCooldownDone(_skillID)
	activeClock.start(getCurTimestamp())
