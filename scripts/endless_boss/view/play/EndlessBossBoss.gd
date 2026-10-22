## EndlessBossBoss — ported from EndlessBossBoss in src/game/endless-boss/view/play/EndlessBossMonster.js
## A boss: always moving on its orbit, faces the player, spine (idle / atk / hit / defeat with mixes) + aura,
## the attack animation starts before the bullet leaves, skills (resumed from the server), phases by HP (skills
## orchestrated, phase buffs, fragment rewards through the play layer).
class_name EndlessBossBoss
extends EndlessBossMonster

var _spineBoss: EndlessBossSpine = null
var _spineAura: EndlessBossSpine = null
var _skills: Array = []
var _currentTimestamp := 0.0
var _lastCheckedAnimFireTimestamp := -1.0
## the time of the last fire animation (a completed callback may come after a new fire animation)
var _lastAimFireTimestamp := -1.0
## endless_boss.CurrentSkillInfo[] (continue game)
var _lastSkillsInfo = null
var _phases: Array = []
var _phaseSkins: Array = []
var _currentPhase := 0
var _isTransitioningPhase := false
## the defeat played -> no animation (idle / atk / hit) may play over it any more
var _isDefeated := false


## endless_boss.MonsterConfig
func setServerMonsterConfig(monsterConfig) -> void:
	super(monsterConfig)
	for skillID in monsterConfig.get("skills", []):
		addSkill(int(skillID))
	var serverPhases: Array = monsterConfig.get("phases", [])
	if not serverPhases.is_empty():
		_phases = serverPhases
	elif _config.get("defaultPhases"):
		_phases = _config.defaultPhases
	_phaseSkins = _config.get("phaseSkins", [])
	_currentPhase = 0
	if not _phaseSkins.is_empty():
		_spineBoss.setSkin(_phaseSkins[0])
	var initialPhase = _getCurrentPhaseConfig()
	if initialPhase:
		_buffData.setPhaseBuffs(initialPhase)


func updateCurrentMonsterInfo(monsterInfo) -> void:
	super(monsterInfo)
	if monsterInfo:
		_lastSkillsInfo = monsterInfo.get("skills", [])
	_restorePhase()


## the phase of the current HP, without animation (continue game)
func _restorePhase() -> void:
	var correctPhase := _getPhaseByHP()
	if correctPhase == _currentPhase:
		return
	_currentPhase = correctPhase
	if _phaseSkins.size() > correctPhase:
		_spineBoss.setSkin(_phaseSkins[correctPhase])
	var phaseConfig = _getCurrentPhaseConfig()
	if phaseConfig:
		_buffData.setPhaseBuffs(phaseConfig)


func getFollowingOrbitTime() -> float:
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if skill01 and not skill01.cooldownClock.isRunning and _currentOrbitIndex < 0:
		return 0
	return super()


func addSkill(skillID: int) -> void:
	if getSkill(skillID):
		return
	var skill := EndlessBossSkill.create(skillID)
	skill.setTargetActor(self)
	_skills.append(skill)


func getSkill(skillID: int):
	for s in _skills:
		if s.getSkillID() == skillID:
			return s
	return null


func fire() -> void:
	_playLayer.spawnBossBulletsAt(getFirePositions())


func getSkills() -> Array: return _skills


func updateClock(dt: float) -> void:
	_currentTimestamp = _playLayer.getCurTimestamp()
	if not _isAppeared:
		_isAppeared = appearTime <= _currentTimestamp
		if _isAppeared:
			# only the skills of phase 0
			var phaseConfig = _getCurrentPhaseConfig()
			var allowed = phaseConfig.get("skillIndices") if phaseConfig else null
			for index in _skills.size():
				var skill = _skills[index]
				if allowed and not index in allowed:
					continue
				var skillInfo = null
				if _lastSkillsInfo:
					for si in _lastSkillsInfo:
						if int(si.get("type", 0)) == skill.getSkillID():
							skillInfo = si
							break
				if skillInfo:
					skill.resume(float(skillInfo.get("nextSkillTimestamp", 0)))
				else:
					skill.start()
	for skill in _skills:
		skill.updateClock(dt)
	super(dt)


func onSkillActiveStart(skillID: int) -> void:
	if skillID == ProtoEnum.endless_boss.SkillType.Skill01:
		_followingOrbitTime = 0


func getFollowingOrbitPosition():
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if skill01 and skill01.activeClock.isRunning:
		return skill01.getTargetPosition()
	return super()


func getCurrentOrbitPosition():
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if skill01:
		if skill01.activeClock.isRunning:
			return skill01.getStartPosition()
		if skill01.backswingClock.isRunning:
			return skill01.getTargetPosition()
		if skill01.cooldownClock.isRunning and _currentOrbitIndex < 0:
			return skill01.getTargetPosition()
	return super()


