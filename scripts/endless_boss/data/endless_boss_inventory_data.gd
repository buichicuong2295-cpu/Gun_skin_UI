## EndlessBossInventoryData — ported from src/game/endless-boss/data/inventory/EndlessBossInventoryData.js
## Energy, pearl / flame, gears (+ rarities, selected per type), skins worn in the boss mode and their stats,
## the player's total stats / power, upgrade arrows, evolve / quick evolve / preview caches.
class_name EndlessBossInventoryData
extends RefCounted

const B := ProtoEnum.endless_boss.BuffType

var _hasInit := false
var _energyData := EndlessBossEnergyData.new()
var _pearl := 0.0
var _flame := 0.0
var _tempPearl := 0.0
## rarity type -> EndlessBossGearData.GearRarity
var _gearRarities := {}
var _maxRarity := 0
## gear id -> EndlessBossGearData (insertion order kept, like a JS Map)
var _gears := {}
## gear type -> EndlessBossGearData
var _selectedGears := {}
## IngameSkinStat[]
var _ingameSkinStats: Array = []
var _selectedSkinSet := ItemSet.new()
## PowerInfo[]
var _powerInfos: Array = []
## endless_boss.PlayerConfig
var _protoPlayer = null
## buff type -> value
var _stats := {}
var _gearBuffs := {}
var _skinBuffs := {}
var _totalPower := 0.0
## caches
var _evolveInputGears := {}
var _previewedGearMaxBuffs := {}
var _quickEvolvePreviewGears: Array = []
var _cacheGearRarities := {}
var _playResultRewards: Array = []
var _constants := {}
var _cacheUpgradeArrowGears := {}


## endless_boss.Inventory
func parseProtoInventory(protoInventory: Dictionary) -> void:
	var isInit := false
	if not _hasInit:
		isInit = true
		_hasInit = true
	parseProtoEnergyInfo(protoInventory.energyInfo)
	_pearl = float(protoInventory.pearl)
	_flame = float(protoInventory.flame)
	_gearRarities.clear()
	for protoGearRarity in protoInventory.gearRarities:
		_gearRarities[protoGearRarity.type] = EndlessBossGearData.GearRarity.new(protoGearRarity)
	if not protoInventory.gearRarities.is_empty():
		_maxRarity = protoInventory.gearRarities[-1].type
	_gears.clear()
	for protoGear in protoInventory.gears:
		_parseProtoGear(protoGear, isInit)
	_selectedGears.clear()
	var selectedGears: Dictionary = protoInventory.selectedGears
	for key in selectedGears:
		var gear: EndlessBossGearData = _gears.get(int(selectedGears[key]))
		if not gear:
			continue
		_selectedGears[int(key)] = gear
		gear.setIsSelected(true)
	_ingameSkinStats = protoInventory.ingameSkinStats
	for skinStat in _ingameSkinStats:
		EndlessBossUtils.sortBuffs(skinStat.buffs)
	parseSelectedSkins(protoInventory.selectedSkinIDs)
	_powerInfos = protoInventory.powerInfos


## a gear is "new" when its id did not exist or its rarity went up
func _parseProtoGear(protoGear: Dictionary, isInit: bool = false) -> void:
	var gear := EndlessBossGearData.create(protoGear, _gearRarities.get(protoGear.rarity), self)
	var rarityType := gear.getRarityType()
	var id: int = protoGear.id
	if isInit:
		_cacheGearRarities[id] = rarityType
	else:
		gear.setIsNew(int(_cacheGearRarities.get(id, 0)) < rarityType)
		_cacheGearRarities[id] = rarityType
	_gears[id] = gear


func parseProtoEnergyInfo(energyInfo: Dictionary) -> void:
	_energyData.parseProtoEnergyInfo(energyInfo)


## endless_boss.PlayerConfig
func parseProtoPlayer(protoPlayer) -> void:
	if not protoPlayer:
		return
	_protoPlayer = protoPlayer
	EndlessBossUtils.sortBuffs(_protoPlayer.buffLimits)


func parseConstants(consts: Dictionary) -> void:
	_constants = consts


