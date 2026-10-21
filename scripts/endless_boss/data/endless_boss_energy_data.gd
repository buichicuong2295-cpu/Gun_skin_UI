## EndlessBossEnergyData — ported from src/game/endless-boss/data/inventory/EndlessBossEnergyData.js
## Energy to play: regenerates `energyPerUnit` every `unitRegenTime` ms from `timeStart` (server ms) up to the capacity.
class_name EndlessBossEnergyData
extends RefCounted

var _energy := 0.0
var _timeStart := 0.0  # ms (server)
var _unitRegenTime := 0.0  # ms
var _energyPerUnit := 0.0
var _capacity := 0.0
var _energyCostToPlay := 0.0


## endless_boss.EnergyInfo
func parseProtoEnergyInfo(energyInfo: Dictionary) -> void:
	_energy = float(energyInfo.energy)
	_timeStart = float(energyInfo.timeStart)
	_unitRegenTime = float(energyInfo.unitRegenTime)
	_energyPerUnit = float(energyInfo.energyPerUnit)
	_capacity = float(energyInfo.capacity)
	_energyCostToPlay = float(energyInfo.energyCostToPlay)


func getEnergy() -> float:
	_updateEnergy()
	return _energy


## client seconds of the next unit
func getEnergyIncreaseAt() -> float:
	return ceilf(SystemModule.getInstance().toClientTime(_timeStart + _unitRegenTime) / 1000.0)


func getStrEnergyTimeToFull() -> String:
	var needMs := maxf(1, getEnergyTimeToPlay())
	return TimeUtil.formatDurationTime(ceilf(needMs / 1000.0), 2)


## ms until there is enough to play once
func getEnergyTimeToPlay() -> float:
	var elapsedMs := maxf(0, SystemModule.getInstance().getTimeServer() - _timeStart)
	var needEnergy := maxf(_energyCostToPlay - _energy, _energyPerUnit) / _energyPerUnit
	return needEnergy * _unitRegenTime - elapsedMs


## ms until full
func getEnergyTimeToFull() -> float:
	var elapsedMs := maxf(0, SystemModule.getInstance().getTimeServer() - _timeStart)
	var needEnergy := maxf(_capacity - _energy, _energyPerUnit) / _energyPerUnit
	return needEnergy * _unitRegenTime - elapsedMs


func getEnergyCostToPlay() -> float: return _energyCostToPlay
func getUnitRegenTime() -> float: return _unitRegenTime
func getEnergyPerUnit() -> float: return _energyPerUnit
func getCapacity() -> float: return _capacity
func isFull() -> bool: return _energy >= _capacity
func canPlay() -> bool: return _energy >= _energyCostToPlay


func _updateEnergy() -> void:
	if _energy >= _capacity or _unitRegenTime <= 0:
		return
	var curMs := SystemModule.getInstance().getTimeServer()
	var elapsedMs := maxf(0, curMs - _timeStart)
	var elapsedUnits := floorf(elapsedMs / _unitRegenTime)
	var energy := clampf(elapsedUnits * _energyPerUnit, 0, _capacity)
	var extraMs := elapsedMs - elapsedUnits * _unitRegenTime
	_energy = clampf(_energy + energy, 0, _capacity)
	_timeStart = curMs - extraMs
