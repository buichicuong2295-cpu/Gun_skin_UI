## LevelInfoNetworkHandler — LobbyModule.reqLevelInfo / onLevelInfoResponse (src/game/lobby/LobbyModule.js)
## + CmdLobbyReqLevelInfo (LobbySendPacket.js) and LevelInfoResponse (LobbyReceivePacket.js). Fills LevelInfo.
class_name LevelInfoNetworkHandler
extends RootNetworkHandler

static var _instance: LevelInfoNetworkHandler = null


static func getInstance() -> LevelInfoNetworkHandler:
	if _instance == null:
		_instance = LevelInfoNetworkHandler.new()
	return _instance


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.LEVEL_INFO:
			LevelInfo.getInstance().setListLevelData(LevelInfoResponse.new(data).levelList)
			return true
	return false


## LobbyModule.reqLevelInfo(from, to): from = my level, to = from + 1 by default
func reqLevelInfo(from: int = -1, to: int = -1) -> void:
	if from < 0:
		from = int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))
	if to < 0:
		to = from + 1
	var cmd := CmdLobbyReqLevelInfo.new()
	cmd.from = from
	cmd.to = to
	sendPacket(cmd)


class CmdLobbyReqLevelInfo extends OutPacket:
	var from := 0
	var to := 0

	func getId() -> int:
		return PacketId.LEVEL_INFO

	func writeData() -> void:
		putInt(from)
		putInt(to)


class LevelInfoResponse extends InPacket:
	var levelList: Array = []

	func readData() -> void:
		var n := getShort()
		levelList = []
		for i in n:
			var level := getInt()
			levelList.append({"level": level, "exp": getDouble()})
