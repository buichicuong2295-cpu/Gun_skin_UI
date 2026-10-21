## EndlessBossBoss01 — ported from EndlessBossBoss01 in src/game/endless-boss/view/play/EndlessBossMonster.js
## The octopus: always looks straight down (180), its bullets aim at the player; has Skill02.
class_name EndlessBossBoss01
extends EndlessBossBoss


func _onCreated() -> void:
	addSkill(ProtoEnum.endless_boss.SkillType.Skill02)


func getScreenRotation() -> float:
	return EndlessBossUtils.getRotationFromTo(getPosition(), _playLayer.getPlayer().getPosition())


func getOrbitRotation() -> float:
	return (ui("_nodeSprite") as Control).rotation_degrees


func updateAfterMoving() -> void:
	(ui("_nodeSprite") as Control).rotation_degrees = 180
