## EndlessBossUtils — ported from src/game/endless-boss/EndlessBossUtils.js
## Play-space maths (Cocos coordinates: origin bottom-left, y up, rotation clockwise from "up"), proto helpers
## (normalize + HMAC of the play packets), gear / stat strings, sorting, small UI helpers.
class_name EndlessBossUtils
extends RefCounted

const EXPECTED_DT := 1.0 / 30
## static vars: the dev tool (EndlessBossHomeCheat) changes them at run time, like the JS
static var PLAY_SCALE := 0.6
static var USE_DEBUG_CIRCLES := false
static var USE_DEBUG_PATH := false
const ICON_TITLE := ["trophy_bronze.png", "trophy_silver.png", "trophy_gold.png", "trophy_plantium.png",
	"trophy_diamond.png", "trophy_master.png"]
const CURRENCIES := [ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY,
	ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME]
const ORBIT_SIZE := Vector2(EndlessBossConfig.EBOrbit.ORBIT_WIDTH, EndlessBossConfig.EBOrbit.ORBIT_HEIGHT)


## cc.visibleRect size (the play layer fills the screen)
static func visibleSize() -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_visible_rect().size if tree else Vector2(640, 1136)


# ──────────────────────── Positions / directions (Cocos space) ────────────────────────

static func getLogicPos(screenPos) -> Vector2:
	if screenPos == null:
		return Vector2.ZERO
	return screenPos * (ORBIT_SIZE / visibleSize())


static func getScreenPos(logicPos) -> Vector2:
	if logicPos == null:
		return Vector2.ZERO
	return logicPos * (visibleSize() / ORBIT_SIZE)


## endless_boss.Position, endless_boss.SceneInfo
static func getScreenPosFromProtoPosition(protoPosition: Dictionary, protoSceneInfo) -> Vector2:
	var vs := visibleSize()
	var sx: float = vs.x / protoSceneInfo.sceneWidth if protoSceneInfo else 1.0
	var sy: float = vs.y / protoSceneInfo.sceneHeight if protoSceneInfo else 1.0
	return Vector2(float(protoPosition.get("x", 0)) * sx, float(protoPosition.get("y", 0)) * sy)


static func getProtoPositionFromScreenPos(screenPos: Vector2, rotation: float = 0) -> Dictionary:
	return {x = screenPos.x, y = screenPos.y, rotation = rotation}


## rotation (degrees, clockwise from up) from A to B
static func getRotationFromTo(posA: Vector2, posB: Vector2) -> float:
	return 90 - rad_to_deg(atan2(posB.y - posA.y, posB.x - posA.x))


static func getRotationByDirection(direction: Vector2) -> float:
	return 90 - rad_to_deg(atan2(direction.y, direction.x))


static func getDirectionByRotation(rotation: float) -> Vector2:
	var r := deg_to_rad(90 - rotation)
	return Vector2(cos(r), sin(r)).normalized()


static func getLogicDirection(screenDirection: Vector2) -> Vector2:
	return (screenDirection * (ORBIT_SIZE / visibleSize())).normalized()


static func getScreenDirection(logicDirection: Vector2) -> Vector2:
	return (logicDirection * (visibleSize() / ORBIT_SIZE)).normalized()


static func getDirectionByProtoPosition(protoPosition: Dictionary, protoSceneInfo: Dictionary) -> Vector2:
	var direction := getDirectionByRotation(float(protoPosition.get("rotation", 0)))
	var vs := visibleSize()
	return (direction * Vector2(protoSceneInfo.sceneWidth / vs.x, protoSceneInfo.sceneHeight / vs.y)).normalized()


## offset rotated clockwise by `rotation` degrees around center
static func getPosWithOffset(center: Vector2, offsetPos: Vector2, rotation: float, scale: float = 1) -> Vector2:
	var r := deg_to_rad(rotation)
	var c := cos(r)
	var s := sin(r)
	return Vector2(center.x + offsetPos.x * scale * c + offsetPos.y * scale * s,
		center.y - offsetPos.x * scale * s + offsetPos.y * scale * c)


static func isActorPlayer(type: int) -> bool:
	return type == ProtoEnum.endless_boss.ActorType.ActorPlayer


# ──────────────────────── Proto ────────────────────────

