## EndlessBossOverflowSkillBehavior — ported from src/game/endless-boss/view/play/player-skills/EndlessBossOverflowSkillBehavior.js
## A player skill fired by a full orb (laser, chain, shield): play layer + player kept directly, active for a
## duration that stacks, cleared from the manager when it ends.
class_name EndlessBossOverflowSkillBehavior
extends EndlessBossSkillBehavior

var _playLayer = null
var _player = null


func getPlayLayer(): return _playLayer
func getPlayer(): return _player


func getSkillType() -> int:
	return ProtoEnum.endless_boss.OrbOverflowSkillType.None


func isRunning() -> bool:
	return activeClock.isRunning


func stackDuration(additionalMs: float) -> void:
	if activeClock.isRunning:
		activeClock.duration += additionalMs
		activeClock.endTime += additionalMs


func onSkillActiveDone() -> void:
	var type := getSkillType()
	if _playLayer and _playLayer._skillManager:
		_playLayer._skillManager.clearSkill(type)
	if _player:
		_player.deActiveSkill(type)


## durationMs: 0 = the configured one
func activate(durationMs: float = 0) -> void:
	if durationMs:
		activeClock.duration = durationMs
	activeClock.start(getCurTimestamp())


func destroy() -> void:
	pass
