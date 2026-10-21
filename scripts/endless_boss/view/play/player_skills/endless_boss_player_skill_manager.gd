## EndlessBossPlayerSkillManager — ported from src/game/endless-boss/view/play/player-skills/EndlessBossPlayerSkillManager.js
## The player's overflow skills: tick, clear, find by type, activate (a running one stacks its duration), restore
## on a continue game.
class_name EndlessBossPlayerSkillManager
extends RefCounted

var _skills: Array = []


func addSkill(skill) -> void:
	_skills.append(skill)


## dt: seconds (a skill may clear itself while ticking: index loop like the JS)
func update(dt: float) -> void:
	var i := 0
	while i < _skills.size():
		_skills[i].updateClock(dt)
		i += 1


func clear() -> void:
	for s in _skills:
		s.destroy()
	_skills = []


func getSkill(type: int):
	for s in _skills:
		if s.getSkillType() == type:
			return s
	return null


func clearSkill(skillType: int) -> bool:
	for i in _skills.size():
		if _skills[i].getSkillType() == skillType:
			_skills[i].destroy()
			_skills.remove_at(i)
			return true
	return false


func syncBuff() -> void:
	for s in _skills:
		s.syncBuff()


func activeSkill(skillType: int, player, playLayer) -> bool:
	var skill = getSkill(skillType)
	if skill:
		skill.stackDuration(float(EndlessBossConfig.EBOrbOverflowSkill.getConfig(skillType).duration))
		return true
	match skillType:
		ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet:
			addSkill(EndlessBossSkillLaser.createWithConfig(player, playLayer))
			return true
		ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet:
			addSkill(EndlessBossSkillChain.createWithConfig(player, playLayer))
			return true
		ProtoEnum.endless_boss.OrbOverflowSkillType.ExtraShield:
			addSkill(EndlessBossSkillShield.createWithConfig(player, playLayer))
			return true
	return false


## remainTime: ms left; remainShield: the shield HP (ExtraShield)
func activeSkillWhenResume(skillType: int, player, playLayer, remainTime: float, remainShield = null) -> bool:
	clearSkill(skillType)
	match skillType:
		ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet:
			var laser := EndlessBossSkillLaser.createWithConfig(player, playLayer)
			laser.activeClock.endTime = laser.activeClock.startTime + laser.activeClock.elapsedTime + remainTime
			laser.activeClock.duration = laser.activeClock.elapsedTime + remainTime
			addSkill(laser)
			return true
		ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet:
			var chain := EndlessBossSkillChain.createWithConfig(player, playLayer)
			chain.activeClock.endTime = chain.activeClock.startTime + chain.activeClock.elapsedTime + remainTime
			chain.activeClock.duration = chain.activeClock.elapsedTime + remainTime
			addSkill(chain)
			return true
		ProtoEnum.endless_boss.OrbOverflowSkillType.ExtraShield:
			var shield := EndlessBossSkillShield.createWithConfig(player, playLayer)
			if remainShield != null:
				shield._shieldHp = float(remainShield)
				shield._maxShieldHp = maxf(shield._maxShieldHp, float(remainShield))
			addSkill(shield)
			return true
	return false


## endless_boss.CurrentOrbBuffInfo[]
func updateCurrentOverflowSkills(player, playLayer, orbBuffs: Array) -> void:
	var T := ProtoEnum.endless_boss.OrbOverflowSkillType
	for orbBuff in orbBuffs:
		var orbHud = playLayer._getOrbHud(int(orbBuff.get("type", 0)))
		var remainTime: float = float(orbBuff.get("timestampFinish", 0)) - playLayer.getCurTimestamp()
		if orbBuff.get("laserBulletInfo") != null:
			activeSkillWhenResume(T.LaserBullet, player, playLayer, remainTime)
			if orbHud:
				orbHud.onOverflowActive(remainTime)
		if orbBuff.get("chainBulletInfo") != null:
			activeSkillWhenResume(T.ChainBullet, player, playLayer, remainTime)
			if orbHud:
				orbHud.onOverflowActive(remainTime)
		if orbBuff.get("extraShieldInfo") != null:
			activeSkillWhenResume(T.ExtraShield, player, playLayer, remainTime, orbBuff.extraShieldInfo.get("shieldHP", 0))
			if orbHud:
				orbHud.onOverflowActive(remainTime)