## proto3 drops 0 / false / "" (and messages left empty): the bytes we HMAC must be the ones the server decodes
static func normalizeProto(obj):
	if obj is Array:
		for i in obj.size():
			obj[i] = normalizeProto(obj[i])
		return obj
	if not obj is Dictionary:
		return obj
	for key in (obj as Dictionary).keys():
		var val = obj[key]
		if (val is int or val is float) and val == 0 or val is bool and not val or val is String and val == "":
			obj.erase(key)
			continue
		val = normalizeProto(val)
		if val is Dictionary and (val as Dictionary).is_empty():
			obj.erase(key)
			continue
		obj[key] = val
	return obj


## HMAC-SHA256(bytes, hex key) as lowercase hex (validated by the server)
static func getHmac(byteArray: PackedByteArray, secretKey: String) -> String:
	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, secretKey.hex_decode())
	ctx.update(byteArray)
	return ctx.finish().hex_encode()


# ──────────────────────── Gears / stats ────────────────────────

static func getSimilarGearKey(gear) -> String:
	if not gear:
		return ""
	return getGearAndRarityTypeKey(gear.getType(), gear.getRarityType())


static func getGearAndRarityTypeKey(gearType: int, rarityType: int) -> String:
	return "%d_%d" % [gearType, rarityType]


static func isSimilarGear(gear1, gear2) -> bool:
	if not gear1 or not gear2:
		return false
	return gear1.getType() == gear2.getType() and gear1.getRarityType() == gear2.getRarityType()


## {gearConfig, rarityConfig} of a gear item id (idStart + rarity - 1), or null
static func getGearAndRarityConfig(itemID: int):
	var rarities := EndlessBossConfig.EBRarity.RARITIES
	var lastRarityType: int = rarities[-1].type
	for gear in EndlessBossConfig.EBGear.GEARS:
		var idStart: int = gear.idStart
		if idStart <= itemID and itemID <= idStart + lastRarityType - 1:
			var rarityConfig = EndlessBossConfig.EBRarity.getConfig(itemID - idStart + 1)
			if rarityConfig == null:
				return null
			return {gearConfig = gear, rarityConfig = rarityConfig}
	return null


static func isGearID(itemID: int) -> bool:
	return getGearAndRarityConfig(itemID) != null


static func getGearWithRarityName(gearID: int) -> String:
	var c = getGearAndRarityConfig(gearID)
	if c == null:
		return ""
	return Localization.text(c.gearConfig.txtName) + " (" + Localization.text(c.rarityConfig.txtName) + ")"


## BuffInfo[] in the stat display order
static func sortBuffs(buffs) -> void:
	if buffs == null or not buffs is Array:
		return
	(buffs as Array).sort_custom(func(a, b):
		return EndlessBossConfig.EBStat.getConfigIdx(a.type) < EndlessBossConfig.EBStat.getConfigIdx(b.type))


static func getStrStatValue(type: int, value: float, isPlus: bool) -> String:
	var percentValue := snappedf(value * 100, 0.01)
	# number stats (Attack, HP...) of the Option B gears can be .5 (e.g. +2.5 Attack / level); the fight rounds them
	# (Math.round, Buffs.getBuffValueInt) so the display rounds too
	var strValue := MeowUtils.formatNumber(floorf(value + 0.5), 13, true)
	var strPercentValue := MeowUtils.formatNumber(percentValue, 13, true)
	var B := ProtoEnum.endless_boss.BuffType
	var s := ""
	match type:
		B.BuffCritChance, B.BuffCritDamage, B.BuffDamageReduction:
			if isPlus:
				s += "+"
			s += strPercentValue + "%"
		B.BuffPercentAttack, B.BuffAttackSpeed, B.BuffMovementSpeed:
			s += "+" + strPercentValue + "%"
		B.BuffHeal:
			s += strPercentValue + "%"
		_:
			if isPlus:
				s += "+"
			s += strValue
	return s


## item attribute type -> buff type (or -1)
static func convertAttributeToBuffType(attributeType: int) -> int:
	var config = EndlessBossConfig.EBStat.getConfigByAttributeType(attributeType)
	return config.type if config != null else -1


static func getStrStatDescriptionByAttributeType(attributeType: int, value: float, isPlus: bool) -> String:
	var buffType := convertAttributeToBuffType(attributeType)
	if buffType <= 0:
		return ""
	var config = EndlessBossConfig.EBStat.getConfig(buffType)
	if config == null:
		return ""
	var strValue := getStrStatValue(buffType, value, isPlus)
	strValue = strValue + " " + Localization.text("txt_" + config.name) + " (" + Localization.text("txt_endless_boss") + ")"
	return strValue.replace(" %", "")


## RichTextUtils.image(path, scale)
static func richImage(path: String, scale: float = 1) -> String:
	return "<image = %s>%s</image>" % [path, str(scale)]


