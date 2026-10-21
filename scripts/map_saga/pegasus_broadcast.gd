## PegasusBroadcast — the static Pegasus helpers of src/game/room/logic/fish/pegasus/Pegasus.js used outside the room
## (DataLobbyModule PEGASUS_ID / PEGASUS_MAP_ID / PEGASUS_NEXT_SEC from CONSTANTS): the "Pegasus is in <map>"
## broadcast once per appearance, the Pegasus icon on its map button, the CONSTANTS refresh at the next appearance.
## Pegasus.broadcast is called by the room, the map saga popup and the mini-game scenes.
class_name PegasusBroadcast
extends RefCounted

static var _broadcastHour := -1.0
static var _nextTimer: SceneTreeTimer = null


static func getPegasusId() -> int:
	return int(LobbyModule.getInstance()._data.get("PEGASUS_ID", 0))


static func getPegasusMapId() -> int:
	return int(LobbyModule.getInstance()._data.get("PEGASUS_MAP_ID", 0))


static func getNextSec() -> float:
	return float(LobbyModule.getInstance()._data.get("PEGASUS_NEXT_SEC", 0))


## Pegasus.broadcast: once per PEGASUS_NEXT_SEC, when a Pegasus is out on a map
static func broadcast() -> void:
	if _broadcastHour == getNextSec():
		return
	if getPegasusId() <= 0 or getPegasusMapId() <= 0:
		return
	var b := BroadcastData.new()
	b.initTypePegasus(getPegasusId(), getPegasusMapId())
	BroadcastManager.getInstance().addBroadcast(b)
	_broadcastHour = getNextSec()
	var lobby := ScreenMgr.getCurrScreen()
	if lobby and lobby.has_method(&"updatePegasus"):
		lobby.updatePegasus()
	updateNextAppearance()


## Pegasus.updateNextAppearance: ask CONSTANTS again when the next Pegasus comes out
static func updateNextAppearance() -> void:
	var time := getNextSec() - SystemModule.getInstance().getTimeServer() / 1000.0
	var tree := Engine.get_main_loop() as SceneTree
	if time <= 0 or tree == null:
		return
	_nextTimer = tree.create_timer(time)
	_nextTimer.timeout.connect(func():
		var lm := LobbyModule.getInstance()
		lm.sendPacketId(PacketId.CONSTANTS)  # LobbyModule.sendUpdateConstant
		lm.sendProtobuf(ProtoCmd.CONSTANTS))
