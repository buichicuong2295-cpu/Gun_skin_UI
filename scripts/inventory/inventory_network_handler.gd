## InventoryNetworkHandler — the equip part of src/game/lobby/LobbyModule.js (sendEquipRequest / onEquipResponse,
## ItemEquipRequest / ItemEquipResponse of LobbySendPacket.js / LobbyReceivePacket.js; field order = wire format)
## and LobbyModule.equip / equipFromFittingRoom.
class_name InventoryNetworkHandler
extends RootNetworkHandler

const RETURN_CODE_EQUIP_SUCCESS := 1  # RETURN_CODE.EQUIP_SUCCESS

static var _instance: InventoryNetworkHandler = null


static func getInstance() -> InventoryNetworkHandler:
	if _instance == null:
		_instance = InventoryNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	ItemSet.getMine().resetOnLogin()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	if id == PacketId.PROFILE_INVENTORY_EQUIP:
		onEquipResponse(ItemEquipResponse.new(data))
		return true
	return false


func sendEquipRequest(ids: Array) -> void:
	var request := ItemEquipRequest.new()
	request.ids = ids
	sendPacket(request)


func onEquipResponse(response: ItemEquipResponse) -> void:
	if response.equips.size() > 0 or response.returnCode == RETURN_CODE_EQUIP_SUCCESS:
		ItemSet.getMine().updateFromIds(response.equips)
	if response.returnCode == RETURN_CODE_EQUIP_SUCCESS and is_instance_valid(RoomScene.instance):
		var user_id := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
		RoomModule.getInstance().equipments[user_id] = response.equips.duplicate()
		RoomScene.instance.equipments(user_id, response.equips)
		RoomScene.instance.refresh_event_skin_art()
	var inv := InventoryLayer.getCurrent()
	if inv:
		inv.onEquipResponse(response.returnCode, ItemSet.getMine())


## LobbyModule.equipFromFittingRoom(itemId): put an owned item in my set (sent when the inventory closes)
func equipFromFittingRoom(itemId: int) -> void:
	if ItemSet.getMine().getItemIds().has(itemId):
		return
	var item := ItemsManager.getInstance().getItemInventory(itemId)
	if item == null or ItemsManager.getInstance().getItemConfig(itemId) == null:
		return
	ItemSet.getMine().addItem(item)
	var inv := InventoryLayer.getCurrent()
	if inv:
		inv.equipFromFittingRoom(itemId)
	elif is_instance_valid(InventoryEquipableTabUI.previewInstance):
		# the skin preview has no InventoryLayer: wear it in its fitting room and tell the server now
		InventoryEquipableTabUI.previewInstance.equipFromFittingRoom(itemId)
		sendEquipRequest(ItemSet.getMine().getItemIds())


class ItemEquipRequest extends OutPacket:
	var ids: Array = []

	func getId() -> int:
		return PacketId.PROFILE_INVENTORY_EQUIP

	func writeData() -> void:
		putByte(ids.size())
		for id in ids:
			putInt(int(id))


class ItemEquipResponse extends InPacket:
	var returnCode := 0
	var equips: Array = []  # item ids

	func readData() -> void:
		returnCode = getByte()
		var size := getByte()
		equips = []
		for i in size:
			equips.append(getInt())
