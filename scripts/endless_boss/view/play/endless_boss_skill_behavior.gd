## EndlessBossSkillBehavior — ported from src/game/endless-boss/view/play/EndlessBossSkill.js (SkillClock is
## EndlessBossSkillClock) A skill cycle on 4 clocks: cooldown -> cast -> active -> backswing -> cooldown, each clock ticking
## in play ms; resume from the server's next skill timestamp; phase stop / pending stop; the skill actions.
class_name EndlessBossSkillBehavior
extends RefCounted

const LOGTAG := "[EndlessBossSkillBehavior]"


var _skillID := 0
var _skillConfig = null
var castClock := EndlessBossSkillClock.new()
var activeClock := EndlessBossSkillClock.new()
var backswingClock := EndlessBossSkillClock.new()
var cooldownClock := EndlessBossSkillClock.new()
var _isPendingStop := false
var _targetActor = null


func _init() -> void:
	castClock.onStartCallback = func(): onSkillCastStart()
	castClock.onFinishCallback = func(): onSkillCastDone()
	activeClock.onStartCallback = func(): onSkillActiveStart()
	activeClock.onFinishCallback = func(): onSkillActiveDone()
	backswingClock.onStartCallback = func(): onSkillBackswingStart()
	backswingClock.onFinishCallback = func(): onSkillBackswingDone()
	cooldownClock.onStartCallback = func(): onSkillCooldownStart()
	cooldownClock.onFinishCallback = func(): onSkillCooldownDone()


func getTargetActor(): return _targetActor


func setSkillID(skillID: int) -> void:
	_skillID = skillID
	_skillConfig = EndlessBossConfig.EBSkill.getConfig(skillID)
	if _skillConfig == null:
		push_warning(LOGTAG + " <setSkillID> skill config not found %d" % skillID)
		return
	castClock.duration = float(_skillConfig.castTime)
	activeClock.duration = float(_skillConfig.activeTime)
	backswingClock.duration = float(_skillConfig.backswingTime)
	cooldownClock.duration = float(_skillConfig.cooldownTime)


func getSkillID() -> int: return _skillID
func getSkillConfig(): return _skillConfig


func start(startTimestamp: float = 0, elapsedTime: float = 0) -> void:
	if not startTimestamp:
		startTimestamp = getCurTimestamp()
	cooldownClock.start(startTimestamp, elapsedTime)


## the clocks after the cooldown, in order
func _getPhasesAfterCooldown() -> Array:
	return [castClock, activeClock, backswingClock]


## the phase at the current time from the server's end of cooldown
func resume(nextSkillTimestamp: float) -> void:
	var curTimestamp := getCurTimestamp()
	var cooldownDuration := cooldownClock.duration
	var cooldownStartTimestamp := nextSkillTimestamp - cooldownDuration
	var phases := _getPhasesAfterCooldown()
	# 1: in the cooldown
	if curTimestamp >= cooldownStartTimestamp and curTimestamp < nextSkillTimestamp:
		cooldownClock.start(cooldownStartTimestamp, curTimestamp - cooldownStartTimestamp)
		return
	# 2: past the cooldown: the phase in the current cycle
	if curTimestamp >= nextSkillTimestamp:
		var remaining := curTimestamp - nextSkillTimestamp
		var phasesDuration := 0.0
		for p in phases:
			phasesDuration += p.duration
		var fullCycle := phasesDuration + cooldownDuration
		if fullCycle > 0:
			remaining = fmod(remaining, fullCycle)
		var phaseStart := curTimestamp - remaining
		for p in phases:
			if remaining < p.duration:
				p.start(phaseStart, remaining)
				return
			remaining -= p.duration
			phaseStart += p.duration
		cooldownClock.start(phaseStart, remaining)
		return
	# 3: before the cooldown: a later phase of the previous cycle
	var boundary := cooldownStartTimestamp
	for i in range(phases.size() - 1, -1, -1):
		var phaseStart: float = boundary - phases[i].duration
		if curTimestamp >= phaseStart:
			phases[i].start(phaseStart, curTimestamp - phaseStart)
			return
		boundary = phaseStart
	var prevCooldownStart := boundary - cooldownDuration
	cooldownClock.start(prevCooldownStart, maxf(0, curTimestamp - prevCooldownStart))


