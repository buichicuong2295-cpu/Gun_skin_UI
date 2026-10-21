## EndlessBossBuffData — ported from src/game/endless-boss/data/EndlessBossBuffData.js (+ EndlessBossOrbBuffData.js)
## Buffs of an actor in a play: input buffs (+ orb stacks for the player, + phase bonus for a boss) capped by limits.
## Inner classes: Player (EndlessBossBuffDataPlayer), Monster (EndlessBossBuffDataMonster), OrbBuff (EndlessBossOrbBuffData).
class_name EndlessBossBuffData
extends RefCounted

## buff type -> value
var _inputBuffs := {}
var _buffLimits := {}


## endless_boss.StageConfig
func initBuffs(_stageConfig) -> void:
	pass


func getBuffValue(buffType: int) -> float:
	var value := float(_inputBuffs.get(buffType, 0)) + getOrbBuffValue(buffType)
	if _buffLimits.has(buffType):
		value = minf(value, _buffLimits[buffType])
	return value


func getBuffValueInt(buffType: int) -> int:
	var valueInt := roundi(getBuffValue(buffType))
	if _buffLimits.has(buffType):
		valueInt = mini(valueInt, roundi(_buffLimits[buffType]))
	return valueInt


func getOrbBuffValue(_buffType: int) -> float:
	return 0


## EndlessBossBuffDataPlayer: input buffs + orb stacks
class Player extends EndlessBossBuffData:
	## orb type -> OrbBuff
	var _orbBuffs := {}

	func initBuffs(stageConfig) -> void:
		_inputBuffs.clear()
		for config in stageConfig.player.inputBuffs:
			_inputBuffs[config.type] = float(config.value)
		_orbBuffs.clear()
		for config in stageConfig.orbConfigs:
			_orbBuffs[config.type] = OrbBuff.new(config)
		_buffLimits.clear()
		for buffLimit in stageConfig.player.buffLimits:
			_buffLimits[buffLimit.type] = float(buffLimit.value)

	## true = the overflow skill fires (the orb was already at max)
	func increaseOrbBuff(orbType: int) -> bool:
		return _orbBuffs[orbType].increaseBuff()

	func getOrbBuff(orbType: int) -> OrbBuff:
		return _orbBuffs.get(orbType)

	func getOrbBuffValue(buffType: int) -> float:
		var v := 0.0
		for orbBuff in _orbBuffs.values():
			v += orbBuff.getBuffValue(buffType)
		return v

	func getOrbStackIdx(orbType: int) -> int:
		var orbBuff: OrbBuff = _orbBuffs.get(orbType)
		return orbBuff.getStackIdx() if orbBuff else -1

	func getOrbMaxStackIdx(orbType: int) -> int:
		var orbBuff: OrbBuff = _orbBuffs.get(orbType)
		return orbBuff.getMaxStackIdx() if orbBuff else -1

	## endless_boss.CurrentBuffsInfo (resume)
	func updateCurrentBuffsInfo(currentBuffsInfo) -> void:
		if not currentBuffsInfo:
			return
		for orbBuffInfo in currentBuffsInfo.orbBuffs:
			var orbBuff := getOrbBuff(orbBuffInfo.type)
			if orbBuff:
				orbBuff.setStackIdx(orbBuffInfo.stackIdx)


## EndlessBossBuffDataMonster: the phase bonuses only
class Monster extends EndlessBossBuffData:
	func initBuffs(_stageConfig) -> void:
		pass

	## {attackBonus, attackSpeedBonus}
	func setPhaseBuffs(phaseConfig: Dictionary) -> void:
		_inputBuffs[ProtoEnum.endless_boss.BuffType.BuffPercentAttack] = float(phaseConfig.get("attackBonus", 0))
		_inputBuffs[ProtoEnum.endless_boss.BuffType.BuffAttackSpeed] = float(phaseConfig.get("attackSpeedBonus", 0))

	func getOrbBuffValue(_buffType: int) -> float:
		return 0


## EndlessBossOrbBuffData: endless_boss.OrbConfig + the current stack (-1 = none)
class OrbBuff extends RefCounted:
	var _config: Dictionary
	var _stackIdx := -1

	func _init(config: Dictionary) -> void:
		_config = config

	func getConfig() -> Dictionary: return _config
	func getType() -> int: return _config.type

	## true when it was already at max (not for the defense orb)
	func increaseBuff() -> bool:
		var isMax := isMaxLevel()
		_stackIdx = mini(_stackIdx + 1, getMaxStackIdx())
		return isMax if getType() != ProtoEnum.endless_boss.OrbType.OrbV2Defense else false

	func getBuffTypes() -> Array:
		return _config.stackConfigs.map(func(b): return b.buffType)

	func getBuffValue(buffType: int) -> float:
		if _stackIdx < 0:
			return 0
		for buff in _config.stackConfigs:
			if buff.buffType == buffType:
				return float(buff.stacks[_stackIdx])
		return 0

	func getStackIdx() -> int: return _stackIdx
	func getMaxStackIdx() -> int: return _config.stackConfigs[0].stacks.size() - 1
	func getLevel() -> int: return _stackIdx + 1
	func getLevelMax() -> int: return getMaxStackIdx() + 1
	func isMaxLevel() -> bool: return getStackIdx() >= getMaxStackIdx()
	func setStackIdx(v: int) -> void: _stackIdx = v
	func getStackConfigs() -> Array: return _config.stackConfigs
