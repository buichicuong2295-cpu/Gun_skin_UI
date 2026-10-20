## MapSagaNetworkHandler — ported from src/game/map-saga/network/MapSagaNetworkHandler.js
## (+ MapSagaNetworkProtocol.js as inner classes; field order is the wire format)
class_name MapSagaNetworkHandler
extends RootNetworkHandler

static var _instance: MapSagaNetworkHandler = null


static func getInstance() -> MapSagaNetworkHandler:
	if _instance == null:
		_instance = MapSagaNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	MapSagaModule.getInstance().reset()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.MAP_SAGA_INFO:
			onMapSagaInfoResponse(MapSagaInfoResponse.new(data))
			return true
		PacketId.MAP_SAGA_UNLOCK_CONDITION:
			onMapSagaUnlockConditionResponse(MapSagaUnlockConditionResponse.new(data))
			return true
		PacketId.MAP_SAGA_MAP_FISH:
			onMapSagaMapFishInfoResponse(MapSagaMapFishInfoResponse.new(data))
			return true
	return false


# ──────────────────────── Requests ────────────────────────

func sendMapSagaInfoRequest() -> void:
	sendPacketId(PacketId.MAP_SAGA_INFO)


func sendMapSagaUnlockConditionRequest(roomType: int, condition: int) -> void:
	var request := MapSagaUnlockConditionRequest.new()
	request.roomType = roomType
	request.condition = condition
	sendPacket(request)


# ──────────────────────── Responses ────────────────────────

func onMapSagaInfoResponse(_response: MapSagaInfoResponse) -> void:
	var module := MapSagaModule.getInstance()
	var unlockIds := []
	for id in module.getLockMapIds():
		var mapData := module.getMapData(id)
		if mapData and mapData.isUnlocked():
			unlockIds.append(id)
	module.saveUnlockIds(unlockIds)
	if unlockIds.size() > 0:
		module.checkAndShowPopupUnlock()
	module.saveLockMapIds()
	FishConfigManager.getInstance().filterConfig()


func onMapSagaUnlockConditionResponse(response: MapSagaUnlockConditionResponse) -> void:
	if response.result == 1:
		var mapData := MapSagaModule.getInstance().getMapData(response.roomType)
		if mapData:
			mapData.unlockCondition(response.condition)
		sendMapSagaInfoRequest()
		EventBus.dispatchCustomEvent(MapSagaConstants.EVENT_NAME.UNLOCK_CONDITION, response)
		# TODO(GĐ2): LobbyModule.sendUpdateProfileUserInfo()
	else:
		PopupManager.showPopupSomethingWentWrong(response.result)


func onMapSagaMapFishInfoResponse(response: MapSagaMapFishInfoResponse) -> void:
	MapSagaModule.getInstance().setMapFishes(response.mapQuestFishes)
	MapSagaModule.getInstance().setMapUniqueFishes(response.mapUniqueFishes)


# ──────────────────────── Packets (MapSagaNetworkProtocol.js) ────────────────────────

class MapSagaUnlockConditionRequest extends OutPacket:
	var roomType: int = RoomConstants.ROOM_TYPE.NONE
	var condition: int = MapSagaConstants.CONDITION.NONE

	func getId() -> int:
		return PacketId.MAP_SAGA_UNLOCK_CONDITION

	func writeData() -> void:
		putInt(roomType)
		putInt(condition)


## Reads straight into MapSagaModule like the JS response
class MapSagaInfoResponse extends InPacket:
	var nMap := 0

	func readData() -> void:
		var module := MapSagaModule.getInstance()
		module.activeMap(getInt())
		nMap = getByte()
		for i in nMap:
			var mapId := getInt()
			var mapData := module.getMapData(mapId)
			var mapConditions := getMapConditions()
			var mapInfo = getMapInfo(mapId)
			if mapData:
				mapData.setInfo(mapInfo)
				mapData.setConditions(mapConditions["conditions"])
				mapData.setRoomType(mapConditions["roomType"])

	func getMapConditions() -> Dictionary:
		var roomType: int = MapSagaConstants.ROOM_TYPE.NORMAL
		var conditions := []
		var nCondition := getByte()
		for i in nCondition:
			var condition := MapSagaCondition.new()
			var currencyUnlock := MapSagaCondition.UnlockCurrency.new()
			condition.setCondition(getByte())
			condition.setCurrentValue(getDouble())
			condition.setUnlockValue(getDouble())
			currencyUnlock.currency = getInt()
			currencyUnlock.price = getDouble()
			condition.setUnlockCurrency(currencyUnlock)
			if MapSagaUtils.isMemberShipCondition(condition.getCondition()):
				roomType = MapSagaConstants.ROOM_TYPE.MEMBER_SHIP
			else:
				conditions.append(condition)
		return {"conditions": conditions, "roomType": roomType}

	func getMapInfo(mapId: int) -> Variant:
		if mapId == RoomConstants.ROOM_TYPE.DRAGON_PALACE:
			var nFish := getByte()
			var fishes := []
			for i in nFish:
				var id := getInt()
				fishes.append({"id": id, "value": getInt()})
			return fishes
		return null


class MapSagaUnlockConditionResponse extends InPacket:
	var result := 0
	var roomType: int = RoomConstants.ROOM_TYPE.NONE
	var condition: int = MapSagaConstants.CONDITION.NONE

	func readData() -> void:
		result = getByte()
		roomType = getInt()
		condition = getInt()


class MapSagaMapFishInfoResponse extends InPacket:
	var mapQuestFishes := {}
	var mapUniqueFishes := {}

	func readData() -> void:
		readMapFish(mapQuestFishes)
		readMapFish(mapUniqueFishes)

	func readMapFish(map: Dictionary) -> void:
		var nFish := getByte()
		for i in nFish:
			var fishes := []
			var fishId := getInt()
			var nFishMap := getByte()
			for k in nFishMap:
				fishes.append(getInt())
			fishes.sort_custom(func(a, b): return a > b)
			map[fishId] = fishes