func updateStats(isFilterSelectedSkins: bool = true) -> void:
	var gearStats := _getBuffs()
	_stats.clear()
	if not _protoPlayer:
		return
	_stats[B.BuffAttack] = float(_protoPlayer.attack) + _getBuff(gearStats, B.BuffAttack)
	_stats[B.BuffPercentAttack] = _getBuff(gearStats, B.BuffPercentAttack) + EndlessBossUtils.getRebornEndlessBossAttackBuff() * 0.01
	_stats[B.BuffHP] = float(_protoPlayer.hp) + _getBuff(gearStats, B.BuffHP)
	_stats[B.BuffAttackSpeed] = _getBuff(gearStats, B.BuffAttackSpeed)
	_stats[B.BuffMovementSpeed] = _getBuff(gearStats, B.BuffMovementSpeed)
	_stats[B.BuffCritChance] = float(_protoPlayer.critChance) + _getBuff(gearStats, B.BuffCritChance)
	_stats[B.BuffCritDamage] = float(_protoPlayer.critDamage) + _getBuff(gearStats, B.BuffCritDamage)
	_stats[B.BuffDamageReduction] = _getBuff(gearStats, B.BuffDamageReduction)
	# expired selected skins out
	if isFilterSelectedSkins:
		for skinID in _selectedSkinSet.getItemIds():
			if not ItemsManager.getInstance().hasItem(skinID):
				EndlessBossUtils.removeFromItemSet(_selectedSkinSet, skinID)
	_totalPower = _getTotalPower()
	_rebuildUpgradeCache()


func _rebuildUpgradeCache() -> void:
	_cacheUpgradeArrowGears.clear()
	var byType := {}
	for gear in _gears.values():
		if not byType.has(gear.getType()):
			byType[gear.getType()] = []
		byType[gear.getType()].append(gear)
	for type in byType:
		# a maxed high-rarity gear keeps the arrow off the lower ones of its type (pearl wasted otherwise)
		var target := _pickUpgradeTarget(byType[type])
		if target and (target.canUpgrade() or target.canUpgradeWithReset()):
			_cacheUpgradeArrowGears[type] = target


## highest rarity -> highest level -> equipped -> smallest id
func _pickUpgradeTarget(gears: Array) -> EndlessBossGearData:
	if gears.is_empty():
		return null
	var sorted := gears.duplicate()
	sorted.sort_custom(func(a, b):
		if a.getRarityType() != b.getRarityType():
			return a.getRarityType() > b.getRarityType()
		if a.getLevel() != b.getLevel():
			return a.getLevel() > b.getLevel()
		var ea := 0 if a.isSelected() else 1
		var eb := 0 if b.isSelected() else 1
		if ea != eb:
			return ea < eb
		return a.getID() < b.getID())
	return sorted[0]


func shouldShowUpgradeArrow(gear: EndlessBossGearData) -> bool:
	if not gear:
		return false
	var target: EndlessBossGearData = _cacheUpgradeArrowGears.get(gear.getType())
	return target != null and target.getID() == gear.getID()


func _getBuff(stats: Dictionary, type: int) -> float:
	return float(stats.get(type, 0))


## gear + skin buffs summed smallest first (same order as the server's total power), capped by the buff limits
func _getBuffs() -> Dictionary:
	var tempBuffs := {}
	_gearBuffs.clear()
	_skinBuffs.clear()
	var gearBuffs := _getGearBuffs()
	for buffType in gearBuffs:
		if not tempBuffs.has(buffType):
			tempBuffs[buffType] = []
		tempBuffs[buffType].append(gearBuffs[buffType])
		_gearBuffs[buffType] = float(_gearBuffs.get(buffType, 0)) + gearBuffs[buffType]
	var skinBuffs := _getSkinBuffs()
	for buffType in skinBuffs:
		if not tempBuffs.has(buffType):
			tempBuffs[buffType] = []
		tempBuffs[buffType].append(skinBuffs[buffType])
		_skinBuffs[buffType] = float(_skinBuffs.get(buffType, 0)) + skinBuffs[buffType]
	var buffs := {}
	for buffType in tempBuffs:
		var values: Array = tempBuffs[buffType]
		values.sort()
		var total := 0.0
		for v in values:
			total += v
		buffs[buffType] = total
	if _protoPlayer:
		for key in buffs.keys():
			for buffLimit in _protoPlayer.buffLimits:
				if buffLimit.type == key:
					buffs[key] = minf(buffs[key], float(buffLimit.value))
					break
	return buffs


