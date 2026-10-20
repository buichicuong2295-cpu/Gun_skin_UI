## BroadcastNetworkManager — ported from src/game/broadcast/network/BroadcastNetworkManager.js
## (+ BroadcastResponse.js / BroadcastDelegate.js). BROADCAST: big catches of other players, queued in BroadcastManager.
class_name BroadcastNetworkManager
extends RootNetworkHandler

static var _instance: BroadcastNetworkManager = null


static func getInstance() -> BroadcastNetworkManager:
	if _instance == null:
		_instance = BroadcastNetworkManager.new()
	return _instance


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.BROADCAST:
			onBroadcastResponse(BroadcastResponse.new(data))
			return true
	return false


func onBroadcastResponse(response: BroadcastResponse) -> void:
	callDelegates(&"onBroadcastResponse", response)
	for b in response.broadcasts:
		BroadcastManager.getInstance().addBroadcast(b)
	BroadcastManager.getInstance().setInterval(response.interval)


class BroadcastResponse extends InPacket:
	var broadcasts: Array = []
	var interval := 0

	func readData() -> void:
		var count := getInt()
		interval = getInt()
		var n := getShort()
		broadcasts = []
		for i in n:
			var action := getByte()
			if action == BroadcastData.TYPE.FISH:
				var playerName := getString()
				var fishType := getInt()
				var roomType := getInt()
				var reward := getLong()
				for j in count:
					var b := BroadcastData.new()
					b.initTypeFish(playerName, fishType, reward, roomType)
					broadcasts.append(b)
