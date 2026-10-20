## MapSagaCondition — ported from src/game/map-saga/logic/MapSagaBase.js (MapSagaCondition + MapSagaConditionUnlockCurrency)
class_name MapSagaCondition
extends RefCounted

var _condition: int = MapSagaConstants.CONDITION.NONE
var _currentValue := 0.0
var _unlockValue := 0.0
var _unlockCurrency: UnlockCurrency = null


func setCondition(condition: int) -> void: _condition = condition
func getCondition() -> int: return _condition
func setCurrentValue(value: float) -> void: _currentValue = value
func getCurrentValue() -> float: return _currentValue
func setUnlockValue(value: float) -> void: _unlockValue = value
func getUnlockValue() -> float: return _unlockValue
func setUnlockCurrency(currency: UnlockCurrency) -> void: _unlockCurrency = currency
func getUnlockCurrency() -> UnlockCurrency: return _unlockCurrency


func updateProgress(value: float) -> void:
	_currentValue += value


func hasDone() -> bool:
	return _currentValue >= _unlockValue


func getPercent() -> float:
	return _currentValue * 100 / _unlockValue


func unlock() -> void:
	_currentValue = _unlockValue


## MapSagaConditionUnlockCurrency
class UnlockCurrency:
	const ITEM_ID_GEM := ItemUtils.ITEM_ID_GEM

	var currency := ITEM_ID_GEM
	var price := 1000.0

	## JS compares with ItemConstants.ITEM_ID.NONE, which is undefined -> only the price matters
	func canUseCurrencyToUnlock() -> bool:
		return price > 0
