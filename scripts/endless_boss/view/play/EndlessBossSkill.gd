## EndlessBossSkill — ported from src/game/endless-boss/view/play/EndlessBossSkill.js (EndlessBossSkill01 / 02 / 03 and
## the EndlessBossSkill.create factory)
## Skill01 (Arlong): stops, aims at the player, dashes there, spins the blade (hits once per spin).
## Skill02 (octopus): cooldown -> active only, fires 3 bullets (+-30 deg) at its attack speed x attackSpeedBonus.
## Skill03 (crab): stops, aims, throws the bouncing claw.
class_name EndlessBossSkill
extends RefCounted


static func create(skillID: int) -> EndlessBossSkillBehavior:
	match skillID:
		ProtoEnum.endless_boss.SkillType.Skill02:
			return EndlessBossSkill02.new()
		ProtoEnum.endless_boss.SkillType.Skill03:
			return EndlessBossSkill03.new()
	return EndlessBossSkill01.new()