func updateFollowingOrbit(dt: float) -> void:
	super(dt)
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if skill01 and skill01.isInCycle():
		_currentOrbitIndex = -1


## back to the orbit: the nearest point, reached at the default speed
func findNewFollowingOrbitIndex() -> void:
	var pos: Vector2 = getPosition()
	var minDistance := INF
	for i in listPoints.size():
		var d: float = (listPoints[i] as Vector2).distance_to(pos)
		if d < minDistance:
			minDistance = d
			_followingOrbitIndex = i
	_followingOrbitTime = 0
	_timePerOrbitMoveToPath = minDistance / float(_config.defaultSpeed)
	_isMovingToPath = _timePerOrbitMoveToPath > 0


func _addSpine() -> void:
	_spineBoss = EndlessBossSpine.make(_getSpineBossName())
	(ui("_nodeSprite") as Control).add_child(_spineBoss)
	_spineBoss.position = _nodeSpriteCenter()
	_animIdle()
	_spineBoss.rotation_degrees = 180
	_spineBoss.scale = Vector2.ONE * _getSpineBossScale()
	_spineBoss.setAnimationCallback(_getSpineAnimHitName(), func(): _animIdle())
	_spineBoss.setAnimationCallback(_getSpineAnimAtkName(), func():
		if _currentTimestamp > _lastAimFireTimestamp + _getSpineAnimAtkDuration() * 1000 * 0.5:
			_animIdle())
	_spineBoss.setMix(_getSpineAnimAtkName(), _getSpineAnimHitName(), 0.05)
	_spineBoss.setMix(_getSpineAnimAtkName(), _getSpineAnimAtkName(), 0.05)
	_spineBoss.setMix(_getSpineAnimAtkName(), _getSpineAnimIdleName(), 0.05)
	_spineBoss.setMix(_getSpineAnimHitName(), _getSpineAnimHitName(), 0.05)


func _spineConfig(key: String, def):
	var sp = _config.get("spine") if _config else null
	return sp.get(key, def) if sp else def


func _getSpineBossName() -> String: return _spineConfig("ingame", "")
func _getSpineBossScale() -> float: return float(_spineConfig("scale", 0.7))
func _getSpineAnimAtkName() -> String: return _spineConfig("atk_name", "atk")
func _getSpineAnimHitName() -> String: return _spineConfig("hit_name", "hit")
func _getSpineAnimIdleName() -> String: return _spineConfig("idle_name", "idle")
func _getSpineAnimDefeatName() -> String: return _spineConfig("defeat_name", "defeat")
func _getSpineAnimAtkDuration() -> float: return float(_spineConfig("atk_duration", 0.85))


func _addAura() -> void:
	var nodeAura: Control = ui("_nodeAura")
	_spineAura = EndlessBossSpine.make(Res.spine_endless_boss_ingame_boss_aura)
	nodeAura.add_child(_spineAura)
	_spineAura.position = nodeAura.size * 0.5
	_spineAura.setAnimation(0, _getSpineAnimIdleName(), true)
	_spineAura.scale = Vector2.ONE * 0.7
	nodeAura.visible = true


## always moving
func _canStillMove() -> bool:
	return true


func isBoss() -> bool:
	return true


func _updateRotation(_curPoint: Vector2, _nextPoint: Vector2) -> void:
	pass


func getScreenRotation() -> float:
	return (ui("_nodeSprite") as Control).rotation_degrees


## faces the player (not while Skill01 dashes / spins)
func updateAfterMoving() -> void:
	var rot := EndlessBossUtils.getRotationFromTo(getPosition(), _playLayer.getPlayer().getPosition())
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if not skill01 or not (skill01.activeClock.isRunning or skill01.backswingClock.isRunning):
		(ui("_nodeSprite") as Control).rotation_degrees = rot


func canFire(curTimestamp: float) -> bool:
	return not isSkill02Active() and super(curTimestamp)


## the attack animation starts attackDuration before the bullet leaves
func checkFire(curTimestamp: float) -> bool:
	var attackSpeed := getAttackSpeed() * 1000
	var attackDuration := _getSpineAnimAtkDuration() * 1000
	var isAnimFireTick := (_lastCheckedAnimFireTimestamp == -1 or _lastCheckedAnimFireTimestamp != _lastFire) \
		and curTimestamp - _lastFire >= attackSpeed - attackDuration
	if isAnimFireTick:
		_animFire()
		_lastCheckedAnimFireTimestamp = _lastFire
	var attackSpeedMs := getAttackSpeed() * 1000
	if curTimestamp - _lastFire < attackSpeedMs:
		return false
	_lastFire = curTimestamp
	return true