func _getGearBuffs() -> Dictionary:
	var buffs := {}
	for gear in _selectedGears.values():
		for buff in gear.getBuffs():
			buffs[buff.type] = float(buffs.get(buff.type, 0)) + float(buff.value)
	return buffs


## owned + available skins of the stat types: the first matching stat of each
func _getSkinBuffs() -> Dictionary:
	var buffs := {}
	var allItems := {}
	for skinStat in _ingameSkinStats:
		for item in EndlessBossUtils.getItemsInventoryByServerItemType(skinStat.type):
			if not allItems.has(item.getId()):
				allItems[item.getId()] = item
	for item in allItems.values():
		if not item.isAvailable():
			continue
		var skinStat = getSkinStatByItemID(item.getId())
		if skinStat == null:
			continue
		for buff in skinStat.buffs:
			buffs[buff.type] = float(buffs.get(buff.type, 0)) + float(buff.value)
	return buffs


## IngameSkinStat whose category matches the item (blind box gun stats count for wings too) and whose skill is
## -1 or one of the item's attributes
func getSkinStatByItemID(itemID: int):
	var config := ItemsManager.getInstance().getItemConfig(itemID)
	if not config:
		return null
	for skinStat in _ingameSkinStats:
		var category := EndlessBossUtils.getCategoryByServerItemType(skinStat.type)
		if category == ItemConstants.CATEGORY.BB_GUN and config.getCategory() == ItemConstants.CATEGORY.BB_WINGS:
			category = ItemConstants.CATEGORY.BB_WINGS
		if category != config.getCategory():
			continue
		var matchedSkill: bool = skinStat.skill < 0
		if not matchedSkill:
			for attr in config.getAttributes():
				if attr.type == skinStat.skill:
					matchedSkill = true
					break
		if matchedSkill:
			return skinStat
	return null


func getTotalPower() -> float: return _totalPower


func _getTotalPower() -> float:
	var a: float = _constants.get("power_a_player", 1) if _constants.get("power_a_player") else 1.0
	var w_ap: float = _constants.get("power_w_ap") if _constants.get("power_w_ap") else 0.5
	var b: float = _constants.get("power_b_player") if _constants.get("power_b_player") else 0.5
	var w_dp: float = _constants.get("power_w_dp") if _constants.get("power_w_dp") else 0.01
	var w_eva: float = _constants.get("power_w_eva") if _constants.get("power_w_eva") else 0.001
	var attack := getStat(B.BuffAttack)
	var attackPercent := getStat(B.BuffPercentAttack)
	var critDamage := getStat(B.BuffCritDamage)
	var critChance := getStat(B.BuffCritChance)
	var attackSpeed := (1 + getStat(B.BuffAttackSpeed)) * (1.0 / float(_protoPlayer.attackSpeed))
	var damageReduction := getStat(B.BuffDamageReduction)
	var hp := getStat(B.BuffHP)
	var movementSpeed := getStat(B.BuffMovementSpeed)
	var attackPower := attack * (1 + attackPercent) * (1 + (critDamage - 1) * critChance) * attackSpeed
	var defPower := hp / (1 - damageReduction) * (1 + w_eva * movementSpeed)
	return roundf(a * w_ap * attackPower + b * w_dp * defPower)


func _getFinalAttack() -> float:
	var attack := getStat(B.BuffAttack)
	return attack + attack * getStat(B.BuffPercentAttack)


func _getPowerFactor(powerType: int) -> float:
	for info in _powerInfos:
		if info.type == powerType:
			return float(info.factor)
	return 0


func getEnergyData() -> EndlessBossEnergyData: return _energyData
func getEnergy() -> float: return _energyData.getEnergy()
func getPearl() -> float: return _pearl
func setPearl(v: float) -> void: _pearl = v
func getTempPearl() -> float: return _tempPearl
func setTempPearl(v: float) -> void: _tempPearl = v
func getFlame() -> float: return _flame
func setFlame(v: float) -> void: _flame = v


func getCurrency(itemID: int) -> float:
	match itemID:
		ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL: return getPearl()
		ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME: return getFlame()
		ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY: return getEnergy()
	return 0


