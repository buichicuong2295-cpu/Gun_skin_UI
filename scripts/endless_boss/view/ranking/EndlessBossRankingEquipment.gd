## EndlessBossRankingEquipment — ported from src/game/endless-boss/view/ranking/EndlessBossRankingEquipment.js
## Another player's worn gears (6 slots by type) and gun skin (an EndlessBossSkinTabItem).
class_name EndlessBossRankingEquipment
extends BaseNode

var _userInfo: EndlessBossOtherUserInfo = null
## gear type -> EndlessBossGearItem
var _mapGears := {}
var _itemGunSkin: EndlessBossSkinTabItem = null


static func adoptFrom(placeholder: Control) -> EndlessBossRankingEquipment:
	var e := EndlessBossRankingEquipment.new()
	EventUiUtils.adopt(e, placeholder)
	var G := ProtoEnum.endless_boss.GearType
	var types := [G.GearWeapon, G.GearArmor, G.GearHelmet, G.GearBoots, G.GearRing, G.GearNecklace]
	for i in types.size():
		e._mapGears[types[i]] = EndlessBossGearItem.adoptFrom(e.ui("_gearSlot%d" % (i + 1)))
	return e


func updateUserInfo(userInfo: EndlessBossOtherUserInfo) -> void:
	if not userInfo:
		return
	_userInfo = userInfo
	for g in userInfo.getSelectedGears():
		var type := int(g.type)
		var gear: EndlessBossGearItem = _mapGears.get(type)
		if gear:
			gear.visible = true
			gear.setGearInfo(type, g)
	for skinID in userInfo.getSelectedSkinIDs():
		if ItemsManager.getInstance().checkItemCategory(int(skinID), ItemConstants.CATEGORY.GUN_SKIN):
			_addGunSkin(int(skinID))
			break


func _addGunSkin(skinID: int) -> void:
	if not _itemGunSkin:
		_itemGunSkin = EndlessBossSkinTabItem.new()
		(ui("_nodeCharacter") as Control).add_child(_itemGunSkin)
	var skin := _userInfo.getSkin(skinID)
	if skin:
		_itemGunSkin.setInfo(skin)
