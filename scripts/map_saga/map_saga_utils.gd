## MapSagaUtils — ported from src/game/map-saga/MapSagaUtils.js
class_name MapSagaUtils
extends RefCounted

const ROOM_TYPE := RoomConstants.ROOM_TYPE
const FT := RoomConstants.FishType
const CONDITION := MapSagaConstants.CONDITION


static func isDefaultMap(mapId: int) -> bool:
	return mapId == ROOM_TYPE.NORMAL


static func getBossIconic(fishType: int) -> String:
	match fishType:
		FT.FISH_TIENCAVANG: return "iconic_bossTienCaVang.png"
		FT.FISH_CATHANTAI: return "iconic_bossCaThanTai.png"
		FT.FISH_COC: return "iconic_bossCoc.png"
		FT.LION: return "iconic_bossLan.png"
		FT.WHEEL_BOSS: return "iconic_bossGoldenTurtle.png"
		FT.GOLDEN_CARP: return "iconic_BossCaChepVang.png"
		FT.METAL_DRAGON: return "iconic_MetalDragon.png"
		FT.WOOD_DRAGON: return "iconic_WoodDragon.png"
		FT.WATER_DRAGON: return "iconic_WaterDragon.png"
		FT.FIRE_DRAGON: return "iconic_FireDragon.png"
		FT.EARTH_DRAGON: return "iconic_EarthDragon.png"
		FT.PEGASUS_WHITE: return "iconic_pegasus_1.png"
		FT.PEGASUS_SKY: return "iconic_pegasus_2.png"
		FT.PEGASUS_DIVINE: return "iconic_pegasus_3.png"
	return ""


static func getFishKey(fishType: int) -> String:
	return "fish_name_" + str(fishType)


static func getMapName(mapId: int) -> String:
	match mapId:
		ROOM_TYPE.NORMAL: return Localization.text("map_saga_name_1")
		ROOM_TYPE.AQUARIUM: return Localization.text("map_saga_name_4")
		ROOM_TYPE.DRAGON_PALACE: return Localization.text("map_saga_name_5")
		ROOM_TYPE.VIP_GOLD: return Localization.text("map_saga_name_2")
		ROOM_TYPE.VIP_PLATINUM: return Localization.text("map_saga_name_3")
	return ""


static func getMapStory(mapId: int) -> String:
	match mapId:
		ROOM_TYPE.NORMAL: return Localization.text("map_saga_story_1")
		ROOM_TYPE.AQUARIUM: return Localization.text("map_saga_story_4")
		ROOM_TYPE.DRAGON_PALACE: return Localization.text("map_saga_story_5")
		ROOM_TYPE.VIP_GOLD: return Localization.text("map_saga_story_2")
		ROOM_TYPE.VIP_PLATINUM: return Localization.text("map_saga_story_3")
	return ""


static func getRoomTypeByScreenId(screenId: int) -> int:
	var ids: Dictionary = ScreenMgr.SCREEN_ID
	match screenId:
		_ when screenId == ids.ROOM_NORMAL: return ROOM_TYPE.NORMAL
		_ when screenId == ids.ROOM_AQUARIUM: return ROOM_TYPE.AQUARIUM
		_ when screenId == ids.ROOM_DRAGON_PALACE: return ROOM_TYPE.DRAGON_PALACE
		_ when screenId == ids.ROOM_VIP: return ROOM_TYPE.VIP_GOLD
		_ when screenId == ids.ROOM_VIP_ROYAL: return ROOM_TYPE.VIP_PLATINUM
	return ROOM_TYPE.NORMAL


## RoomUtils.getScreenIdByRoomType
static func getScreenIdByRoomType(roomType: int) -> int:
	var ids: Dictionary = ScreenMgr.SCREEN_ID
	match roomType:
		ROOM_TYPE.VIP_GOLD: return ids.ROOM_VIP
		ROOM_TYPE.VIP_PLATINUM: return ids.ROOM_VIP_ROYAL
		ROOM_TYPE.AQUARIUM: return ids.ROOM_AQUARIUM
		ROOM_TYPE.DRAGON_PALACE: return ids.ROOM_DRAGON_PALACE
	return ids.ROOM_NORMAL


