## CheatHandler — ported from src/game/cheat/network/CheatHandler.js (+ responses/CheatResponse.js as inner class)
## CHEAT_SUCCESSFUL (1274): the server ran a cheat command -> bot toast + refresh what it changed (profile, inventory,
## re-login / logout for day / ip / unlock cheats, endless boss info, streak). Commands are sent as a PROFILE_NAMING
## packet (LobbyModule.sendNamingRequest: the server treats a "name" with ';' arguments as a cheat on dev servers).
class_name CheatHandler
extends RootNetworkHandler

const LOGTAG := "[CheatHandler]"

var _timeoutLogout: SceneTreeTimer = null
## the last commands sent (newest last, at most 20): debug / tests
var sentCommands: Array = []


static func create() -> CheatHandler:
	return CheatHandler.new()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.CHEAT_SUCCESSFUL:
			onCheatSuccessful(CheatResponse.new(data))
			return true
	return false


func onCheatSuccessful(response) -> void:
	if GC.isLive():
		return
	print(LOGTAG, " CHEAT SUCCESSFUL fullCommand: ", response.fullCommand)
	NotificationLayer.getInstance().notifyBot("CHEAT SUCCESSFUL: " + str(response.fullCommand))
	match str(response.command):
		"GOLD", "TICKET", "ADD_MEDAL", "LEVEL":
			LobbyModule.getInstance().sendUpdateProfileUserInfo()
		"ADD_ITEM":
			LobbyModule.getInstance().sendUpdateInventory()
		"IPSET", "IPRESET":
			UserData.setNumberFromKey("cache_language", LangsConfig.NONE)
			_reconnect()
		"PEARL", "NEWDAY", "REGISDAY", "OFFERCOOL", "UNLOCK", "FISHCATCH", "PIGGYVOUCHERDAY", "REBORN", "STRATEGYSET":
			LoginManager.getInstance().logout()
		"MEMSHIPCHECK":
			debounceLogout(0.5)
		"REMOVEDEVICE":
			LoginManager.getInstance().logout()
		"ENDLESSBOSSADDITEM", "ENDLESSBOSSSCENARIO":
			EndlessBossManager.getInstance().getNetwork().sendInfoRequest()
		"ENDLESSBOSSSKINS", "ENDLESSBOSSCLEARSKINS":
			LobbyModule.getInstance().sendUpdateInventory()
		"STREAK":
			# StreakManager.onCheat(response) is not ported yet (scripts/streak is another module)
			var sm := StreakManager.getInstance()
			if sm.has_method(&"onCheat"):
				sm.call(&"onCheat", response)


## LobbyModule.sendNamingRequest(command)
func sendCheat(command: String) -> void:
	sentCommands.append(command)
	if sentCommands.size() > 20:
		sentCommands.pop_front()
	var request := NamingRequest.new()
	request.name = command
	sendPacket(request)


func debounceLogout(debounceSeconds: float) -> void:
	var timer := (Engine.get_main_loop() as SceneTree).create_timer(debounceSeconds)
	_timeoutLogout = timer
	timer.timeout.connect(func():
		if _timeoutLogout == timer:
			_timeoutLogout = null
			LoginManager.getInstance().logout())


## NetworkConnector.disconnect + LoginManager.connectAndLogin (same user)
func _reconnect() -> void:
	Net.disconnectServer()
	LoginManager.getInstance().connectAndLogin()  # the same session (ID or social)


## CheatResponse.js
class CheatResponse extends InPacket:
	var result := false
	var command := ""
	var fullCommand := ""

	func readData() -> void:
		result = getBool()
		command = getString()
		fullCommand = getString()


## LobbySendPacket.js NamingRequest (PROFILE_NAMING: putString(name))
class NamingRequest extends OutPacket:
	var name := ""

	func getId() -> int:
		return PacketId.PROFILE_NAMING

	func writeData() -> void:
		putString(name)
