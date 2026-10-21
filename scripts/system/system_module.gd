## SystemModule — ported subset of src/game/system/SystemModule.js (+ GameFunction.js)
## POC scope: SYSTEM_GAME_FUNCS. GAME_FUNCTION flags come from the server after login.
class_name SystemModule
extends RootNetworkHandler

static var _inst: SystemModule = null

## GAME_FUNCTION (GameFunction.js) — key -> bool, filled by onGameFunctionsResponse
static var GAME_FUNCTION: Dictionary = {}


static func getInstance() -> SystemModule:
	if _inst == null:
		_inst = SystemModule.new()
	return _inst


static func isOn(key: String) -> bool:
	return GAME_FUNCTION.get(key, false)


## server time (cmdReceiveTimeServer): server ms at the moment the packet arrived + local clock then
var timeServer: float = -1.0
var currTime: float = 0.0
var currIngameTime: float = 0.0


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.SYSTEM_GAME_FUNCS:
			onGameFunctionsResponse(GameFunctionResponse.new(data))
			return true
		PacketId.SYSTEM_SERVER_TIME:
			cmdReceiveTimeServer(CmdSystemReceiveTimeServer.new(data))
			return true
	return false


# ──────────────────────── Server time ────────────────────────

static func _nowMs() -> float:
	return Time.get_unix_time_from_system() * 1000.0


func sendGetTimeServer() -> void:
	sendPacket(OutPacket.new(PacketId.SYSTEM_SERVER_TIME))


func cmdReceiveTimeServer(cmd: CmdSystemReceiveTimeServer) -> void:
	timeServer = cmd.timeServer
	currTime = _nowMs()
	currIngameTime = currTime


## getTimeServer: current server time in ms
func getTimeServer() -> float:
	return timeServer + (_nowMs() - currTime)


func getTimeServerToFireIngame() -> float:
	return timeServer + (_nowMs() - currIngameTime)


## toClientTime(serverTime ms) -> local ms
func toClientTime(server_time: float) -> float:
	return server_time + (currTime - timeServer)


## serverTime2ClientTime(serverTime s) -> local s
func serverTime2ClientTime(server_time: float) -> float:
	return _nowMs() * 0.001 + getDtByServerTime(server_time)


func getDtByServerTime(server_time: float) -> float:
	return server_time - getTimeServer() * 0.001


func sendGameFunctionsRequest() -> void:
	sendPacket(GameFunctionRequest.new(false, false))


func onGameFunctionsResponse(response: GameFunctionResponse) -> void:
	for f in response.gameFunctions:
		GAME_FUNCTION[f["key"]] = f["value"]
	RoomModule.getInstance().sendLionBossInfoRequest()  # GAME_FUNCTION.refresh: the lion boss record / AOE pace / gifts
	callDelegates(&"onGameFunctionsResponse", response)


## SystemSendPacket.js GameFunctionRequest
class GameFunctionRequest extends OutPacket:
	var haveSim := false
	var isSimulator := false

	func _init(have_sim: bool, is_simulator: bool) -> void:
		haveSim = have_sim
		isSimulator = is_simulator
		super()

	func getId() -> int:
		return PacketId.SYSTEM_GAME_FUNCS

	func writeData() -> void:
		putByte(1 if haveSim else 0)
		putByte(1 if isSimulator else 0)


## SystemReceivePacket.js CmdSystemReceiveTimeServer
class CmdSystemReceiveTimeServer extends InPacket:
	var timeServer := -1.0

	func readData() -> void:
		timeServer = getDouble()


## SystemReceivePacket.js GameFunctionResponse
class GameFunctionResponse extends InPacket:
	var type := 0
	var gameFunctions: Array = []

	func readData() -> void:
		type = getByte()
		var size := getByte()
		for i in size:
			var key := getString()
			gameFunctions.append({"key": key, "value": getBool()})