## one "up to" line per stat (HtmlText markup)
static func getStrStatMaxBuffs(stats: Array, highlightColor: String, withName: bool = true) -> String:
	var desc := ""
	for stat in stats:
		var config = EndlessBossConfig.EBStat.getConfig(stat.type)
		if config == null:
			continue
		if desc != "":
			desc += "\n"
		var s := Localization.text("txt_stat_up_to")
		s = s.replace("@color@", highlightColor)
		s = s.replace("{statName}", richImage(config.img, 0.7) + ((" " + Localization.text("txt_" + config.name)) if withName else ""))
		s = s.replace("{statValue}", getStrStatValue(stat.type, stat.value, true))
		desc += HtmlText.richTextStrToHtmlStr(s)
	return desc


static func getStrStatBuffsHint(stats: Array, maxStats, highlightColor: String) -> String:
	var desc := ""
	for stat in stats:
		var maxStat = null
		if maxStats:
			for m in maxStats:
				if m.type == stat.type:
					maxStat = m
					break
		var config = EndlessBossConfig.EBStat.getConfig(stat.type)
		if config == null:
			continue
		if desc != "":
			desc += "\n"
		var s := Localization.text("txt_stat_hint_value_with_max" if maxStat != null else "txt_stat_hint_value")
		s = s.replace("@color@", highlightColor)
		s = s.replace("{statName}", richImage(config.img, 0.7))
		s = s.replace("{statValue}", getStrStatValue(stat.type, stat.value, true))
		if maxStat != null:
			s = s.replace("{statMaxValue}", getStrStatValue(maxStat.type, maxStat.value, true))
		desc += HtmlText.richTextStrToHtmlStr(s)
	return desc


static func getStrLevelHint(level: int, maxLevel: int, highlightColor: String) -> String:
	var withMax := maxLevel >= level
	var s := Localization.text("txt_stat_hint_value_with_max" if withMax else "txt_stat_hint_value")
	s = s.replace("@color@", highlightColor)
	s = s.replace("{statName}", "Lv")
	s = s.replace("{statValue}", MeowUtils.formatNumber(level, 13))
	if withMax:
		s = s.replace("{statMaxValue}", MeowUtils.formatNumber(maxLevel, 13))
	return HtmlText.richTextStrToHtmlStr(s)


static func isCurrency(itemID: int) -> bool:
	return itemID in CURRENCIES


static func isEndlessBossItem(itemID: int) -> bool:
	return isCurrency(itemID) or isGearID(itemID)


static func isSkin(itemID: int) -> bool:
	var config := ItemsManager.getInstance().getItemConfig(itemID)
	if not config:
		return false
	var C := ItemConstants.CATEGORY
	return config.getCategory() in [C.GUN_SKIN, C.WING, C.TRAIL, C.HUD, C.GEM]


## rarity (high first), type, level (high first)
static func sortGearsDataByRarity(gearsData: Array) -> void:
	gearsData.sort_custom(func(a, b):
		if a.getRarityType() != b.getRarityType():
			return a.getRarityType() > b.getRarityType()
		if a.getType() != b.getType():
			return a.getType() < b.getType()
		return a.getLevel() > b.getLevel())


## type, rarity (high first), level (high first)
static func sortGearsDataByType(gearsData: Array) -> void:
	gearsData.sort_custom(func(a, b):
		if a.getType() != b.getType():
			return a.getType() < b.getType()
		if a.getRarityType() != b.getRarityType():
			return a.getRarityType() > b.getRarityType()
		return a.getLevel() > b.getLevel())


static func createPearlAsItemArray(pearl: float) -> Array:
	if pearl > 0:
		return [ItemGiftData.create(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, pearl)]
	return []


static func getPearlImgPath() -> String: return "icon_endless_boss_pearl.png"
static func getFlameImgPath() -> String: return "icon_endless_boss_flame.png"
static func getEnergyImgPath() -> String: return "icon_endless_boss_energy.png"


## LOG_CONSTANTS.EndlessBoss.ViewUI
## TODO(GĐ6): SystemModule.sendClientLogRequest / LogUtils.sendBIToolLogObj
static func sendLogViewUI(_name: String) -> void:
	pass


static func getPlayElementsScale() -> float: return PLAY_SCALE
static func getUseDebugCircles() -> bool: return USE_DEBUG_CIRCLES
static func getUseDebugPath() -> bool: return USE_DEBUG_PATH


static func getChestName(id: int) -> String:
	return Localization.text(EndlessBossConfig.EBChest.getConfig(id).txtName)