static func getQuestIcon(questId: int) -> String:
	match questId:
		CONDITION.CATCH_WEALTH_FISH: return "quest_CatchCaThanTai.png"
		CONDITION.VIP_GOLD_AT_LEAST, CONDITION.VIP_PLATINUM_AT_LEAST: return "quest_MemberShip.png"
		CONDITION.CATCH_DRAGON: return "quest_CatchDragon.png"
		CONDITION.CATCH_BOSS_LION: return "quest_CatchLan.png"
		CONDITION.CATCH_KING_DRAGON: return "quest_CatchLongVuong.png"
		CONDITION.CATCH_FOX: return "quest_CatchFox.png"
		CONDITION.CATCH_PHOENIX: return "quest_CatchPhoenix.png"
	return ""


static func getQuestFishIcon(questId: int) -> String:
	var fishId: int = FT.NONE
	match questId:
		CONDITION.CATCH_WEALTH_FISH: fishId = FT.FISH_CATHANTAI
		CONDITION.CATCH_DRAGON: fishId = FT.DRAGON
		CONDITION.CATCH_BOSS_LION: fishId = FT.LION
		CONDITION.CATCH_KING_DRAGON: fishId = FT.KING_DRAGON
		CONDITION.CATCH_FOX: fishId = FT.FISH_FOX
		CONDITION.CATCH_PHOENIX: fishId = FT.FISH_GA
	return ItemUtils.getIconLuckyStar(fishId)


static func getQuestDescription(_roomType: int, questId: int) -> String:
	match questId:
		CONDITION.CATCH_WEALTH_FISH: return Localization.text("map_saga_quest_3")
		CONDITION.VIP_GOLD_AT_LEAST, CONDITION.VIP_PLATINUM_AT_LEAST: return Localization.text("map_saga_quest_1")
		CONDITION.CATCH_DRAGON: return Localization.text("map_saga_quest_4")
		CONDITION.CATCH_KING_DRAGON: return Localization.text("map_saga_quest_5")
		CONDITION.CATCH_BOSS_LION: return Localization.text("map_saga_quest_6")
		CONDITION.CATCH_FOX: return Localization.text("map_saga_quest_7")
		CONDITION.CATCH_PHOENIX: return Localization.text("map_saga_quest_8")
	return ""


static func getMapIcon(roomType: int) -> String:
	match roomType:
		ROOM_TYPE.NORMAL: return "btn_map_normal.png"
		ROOM_TYPE.AQUARIUM: return "btn_map_aquarium.png"
		ROOM_TYPE.DRAGON_PALACE: return "btn_map_dragon.png"
		ROOM_TYPE.VIP_GOLD: return "btn_map_vip_gold.png"
		ROOM_TYPE.VIP_PLATINUM: return "btn_map_vip_platinum.png"
	return ""


static func isMemberShipCondition(conditionId: int) -> bool:
	return conditionId in [CONDITION.VIP_GOLD_AT_LEAST, CONDITION.VIP_PLATINUM_AT_LEAST]


## NORMAL + enabled maps, NORMAL swapped to the centre index
static func getMapIds() -> Array:
	var ids := [ROOM_TYPE.NORMAL]
	var others := [ROOM_TYPE.AQUARIUM, ROOM_TYPE.DRAGON_PALACE, ROOM_TYPE.VIP_GOLD, ROOM_TYPE.VIP_PLATINUM]
	var module := MapSagaModule.getInstance()
	for id in others:
		var data := module.getMapData(id)
		if data and data.isEnabled():
			ids.append(id)
	var defaultMapIndex := 0
	var centerMapIndex := floori(ids.size() * 0.5)
	var t = ids[defaultMapIndex]
	ids[defaultMapIndex] = ids[centerMapIndex]
	ids[centerMapIndex] = t
	return ids


static func getAllMapIds() -> Array:
	return [ROOM_TYPE.NORMAL, ROOM_TYPE.AQUARIUM, ROOM_TYPE.DRAGON_PALACE, ROOM_TYPE.VIP_GOLD, ROOM_TYPE.VIP_PLATINUM]
