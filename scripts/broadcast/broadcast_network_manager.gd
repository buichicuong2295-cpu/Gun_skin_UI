## BroadcastNetworkManager — ported from src/game/broadcast/network/BroadcastNetworkManager.js
## (+ BroadcastResponse.js / BroadcastDelegate.js). Big catches of other players, queued in BroadcastManager:
##   BROADCAST (1021, ByteBuffer): only sent to clients < 334, no membership
##   INGAME_BROADCAST (1053, proto ingame.ResponseIngameBroadcast): clients >= 334, carries membershipLevel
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
		ProtoCmd.INGAME_BROADCAST:
			onBroadcastResponse(BroadcastResponse.fromProto(
				Proto.decode("ingame.ResponseIngameBroadcast", InPacket.new(data).getFlatBuffer())))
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

	## BroadcastResponse.fromProto(proto): the INGAME_BROADCAST packet. The server only sends action FISH now,
	## other actions are skipped.
	static func fromProto(proto: Dictionary) -> BroadcastResponse:
		var response := BroadcastResponse.new()  # no data: readData is skipped
		response.interval = int(proto.get("broadcastInterval", 0))
		response.broadcasts = []
		for info in proto.get("broadcasts", []):
			if int(info.get("action", 0)) != BroadcastData.TYPE.FISH:
				continue
			response.pushFish(int(proto.get("broadcastCount", 0)), str(info.get("user", "")), int(info.get("fishId", 0)),
				float(info.get("reward", 0)), int(info.get("roomType", 0)), int(info.get("membershipLevel", 0)))
		return response

	## the 1021 ByteBuffer packet: no membership; an action other than FISH is only its action byte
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
				pushFish(count, playerName, fishType, reward, roomType, 0)

	## each fish broadcast is pushed `count` times (server FREEMODE_BROADCAST_COUNT)
	func pushFish(count: int, playerName: String, fishType: int, reward: float, roomType: int, membershipId: int) -> void:
		for j in count:
			var b := BroadcastData.new()
			b.initTypeFish(playerName, fishType, reward, roomType, membershipId)
			broadcasts.append(b)
