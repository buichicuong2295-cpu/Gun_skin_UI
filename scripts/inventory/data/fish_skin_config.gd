## FishSkinConfig — ported from src/game/inventory/data/fishSkinConfig.js (FishSkinConfig): one fish type of the
## aquarium tab (fish_skin_config.json entry): sort value, amount of owned skins (the default one counts), "new" time.
## FishSkinItemConfig (same JS file) is in fish_skin_item_config.gd.
class_name FishSkinConfig
extends RefCounted

var _isNew: float = 0
## Use to sort in Aquarium Inventory, bigger is before
var _value: float = 0
var _fishType := 0
var _listSkin = null  # Array of item ids, filled on first getListSkin
var _amountSkinAvailable := 1


func setValue(value: float) -> void:
	_value = value


func setFishType(fishType: int) -> void:
	_fishType = fishType


func getValue() -> float:
	return _value


func getFishType() -> int:
	return _fishType


func getListSkin() -> Array:
	if _listSkin == null:
		_listSkin = InventoryManager.getInstance().getFishSkinsWithType(_fishType)
	return _listSkin


func getAmountSkinAvailable() -> int:
	return _amountSkinAvailable


func resetSkin() -> void:
	_amountSkinAvailable = 1


func addSkin(_id: int = 0) -> void:
	_amountSkinAvailable += 1


func setNew(isNew: float) -> void:
	_isNew = isNew


func isNew() -> bool:
	return _isNew > 0
