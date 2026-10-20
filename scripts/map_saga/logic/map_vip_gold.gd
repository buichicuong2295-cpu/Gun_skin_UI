## MapVipGold — ported from src/game/map-saga/logic/MapVipGold.js
class_name MapVipGold
extends MapSagaBase

const FT := RoomConstants.FishType


func getMapId() -> int:
	return ROOM_TYPE.VIP_GOLD


func checkAndSendJoinRoomRequest(callback: Callable = Callable()) -> bool:
	if super(callback):
		if callback.is_valid():
			callback.call()
		RoomModule.getInstance().checkAndSendJoinVipRoom(getMapId())
		return true
	showPopupLockFeature()
	return false


func showPopupNotEnoughGold() -> void:
	var minGold := getMinGoldToJoinRoom()
	var message := Localization.text("txt_cannot_join_vip_room") \
		.replace("{1}", MeowUtils.formatNumber(minGold, 13, true)) \
		.replace("{2}", MapSagaUtils.getMapName(getMapId()))
	PopupManager.inform(message, Emoticon.random(Emoticon.GROUP_NEGATIVE), func(): PopupManager.showPopupOutOfGold())


func getHighlightFishType() -> int:
	return FT.LION


func getFishes() -> Array:
	return [
		FT.LION, FT.JACKPOT, FT.DRAGON, FT.FESTIVAL_FISH, FT.THUNDER_CAT, FT.FISH_COC, FT.FISH_CATHANTAI,
		FT.MERMAID_UNICORN, FT.FISH_TIENCAVANG, FT.PIRANHA, FT.FISH_FOX, FT.FISH_GA, FT.SEA_HORSE, FT.HERMIT_CRAB,
		FT.JELLY_FISH, FT.UNICORN_DRAGON, FT.UNICORN_FAIRY, FT.UNICORN_BUTTERFLY, FT.HORSE_MOUNTAIN, FT.HORSE_FIRE,
		FT.HORSE_EARTH, FT.HORSE_PURPLE, FT.HORSE_BROWN, FT.HORSE_GREEN, FT.FISH_CADENLONG, FT.FISH_CACHIM,
		FT.FISH_CABACHTUOC, FT.FISH_CAXANH, FT.FISH_NEMO,
	]


func getUniqueFishes() -> Array:
	return [
		FT.LION, FT.MERMAID_UNICORN, FT.SEA_HORSE, FT.HERMIT_CRAB, FT.JELLY_FISH, FT.UNICORN_DRAGON, FT.UNICORN_FAIRY,
		FT.UNICORN_BUTTERFLY, FT.HORSE_MOUNTAIN, FT.HORSE_FIRE, FT.HORSE_EARTH, FT.HORSE_PURPLE, FT.HORSE_BROWN,
		FT.HORSE_GREEN,
	]
