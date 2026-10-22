## FishSkinItemConfig — ported from src/game/inventory/data/fishSkinConfig.js (FishSkinItemConfig): one skin of the
## skin bar of the aquarium tab (id, sort value, new / selected / owned).
class_name FishSkinItemConfig
extends RefCounted

var _skinId := 0
var _value: float = 0
var _isNew: float = 0
var _isSelected := false
var _isAvailable := false


func setSkinId(id: int) -> void:
	_skinId = id


func setValue(value: float) -> void:
	_value = value


func getSkinId() -> int:
	return _skinId


func getValue() -> float:
	return _value


func setNew(isNew: float) -> void:
	_isNew = isNew


func isNew() -> bool:
	return _isNew > 0


func setSelected(isSelected: bool) -> void:
	_isSelected = isSelected


func isSelected() -> bool:
	return _isSelected


func setAvailable(available: bool) -> void:
	_isAvailable = available


func isAvailable() -> bool:
	return _isAvailable
