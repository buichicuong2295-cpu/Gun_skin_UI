## ItemSet — ported from src/game/inventory/data/ItemSet.js: the equipped set (gun skin, wings, HUD, trail, shield,
## 3 gems, one skin per fish type). ItemSet.getMine() = game.userData.itemSet, filled from INVENTORY_LIST equipIds
## and PROFILE_INVENTORY_EQUIP (LobbyModule._updateItemSet -> updateFromIds).
class_name ItemSet
extends RefCounted

static var _mine: ItemSet = null

var _hud: ItemData = null
var _wing: ItemData = null
var _trail: ItemData = null
var _shield: ItemData = null
var _gem00: ItemData = null
var _gem01: ItemData = null
var _gem02: ItemData = null
var _gunSkin: ItemData = null
var _fishSkins: Dictionary = {}  # fishType -> ItemData (null = default skin)


static func getMine() -> ItemSet:
	if _mine == null:
		_mine = ItemSet.new()
	return _mine


func _init() -> void:
	_fishSkins = getListFishSkinDefault()


func resetOnLogin() -> void:
	clear()
	_fishSkins = getListFishSkinDefault()


## ItemsManager.getListFishSkinDefault: the default skin of every fish type
static func getListFishSkinDefault() -> Dictionary:
	var skins := {}
	for item in ItemsManager.getInstance().getItemsConfigByCategories([ItemConstants.CATEGORY.FISH_SKIN]):
		if item and item.isSkinDefault():
			skins[item.getFishType()] = ItemData.create(item.getId(), 1, 1)
	return skins


func getGunSkin() -> ItemData: return _gunSkin
func getHUD() -> ItemData: return _hud
func getWing() -> ItemData: return _wing
func getTrail() -> ItemData: return _trail
func getShield() -> ItemData: return _shield
func getGem00() -> ItemData: return _gem00
func getGem01() -> ItemData: return _gem01
func getGem02() -> ItemData: return _gem02
func setHUD(v: ItemData) -> void: _hud = v
func setGunSkin(v: ItemData) -> void: _gunSkin = v
func setWing(v: ItemData) -> void: _wing = v
func setTrail(v: ItemData) -> void: _trail = v
func setShield(v: ItemData) -> void: _shield = v
func setGem00(v: ItemData) -> void: _gem00 = v
func setGem01(v: ItemData) -> void: _gem01 = v
func setGem02(v: ItemData) -> void: _gem02 = v


func hasGem(gem: ItemData) -> bool:
	if gem == null:
		return false
	for g in [_gem00, _gem01, _gem02]:
		if g and g.getId() == gem.getId():
			return true
	return false


func addGem(gem: ItemData) -> void:
	if hasGem(gem):
		return
	if _gem00 == null:
		_gem00 = gem
	elif _gem01 == null:
		_gem01 = gem
	elif _gem02 == null:
		_gem02 = gem


func addFishSkin(fishSkin: ItemData) -> void:
	if fishSkin:
		var config := ItemsManager.getInstance().getItemConfig(fishSkin.getId())
		_fishSkins[config.getFishType() if config else 0] = fishSkin


func useFishSkinDefault(fishType: int) -> void:
	_fishSkins[fishType] = null


func clear() -> void:
	_hud = null
	_wing = null
	_trail = null
	_shield = null
	_gem00 = null
	_gem01 = null
	_gem02 = null
	_gunSkin = null


## ids sent with PROFILE_INVENTORY_EQUIP: equipment, non-default fish skins, best guild medal
func getItemIds() -> Array:
	var ids := []
	for it in [_hud, _wing, _trail, _shield, _gem00, _gem01, _gem02, _gunSkin]:
		if it:
			ids.append(it.getId())
	for fishType in _fishSkins:
		var skin: ItemData = _fishSkins[fishType]
		if skin:
			var config := ItemsManager.getInstance().getItemConfig(skin.getId())
			if not (config and config.isSkinDefault()):
				ids.append(skin.getId())
	var medals := ItemsManager.getInstance().getItemsInventoryByCategory(ItemConstants.CATEGORY.GUILD_MEDAL, true)
	if medals.size() > 0:
		medals.sort_custom(func(a, b): return a.getId() > b.getId())
		ids.append(medals[0].getId())
	return ids


func getFishSkinByType(fishType: int) -> int:
	var it: ItemData = _fishSkins.get(fishType)
	return it.getId() if it else -1


func getNumGem() -> int:
	var count := 0
	for g in [_gem00, _gem01, _gem02]:
		if g:
			count += 1
	return count


## removeGemById(id): the removed id, or -1 (JS undefined)
func removeGemById(id: int) -> int:
	if _gem00 and _gem00.getId() == id:
		_gem00 = null
	elif _gem01 and _gem01.getId() == id:
		_gem01 = null
	elif _gem02 and _gem02.getId() == id:
		_gem02 = null
	else:
		return -1
	return id


## LobbyModule.addItemToItemSet(itemId) / ItemSet.addItem: by category
func addItem(item: ItemData) -> void:
	var config := ItemsManager.getInstance().getItemConfig(item.getId())
	if config == null:
		return
	match config.getCategory():
		ItemConstants.CATEGORY.GUN_SKIN:
			_gunSkin = item
		ItemConstants.CATEGORY.WING:
			_wing = item
		ItemConstants.CATEGORY.TRAIL:
			_trail = item
		ItemConstants.CATEGORY.HUD:
			_hud = item
		ItemConstants.CATEGORY.SHIELD:
			_shield = item
		ItemConstants.CATEGORY.GEM:
			addGem(item)
		ItemConstants.CATEGORY.FISH_SKIN:
			addFishSkin(item)


## LobbyModule._updateItemSet(equipIds)
func updateFromIds(equipIds: Array) -> void:
	clear()
	for itemId in equipIds:
		if itemId:
			addItem(ItemData.create(int(itemId), 1, -1))
