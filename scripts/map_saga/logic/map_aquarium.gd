## MapAquarium — ported from src/game/map-saga/logic/MapAquarium.js
class_name MapAquarium
extends MapSagaBase

const FT := RoomConstants.FishType


func getMapId() -> int:
	return ROOM_TYPE.AQUARIUM


func checkAndSendJoinRoomRequest(callback: Callable = Callable()) -> bool:
	if super(callback):
		if callback.is_valid():
			callback.call()
		RoomModule.getInstance().sendIngameJoinExtendRoom(getMapId())
		return true
	showPopupLockFeature()
	return false


func getHighlightFishType() -> int:
	return FT.GOLDEN_CARP


func getFishes() -> Array:
	return [
		FT.JACKPOT, FT.THUNDER_CAT, FT.DRAGON, FT.OCTOPUS_MERMAID, FT.GOLDEN_CARP, FT.ELECTRIC_EEL, FT.FISH_GA,
		FT.FISH_FOX, FT.FISH_COC, FT.FISH_TIENCAVANG, FT.FESTIVAL_FISH, FT.BUSINESS_MERMAID, FT.SHARK_MERMAID,
		FT.SAILOR_MERMAID, FT.SEA_DOG, FT.FISH_CADUOI, FT.FISH_CAXANHTENLUA, FT.FISH_STARFISH, FT.FISH_RUA,
		FT.FISH_CAXANHDAI, FT.SWORDFISH, FT.FISH_CACHIM, FT.KOI_FISH, FT.GOLDFISH, FT.GUPPY,
	]


func getUniqueFishes() -> Array:
	return [
		FT.OCTOPUS_MERMAID, FT.GOLDEN_CARP, FT.ELECTRIC_EEL, FT.BUSINESS_MERMAID, FT.SHARK_MERMAID, FT.SAILOR_MERMAID,
		FT.SEA_DOG, FT.SWORDFISH, FT.KOI_FISH, FT.GOLDFISH, FT.GUPPY,
	]


func getFishIcon(fishType: int) -> Variant:
	match fishType:
		FT.FISH_CACHIM:
			return {"icon": "cachim_1_icon.png", "nameKey": "fish_name_4_1"}
		FT.FISH_CAXANHDAI:
			return {"icon": "caxanhdai_1_icon.png", "nameKey": "fish_name_6_1"}
		FT.FISH_RUA:
			return {"icon": "rua_2_icon.png", "nameKey": "fish_name_7_2"}
		FT.FISH_STARFISH:
			return {"icon": "saobien_1_icon.png", "nameKey": "fish_name_8_1"}
		FT.FISH_CAXANHTENLUA:
			return {"icon": "caxanhtenlua_1_icon.png", "nameKey": "fish_name_9_1"}
		FT.FISH_CADUOI:
			return {"icon": "caduoi_1_icon.png", "nameKey": "fish_name_10_1"}
	return null