func onSkillCastStart() -> void:
	if _targetActor:
		_targetActor.onSkillCastStart(_skillID)


func onSkillCastDone() -> void:
	if _targetActor:
		_targetActor.onSkillCastDone(_skillID)
	activeClock.start(getCurTimestamp())


func onSkillActiveStart() -> void:
	if _targetActor:
		_targetActor.onSkillActiveStart(_skillID)


func onSkillActiveDone() -> void:
	if _targetActor:
		_targetActor.onSkillActiveDone(_skillID)
	backswingClock.start(getCurTimestamp())


func onSkillBackswingStart() -> void:
	if _targetActor:
		_targetActor.onSkillBackswingStart(_skillID)


func onSkillBackswingDone() -> void:
	if _targetActor:
		_targetActor.onSkillBackswingDone(_skillID)
	if _isPendingStop:
		_isPendingStop = false
		return
	cooldownClock.start(getCurTimestamp())


func onSkillCooldownStart() -> void:
	if _targetActor:
		_targetActor.onSkillCooldownStart(_skillID)


func onSkillCooldownDone() -> void:
	if _targetActor:
		_targetActor.onSkillCooldownDone(_skillID)
	castClock.start(getCurTimestamp())


func updateClock(dt: float) -> void:
	castClock.tick(dt)
	activeClock.tick(dt)
	backswingClock.tick(dt)
	cooldownClock.tick(dt)


func setTargetActor(targetActor) -> void: _targetActor = targetActor
func pendingStop() -> void: _isPendingStop = true
func resetPendingStop() -> void: _isPendingStop = false


func isIdle() -> bool:
	return not castClock.isRunning and not activeClock.isRunning and not backswingClock.isRunning and not cooldownClock.isRunning


func isInCycle() -> bool:
	return castClock.isRunning or activeClock.isRunning or backswingClock.isRunning


## a skill bullet group hit the player: true = out of the skill groups
func onBulletGroupHitPlayer(_bulletGroup) -> bool:
	return false


func stop() -> void:
	castClock.isRunning = false
	activeClock.isRunning = false
	backswingClock.isRunning = false
	cooldownClock.isRunning = false
	_isPendingStop = false
	if _targetActor:
		_targetActor.setSpeed(1)


func getPlayLayer():
	return _targetActor.getPlayLayer()


func getCurTimestamp() -> float:
	return getPlayLayer().getCurTimestamp()


func getPlayer():
	return getPlayLayer().getPlayer()


func _isMonsterTarget() -> bool:
	return _targetActor != null and _targetActor.has_method("isBoss")


## hitPosition: Cocos or an endless_boss.Position dictionary
func getActionDetailSkillMonsterHitPlayer(isCritical: bool = false, hitPosition = null, bulletGroupID: int = 0):
	if not _isMonsterTarget() or hitPosition == null:
		return null
	var hitPoint = hitPosition if hitPosition is Dictionary else EndlessBossUtils.getProtoPositionFromScreenPos(hitPosition)
	return {skillMonsterHitPlayer = {type = _skillID, monsterID = _targetActor.getID(), isCritical = isCritical,
		hitPoint = hitPoint, bulletGroupID = bulletGroupID}}


func getActionDetailSkillMonsterCooldownStart():
	if not _isMonsterTarget():
		return null
	return {skillMonsterCooldownStart = {type = _skillID, monsterID = _targetActor.getID()}}


func getActionDetailSkillMonsterActiveStart():
	if not _isMonsterTarget():
		return null
	return {skillMonsterActiveStart = {type = _skillID, monsterID = _targetActor.getID()}}


func canHitPlayer() -> bool:
	return false


func isHitPlayer() -> bool:
	return false


func onSkillHitPlayer() -> void:
	pass


func _spawnNet(pos: Vector2, s: float = 0.5) -> void:
	var net := EndlessBossNet.create()
	getPlayLayer().addChildNet(net)
	net.setPosition(pos)
	net.setImgNetScale(s)
	net.show_net(func(): EndlessBossNet.poolPut(net))


func syncBuff() -> void:
	pass


static func _playSound(config, key: String) -> void:
	if config and config.get("sound") and config.sound.get(key):
		Sound.playSoundEffect(config.sound[key])