func _canPlayAnimFire() -> bool: return true


func _animFire() -> void:
	if _isDefeated or not _canPlayAnimFire():
		return
	_spineBoss.setAnimation(0, _getSpineAnimAtkName(), false)
	_lastAimFireTimestamp = _currentTimestamp


func _canPlayAnimIdle() -> bool: return true


func _animIdle() -> void:
	if _isDefeated or not _canPlayAnimIdle():
		return
	_spineBoss.setTimeScale(1)
	_spineBoss.setAnimation(0, _getSpineAnimIdleName(), true)


func _canPlayAnimCriticalHit() -> bool: return true


func _animCriticalHit() -> void:
	if _isDefeated or not _canPlayAnimCriticalHit():
		return
	_spineBoss.setTimeScale(1)
	_spineBoss.setAnimation(0, _getSpineAnimHitName(), false)


func _runCaughtAction() -> void:
	_isDefeated = true
	_spineBoss.setTimeScale(1)
	_spineBoss.setAnimation(0, _getSpineAnimDefeatName(), false)


func isSkill02Active() -> bool:
	var skill02 = getSkill(ProtoEnum.endless_boss.SkillType.Skill02)
	return skill02 != null and skill02.activeClock.isRunning


func getAttackSpeed() -> float:
	var attackSpeed := _attackSpeed
	var skill02 = getSkill(ProtoEnum.endless_boss.SkillType.Skill02)
	if skill02 and skill02.activeClock.isRunning:
		attackSpeed = attackSpeed * float(skill02.getSkillConfig().detail.attackSpeedBonus)
	var bonus := _buffData.getBuffValue(ProtoEnum.endless_boss.BuffType.BuffAttackSpeed)
	if bonus:
		attackSpeed = attackSpeed / (1 + bonus)
	return attackSpeed


func beHit(damage: float, isCritical: bool) -> void:
	super(damage, isCritical)
	_checkPhaseTransition()


# ──────────────────────── phases ────────────────────────

func _getCurrentPhaseConfig():
	if _phases.is_empty() or _currentPhase < 0 or _currentPhase >= _phases.size():
		return null
	return _phases[_currentPhase]


## hpPercent = the HP at the end of the phase: the highest phase passed; dead (< 0 %) = after the last
func _getPhaseByHP() -> int:
	if _phases.is_empty():
		return 0
	var hpPercent := _hp / _maxHP * 100 if _maxHP > 0 else 0.0
	var result := 0
	for i in _phases.size():
		if hpPercent <= float(_phases[i].get("hpPercent", 0)):
			result = i + 1
	if hpPercent < 0:
		result = _phases.size()
	return result


func _isSkillActive() -> bool:
	for s in _skills:
		if s.isInCycle():
			return true
	return false


func _checkPhaseTransition() -> void:
	var newPhase := _getPhaseByHP()
	if newPhase <= _currentPhase:
		return
	_transitionToPhase(newPhase)


## both phases: nothing; new only: start; old only: pending stop in a cycle, else stop
func _orchestrateSkillsForPhase(oldPhase: int, newPhase: int) -> void:
	var oldConfig = _phases[oldPhase] if oldPhase < _phases.size() else null
	var newConfig = _phases[newPhase] if newPhase < _phases.size() else null
	var oldIndices = oldConfig.get("skillIndices") if oldConfig else null
	var newIndices = newConfig.get("skillIndices") if newConfig else null
	for index in _skills.size():
		var skill = _skills[index]
		var wasInOld: bool = not oldIndices or index in oldIndices
		var isInNew: bool = not newIndices or index in newIndices
		if wasInOld and isInNew:
			skill.resetPendingStop()
		elif not wasInOld and isInNew:
			skill.resetPendingStop()
			skill.start()
		elif wasInOld and not isInNew:
			if skill.isInCycle():
				skill.pendingStop()
			else:
				skill.stop()


func _transitionToPhase(phase: int) -> void:
	var prevPhase := _currentPhase
	_currentPhase = phase
	_orchestrateSkillsForPhase(prevPhase, phase)
	var phaseConfig = _getCurrentPhaseConfig()
	if phaseConfig:
		_buffData.setPhaseBuffs(phaseConfig)
	if _playLayer:
		var fragments := 0
		if phase >= _phases.size():
			for p in _phases:
				if float(p.get("hpPercent", 0)) < 0:
					fragments = int(p.get("fragments", 0))
					break
		elif phaseConfig:
			fragments = int(phaseConfig.get("fragments", 0))
		_playLayer._onBossPhaseTransition(self, prevPhase, phase, fragments)
