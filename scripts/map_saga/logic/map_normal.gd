## MapNormal — ported from src/game/map-saga/logic/MapNormal.js
class_name MapNormal
extends MapSagaBase

const FT := RoomConstants.FishType


func getMapId() -> int:
	return ROOM_TYPE.NORMAL


func checkAndSendJoinRoomRequest(callback: Callable = Callable()) -> bool:
	if super(callback):
		if callback.is_valid():
			callback.call()
		RoomModule.getInstance().sendIngameJoinRoom()
		return true
	PopupManager.showPopupOutOfGold()
	return false


func getHighlightFishType() -> int:
	return LobbyModule.getInstance()._data.get("evtFreemodeFishID", FT.NONE)


func getFishes() -> Array:
	return [
		FT.JACKPOT, FT.DRAGON, FT.FESTIVAL_FISH, FT.THUNDER_CAT, FT.FISH_COC, FT.FISH_CATHANTAI, FT.FISH_TIENCAVANG,
		FT.PIRANHA, FT.FISH_FOX, FT.FISH_GA, FT.FISH_CADENPIN, FT.FISH_TIENCAHOCSINH, FT.FISH_TIENCAHONG, FT.FISH_TIENCADO,
		FT.FISH_CADUOI, FT.FISH_CAXANHTENLUA, FT.FISH_STARFISH, FT.FISH_RUA, FT.FISH_CAXANHDAI, FT.FISH_CADENLONG,
		FT.FISH_CACHIM, FT.FISH_CABACHTUOC, FT.FISH_CAXANH, FT.FISH_NEMO,
	]