static func getImgTokenRanking(type: int) -> String:
	if type == ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership:
		return "endless-boss-play/icon_ranking_score.png"
	return "endless-boss-play/icon_ranking_power_score.png"


static func getImgIconRanking(type: int) -> String:
	if type == ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership:
		return "endless-boss-lobby/icon_ranking_membership.png"
	return "endless-boss-lobby/icon_ranking_power.png"


static func getImgIconTitleRanking(group: int) -> String:
	return ICON_TITLE[group % ICON_TITLE.size()]


static func getTipsRanking(type: int) -> String:
	if type == ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership:
		return Localization.text("txt_endless_boss_tips")
	return Localization.text("txt_endless_boss_ranking_tips")


static func getTitleRanking(type: int) -> String:
	if type == ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership:
		return Localization.text("txt_endless_boss_ranking_membership")
	return Localization.text("txt_endless_boss_ranking_power")


static func getFullTitleRanking(type: int, group: int) -> String:
	if type == ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership:
		var s := Localization.text("name_feature_ranking")
		if group > 0:
			s += " " + Localization.text("txt_member_ship_card_" + str(group))
		return s
	return Localization.text("txt_endless_boss_title_" + str(group))


# ──────────────────────── Items (ItemsManager / ItemConstants helpers the GD port lacks) ────────────────────────

## ItemConstants.getCategoryByServerItemType
static func getCategoryByServerItemType(serverItemType: int) -> String:
	var T := ProtoEnum.common.ItemType
	var C := ItemConstants.CATEGORY
	match serverItemType:
		T.ItemTypeHud: return C.HUD
		T.ItemTypeWing: return C.WING
		T.ItemTypeTail: return C.TRAIL
		T.ItemTypeGunSkin: return C.GUN_SKIN
		T.ItemTypeGem: return C.GEM
		T.ItemTypeFishSkin: return C.FISH_SKIN
		T.ItemTypeLakeSkin: return C.BACKGROUND_FREEMODE_SKIN
		T.ItemTypeGuildMedal: return C.GUILD_MEDAL
		T.ItemTypeBlindBox: return C.BB_GUN
	return ""


## ItemsManager.getItemsInventoryByServerItemType
static func getItemsInventoryByServerItemType(serverItemType: int) -> Array:
	var im := ItemsManager.getInstance()
	if serverItemType == ProtoEnum.common.ItemType.ItemTypeBlindBox:
		return im.getItemsInventoryByCategory(ItemConstants.CATEGORY.BB_GUN, true) \
			+ im.getItemsInventoryByCategory(ItemConstants.CATEGORY.BB_WINGS, true)
	return im.getItemsInventoryByCategory(getCategoryByServerItemType(serverItemType), true)


## UserInfo.getRebornEndlessBossAttackBuff (kept in my user info by the reborn handler)
static func getRebornEndlessBossAttackBuff() -> float:
	return float(LobbyModule.getInstance().getMyUserInfo().get("rebornEndlessBossAttackBuff", 0))


## ItemConfigData.isEternal (the GD config keeps the attributes as [{type, value}])
static func isEternalConfig(config: ItemConfigData) -> bool:
	if not config:
		return false
	for a in config.getAttributes():
		if a.type == ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM:
			return true
	return false


## ItemConfigData.isBlindBoxPiece
static func isBlindBoxPieceConfig(config: ItemConfigData) -> bool:
	return config != null and config.getCategory() == ItemConstants.CATEGORY.BB_GUN_PIECE


## ItemSet.removeItem (by category; the GD ItemSet has no removeItem)
static func removeFromItemSet(itemSet: ItemSet, itemId: int) -> void:
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	if not config:
		return
	match config.getCategory():
		ItemConstants.CATEGORY.GUN_SKIN: itemSet.setGunSkin(null)
		ItemConstants.CATEGORY.WING: itemSet.setWing(null)
		ItemConstants.CATEGORY.HUD: itemSet.setHUD(null)
		ItemConstants.CATEGORY.TRAIL: itemSet.setTrail(null)
		ItemConstants.CATEGORY.SHIELD: itemSet.setShield(null)


## the shared "Màn X": "{loop}-{map}" (2 digits each) inside the ascension, else the scenario id
static func formatDisplayScenario(scenarioID: int, ascensionLoop: int, ascensionMap: int) -> String:
	if ascensionLoop > 0:
		return str(ascensionLoop).pad_zeros(2) + "-" + str(ascensionMap).pad_zeros(2)
	return str(scenarioID)
