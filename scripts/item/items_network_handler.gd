## ItemsNetworkHandler — src/game/item/network/ItemsNetworkHandler.js, the item attributes part: ITEMS_ACTION_CONSTANT
## (sent by the server after login) gives every item its attributes (type -> value: attack speed, super mode item
## cost, gold bonus ...), read by ItemsManager.getItemsBuffWithAttributeType; the skins with a secret skin are listed.
## Not here: blind box (BLIND_BOX_*), auto shoot (ITEMS_AUTO_SHOOT_*: dead in the JS client).
class_name ItemsNetworkHandler
extends RootNetworkHandler

static var _inst: ItemsNetworkHandler = null


static func getInstance() -> ItemsNetworkHandler:
	if _inst == null:
		_inst = ItemsNetworkHandler.new()
	return _inst


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	if id == PacketId.ITEMS_ACTION_CONSTANT:
		onItemsActionConstantResponse(ItemsAttributesConstantResponse.new(data))
		return true
	return false


func onItemsActionConstantResponse(r: ItemsAttributesConstantResponse) -> void:
	ItemsManager.getInstance().setSkinHasSecretIds(r.skinHasSecret)


## ItemsAttributesConstantResponse: short count, then per item: int id, byte n, n x (int type, double value);
## the attributes go straight into the item configs
class ItemsAttributesConstantResponse extends InPacket:
	var skinHasSecret: Array = []
	var nItem := 0

	func readData() -> void:
		nItem = getShort()
		var im := ItemsManager.getInstance()
		for i in nItem:
			var itemId := getInt()
			var config := im.getItemConfig(itemId)
			var nAction := getByte()
			if config:
				config.clearAttributes()
			for j in nAction:
				var type := getInt()
				var value := getDouble()
				if config:
					config.addAttribute(type, value)
			if config and config.hasSecretSkin():
				skinHasSecret.append(itemId)