func getMaxRarity() -> int: return _maxRarity
func getGears() -> Array: return _gears.values()
func getGear(gearID: int) -> EndlessBossGearData: return _gears.get(gearID)
func getSelectedGears() -> Dictionary: return _selectedGears
func getStats() -> Dictionary: return _stats
func getStat(buffType: int) -> float: return float(_stats.get(buffType, 0))
func getGearBuffs() -> Dictionary: return _gearBuffs
func getSkinBuffs() -> Dictionary: return _skinBuffs


func addSelectedGear(gearID: int) -> void:
	var gear: EndlessBossGearData = _gears.get(gearID)
	if not gear:
		return
	var oldGear: EndlessBossGearData = _selectedGears.get(gear.getType())
	if oldGear:
		oldGear.setIsSelected(false)
	gear.setIsSelected(true)
	_selectedGears[gear.getType()] = gear
	updateStats()


func removeSelectedGear(gearType: int) -> void:
	var gear: EndlessBossGearData = _selectedGears.get(gearType)
	if not gear:
		return
	gear.setIsSelected(false)
	_selectedGears.erase(gearType)
	updateStats()


func updateProtoGear(protoGear: Dictionary) -> void:
	var gear: EndlessBossGearData = _gears.get(protoGear.id)
	if not gear:
		return
	gear.setData(protoGear, _gearRarities.get(protoGear.rarity))
	updateStats()


func getTempEvolvedGear(gear: EndlessBossGearData) -> EndlessBossGearData:
	var gearRarity = _gearRarities.get(gear.getRarityType() + 1)
	if not gearRarity:
		return null
	return EndlessBossGearData.create(gear.getServerConfig(), gearRarity, self)


## endless_boss.ResponseGearEvolve: the inputs leave (kept for the result popup), the output comes in
func parseProtoEvolve(response: Dictionary) -> void:
	setPearl(float(response.pearl))
	setTempPearl(float(response.pearl) - float(response.pearlReceived))
	for gearID in response.inputGearIDs:
		var gear = _gears.get(int(gearID))
		if not gear:
			continue
		_gears.erase(int(gearID))
		_evolveInputGears[int(gearID)] = gear
	_parseProtoGear(response.outputGear)


func getEvolveInputGears(gearID: int) -> EndlessBossGearData: return _evolveInputGears.get(gearID)


## endless_boss.ResponseGearUpgradeWithReset: resets + the upgrade, stats rebuilt once
func parseProtoGearUpgradeWithReset(response: Dictionary) -> void:
	for protoGear in response.resetGears:
		var gear: EndlessBossGearData = _gears.get(protoGear.id)
		if gear:
			gear.setData(protoGear, _gearRarities.get(protoGear.rarity))
	var upgradeProtoGear = response.upgradeGear
	if upgradeProtoGear:
		var upgradeGear: EndlessBossGearData = _gears.get(upgradeProtoGear.id)
		if upgradeGear:
			upgradeGear.setData(upgradeProtoGear, _gearRarities.get(upgradeProtoGear.rarity))
	setPearl(float(response.pearl))
	updateStats()


## endless_boss.ResponseGearPreview
func parseProtoGearPreview(response: Dictionary) -> void:
	for gearPreview in response.gearPreviews:
		var k = gearPreview.gearKey
		_setPreviewedGearMaxBuffs(k.gearType, k.rarityType, gearPreview.maxBuffs)


func _setPreviewedGearMaxBuffs(gearType: int, rarityType: int, buffs: Array) -> void:
	EndlessBossUtils.sortBuffs(buffs)
	_previewedGearMaxBuffs[EndlessBossUtils.getGearAndRarityTypeKey(gearType, rarityType)] = buffs


func getPreviewedGearMaxBuffs(gearType: int, rarityType: int) -> Array:
	return _previewedGearMaxBuffs.get(EndlessBossUtils.getGearAndRarityTypeKey(gearType, rarityType), [])


func hasGearPreview(gearType: int, rarityType: int) -> bool:
	return _previewedGearMaxBuffs.has(EndlessBossUtils.getGearAndRarityTypeKey(gearType, rarityType))


## endless_boss.ResponseGearQuickEvolvePreview
func parseProtoQuickEvolvePreview(response: Dictionary) -> void:
	_quickEvolvePreviewGears = []
	for gearPreview in response.outputGearPreviews:
		var k = gearPreview.gearKey
		for level in gearPreview.levels:
			_setPreviewedGearMaxBuffs(k.gearType, k.rarityType, gearPreview.maxBuffs)
			_quickEvolvePreviewGears.append(createPreviewGearData(k.gearType, k.rarityType, gearPreview.maxBuffs, level))


