## EndlessBossGearData — ported from src/game/endless-boss/data/inventory/EndlessBossGearData.js
## (+ EndlessBossGearRarityData.js as the inner class GearRarity) One gear (endless_boss.Gear) or a preview of one.
class_name EndlessBossGearData
extends RefCounted

## endless_boss.Gear
var _serverConfig = null
var _gearRarity: GearRarity = null
var _inventory = null  # EndlessBossInventoryData
var _type := 0
var _rarityType := 0
var _level := 0
var _isSelected := false
var _isEvolveChosen := false
var _isEvolveEnabled := false
var _isNew := false
## BuffInfo[]
var _maxBuffs = null


static func create(serverConfig: Dictionary, gearRarity: GearRarity, inventory) -> EndlessBossGearData:
	var data := EndlessBossGearData.new()
	data.setData(serverConfig, gearRarity)
	data.setInventory(inventory)
	return data


static func createPreview(gearType: int, gearRarity: GearRarity, maxBuffs = null, level: int = 1) -> EndlessBossGearData:
	var data := EndlessBossGearData.new()
	data.setType(gearType)
	data.setGearRarity(gearRarity)
	data.setMaxBuffs(maxBuffs)
	data.setLevel(level if level else 1)
	return data


func setData(serverConfig: Dictionary, gearRarity: GearRarity) -> void:
	_serverConfig = serverConfig
	_gearRarity = gearRarity
	_type = serverConfig.type
	_level = serverConfig.level
	_rarityType = _gearRarity.getType()
	EndlessBossUtils.sortBuffs(serverConfig.buffs)
	EndlessBossUtils.sortBuffs(serverConfig.nextBuffs)


func setInventory(inventory) -> void: _inventory = inventory
func getServerConfig(): return _serverConfig


func setGearRarity(gearRarity: GearRarity) -> void:
	_gearRarity = gearRarity
	_rarityType = gearRarity.getType()


func getGearRarity() -> GearRarity: return _gearRarity
func getID() -> int: return _serverConfig.id if _serverConfig else 0
func getBuffs() -> Array: return _serverConfig.buffs if _serverConfig else []
func getNextBuffs() -> Array: return _serverConfig.nextBuffs if _serverConfig else []


func setMaxBuffs(maxBuffs) -> void:
	_maxBuffs = maxBuffs
	EndlessBossUtils.sortBuffs(_maxBuffs)


func getMaxBuffs(): return _maxBuffs
func setType(type: int) -> void: _type = type
func getType() -> int: return _type
func setLevel(level: int) -> void: _level = level
func getLevel() -> int: return _level
func getMaxLevel() -> int: return _gearRarity.getMaxLevel()
func setRarityType(rarityType: int) -> void: _rarityType = rarityType
func getRarityType() -> int: return _rarityType
func getEvolveCostGear() -> int: return _gearRarity.getEvolveCostGear()
func getEvolveCostPearl() -> float: return _gearRarity.getEvolveCostPearl()
func getEvolveSuccessRate() -> float: return _gearRarity.getEvolveSuccessRate()
func getUpgradeCostPearl() -> float: return float(_serverConfig.upgradeCostPearl)
func getResetReceivePearl() -> float: return float(_serverConfig.resetReceivePearl)
func setIsSelected(v: bool) -> void: _isSelected = v
func isSelected() -> bool: return _isSelected
func getInventory(): return _inventory


func canUpgrade() -> bool:
	return getLevel() < getMaxLevel() and getUpgradeCostPearl() <= _inventory.getPearl()


## reset refunds of every other gear of this type (upper bound of the upgrade-with-reset check)
func getResetPoolPearl() -> float:
	var total := 0.0
	for other in _inventory.getGears():
		if other.getID() == getID() or other.getType() != getType():
			continue
		total += other.getResetReceivePearl()
	return total


## pearl on hand + reset refunds cover one level (the server's preview check)
func canUpgradeWithReset() -> bool:
	if isMaxLevel():
		return false
	return _inventory.getPearl() + getResetPoolPearl() >= getUpgradeCostPearl()


func isMaxLevel() -> bool: return getLevel() >= getMaxLevel()
func isMaxRarity() -> bool: return getRarityType() >= _inventory.getMaxRarity()
func setIsEvolveChosen(v: bool) -> void: _isEvolveChosen = v
func toggleIsEvolveChosen() -> void: _isEvolveChosen = not _isEvolveChosen
func isEvolveChosen() -> bool: return _isEvolveChosen
func setIsEvolveEnabled(v: bool) -> void: _isEvolveEnabled = v
func isEvolveEnabled() -> bool: return _isEvolveEnabled
func setIsNew(v: bool) -> void: _isNew = v
func isNew() -> bool: return _isNew


func canEvolve() -> bool:
	return not isMaxRarity() and getEvolveCostPearl() <= _inventory.getPearl()


func getSimilarGearKey() -> String: return "%d_%d" % [getType(), getRarityType()]
func getSimilarGearKey2() -> String: return "%d_%d_%d" % [getType(), getRarityType(), getLevel()]


func getItemID() -> int:
	var config = EndlessBossConfig.EBGear.getConfig(getType())
	return config.idStart + getRarityType() - 1


## EndlessBossGearRarityData: endless_boss.GearRarity
class GearRarity extends RefCounted:
	var _serverConfig: Dictionary

	func _init(serverConfig: Dictionary) -> void:
		_serverConfig = serverConfig

	func getType() -> int: return _serverConfig.type
	func getMaxLevel() -> int: return _serverConfig.maxLevel
	func getEvolveCostGear() -> int: return _serverConfig.evolveCostGear
	func getEvolveCostPearl() -> float: return float(_serverConfig.evolveCostPearl)
	func getEvolveSuccessRate() -> float: return float(_serverConfig.evolveSuccessRate)
