## ReplaceItemsManager — ported from src/game/replaceItems/replaceItemsManager.js (+ network/replaceItemsNetworkHandler.js
## as inner class Network)
## Items the server converted (PROPHECY_CONVERT_BUFF: old buffs -> new ones) wait for the lobby popup
## (ReplaceItemsPopup, in the first-enter queue; seen = the server is told). Gun skins exchanged / upgraded
## (EXCHANGE_SKIN, asked at login) show ExchangeSkinPopup (on the first lobby enter: after the lobby popups).
class_name ReplaceItemsManager
extends RefCounted

static var _instance: ReplaceItemsManager = null

var _network: Network = null
var _itemsRemoved: Array = []  # RewardItemData
var _itemsReceived: Array = []
var _pendingExchange = null  # the ExchangeSkin response waiting for the lobby


static func getInstance() -> ReplaceItemsManager:
	if _instance == null:
		_instance = ReplaceItemsManager.new()
	return _instance


func getNetwork() -> Network:
	if _network == null:
		_network = Network.new()
	return _network


func canPopup() -> bool:
	return _itemsRemoved.size() > 0 or _itemsReceived.size() > 0


func getItemsRemoved() -> Array: return _itemsRemoved
func getItemsReceived() -> Array: return _itemsReceived


func clearData() -> void:
	_itemsRemoved = []
	_itemsReceived = []


func clearLogin() -> void:
	clearData()
	_pendingExchange = null


## the popup was seen: the server forgets the conversion
func finishedPopup() -> void:
	getNetwork().sendProtobuf(ProtoCmd.PROPHECY_CONVERT_BUFF)
	clearData()


func requestExchangeSkinInfo() -> void:
	getNetwork().sendProtobuf(ProtoCmd.EXCHANGE_SKIN)


## ItemUtils.mergeItems: one entry per item id, amounts added
static func mergeItems(items: Array) -> Array:
	var byId := {}
	var order := []
	for it in items:
		var id: int = it.getID()
		if byId.has(id):
			byId[id].setAmount(byId[id].getAmount() + it.getAmount())
		else:
			byId[id] = RewardItemData.createWithData(id, it.getAmount())
			order.append(id)
	return order.map(func(id): return byId[id])


func onReplaceItemsInfoResponse(r: Dictionary) -> void:
	clearData()
	for c in r.get("convertInfos", []):
		_itemsRemoved.append(RewardItemData.createFromProtoObject(c.get("fromItem", {})))
		_itemsReceived.append(RewardItemData.createFromProtoObject(c.get("toItem", {})))
	_itemsRemoved = mergeItems(_itemsRemoved)
	_itemsReceived = mergeItems(_itemsReceived)


## onExchangeSkin: the gun skins upgraded / exchanged and the rewards; before the first lobby enter it waits for it
func onExchangeSkin(r: Dictionary) -> void:
	var upgrades: Array = r.get("upgrades", [])
	var exchanges: Array = r.get("exchanges", [])
	if upgrades.is_empty() and exchanges.is_empty():
		return
	if int(LobbyModule.getInstance().getData().get("timesEnterMenu", 0)) <= 0:
		_pendingExchange = r  # LobbyModule.addLazyFunc: shown by the lobby (showPendingExchange)
		return
	ExchangeSkinPopup.showPopup(upgrades, exchanges, r.get("rewards", []))


## the lobby, after its first-enter popups (LobbyModule.runListLazyFunc)
func showPendingExchange() -> void:
	if _pendingExchange == null:
		return
	var r = _pendingExchange
	_pendingExchange = null
	ExchangeSkinPopup.showPopup(r.get("upgrades", []), r.get("exchanges", []), r.get("rewards", []))


class Network extends RootNetworkHandler:
	func onDisconnect() -> void:
		ReplaceItemsManager.getInstance().clearLogin()

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.PROPHECY_CONVERT_BUFF:
				ReplaceItemsManager.getInstance().onReplaceItemsInfoResponse(
					Proto.decode("prophecy.ResponseConvertBuff", InPacket.new(data).getFlatBuffer()))
				return true
			ProtoCmd.EXCHANGE_SKIN:
				ReplaceItemsManager.getInstance().onExchangeSkin(
					Proto.decode("exchange_skin.ResponseInfo", InPacket.new(data).getFlatBuffer()))
				return true
		return false