## endless_boss.ResponseGearQuickEvolve
func parseProtoQuickEvolve(response: Dictionary) -> void:
	setPearl(float(response.pearl))
	setTempPearl(float(response.pearl) - float(response.pearlReceived))
	for gearID in response.inputGearIDs:
		_gears.erase(int(gearID))
	for gear in response.outputGears:
		_parseProtoGear(gear)


func getQuickEvolvePreviewGears() -> Array: return _quickEvolvePreviewGears


func getTempResetGear(gear: EndlessBossGearData) -> EndlessBossGearData:
	var data := EndlessBossGearData.create(gear.getServerConfig(), gear.getGearRarity(), self)
	data.setLevel(1)
	return data


func getShopGear(itemID: int, maxBuffs = null) -> EndlessBossGearData:
	var c = EndlessBossUtils.getGearAndRarityConfig(itemID)
	if c == null:
		return null
	return createPreviewGearData(c.gearConfig.type, c.rarityConfig.type, maxBuffs)


func createPreviewGearData(gearType: int, rarityType: int, maxBuffs = null, level: int = 1) -> EndlessBossGearData:
	var gearRarity = _gearRarities.get(rarityType)
	if not gearRarity:
		return null
	return EndlessBossGearData.createPreview(gearType, gearRarity, maxBuffs, level)


## max level + the max stats (HtmlText markup)
func getGearHintStr(itemID: int) -> String:
	var c = EndlessBossUtils.getGearAndRarityConfig(itemID)
	if c == null:
		return ""
	var gearType: int = c.gearConfig.type
	var rarityType: int = c.rarityConfig.type
	var gearData := createPreviewGearData(gearType, rarityType)
	if not gearData:
		return ""
	var strMaxLevel := Localization.text("txt_max_level_2").replace("@color@", "#ffffff") \
		.replace("{level}", MeowUtils.formatNumber(gearData.getMaxLevel(), 13))
	var desc := HtmlText.richTextStrToHtmlStr(strMaxLevel)
	desc += "\n" + EndlessBossUtils.getStrStatMaxBuffs(getPreviewedGearMaxBuffs(gearType, rarityType), "#FFFFFF")
	return desc


func hasRedDot() -> bool:
	return hasGearToUpgrade() or hasGearToEvolve()


func hasGearToUpgrade() -> bool:
	return not _cacheUpgradeArrowGears.is_empty()


func hasGearToEvolve() -> bool:
	var similarGears := {}
	for gear in getGears():
		var key: String = gear.getSimilarGearKey()
		if not similarGears.has(key):
			similarGears[key] = []
		similarGears[key].append(gear)
	for arr in similarGears.values():
		var gear: EndlessBossGearData = arr[0]
		if arr.size() >= gear.getEvolveCostGear() and gear.canEvolve():
			return true
	return false


func parseSelectedSkins(selectedSkinIDs: Array) -> void:
	_selectedSkinSet.clear()
	for skinID in selectedSkinIDs:
		if ItemsManager.getInstance().getItemConfig(int(skinID)):
			_selectedSkinSet.addItem(ItemData.create(int(skinID), 1, -1))


func getGunSkin() -> int:
	var s := _selectedSkinSet.getGunSkin()
	return s.getId() if s else -1


func getWing() -> int:
	var s := _selectedSkinSet.getWing()
	return s.getId() if s else -1


func getTrail() -> int:
	var s := _selectedSkinSet.getTrail()
	return s.getId() if s else -1


func getSelectedSkinSet() -> ItemSet: return _selectedSkinSet
func getSelectedSkinIDs() -> Array: return _selectedSkinSet.getItemIds()
func isSelectedSkin(itemID: int) -> bool: return itemID in _selectedSkinSet.getItemIds()
func setPlayResultRewards(rewards) -> void: _playResultRewards = rewards if rewards else []
func getPlayResultRewards() -> Array: return _playResultRewards


## owns a gear of a type but wears none of it
func hasUnequippedGear() -> bool:
	for gear in _gears.values():
		if not _selectedGears.has(gear.getType()):
			return true
	return false


func updateGearsAsOld() -> void:
	for gear in _gears.values():
		gear.setIsNew(false)
