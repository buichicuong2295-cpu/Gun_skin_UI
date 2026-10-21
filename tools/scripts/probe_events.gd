## Dev probe: log in on the dev server, ask EVENT_ACTIVE_LIST_INFO and the info packet of a few events, print what
## comes back (which events really run and their end time). Not a test, not part of run_tests.sh.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tools/scripts/probe_events.gd [userId]
extends Node

const PROTO_INFO := {
	4301: "event_active_list.ResponseActiveEventListInfo",
	4122: "event28.ResponseEvent28Info",
	4141: "event30.ResponseInfo",
	4151: "event31.ResponseEvent31Info",
}


class Sniffer extends RootNetworkHandler:
	var got := {}

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		if PROTO_INFO.has(id):
			got[id] = Proto.decode(PROTO_INFO[id], InPacket.new(data).getFlatBuffer())
		elif id == PacketId.EVENT22_INFO:
			got[id] = data.hex_encode()
		elif id == PacketId.UPCOMING_EVENT_RESPONSE:  # CmdSystemReceiveUpcomingEvent
			var p := InPacket.new(data)
			var list := []
			for i in p.getInt():
				list.append([p.getString(), p.getInt(), p.getInt()])
			got[id] = list
		return false


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	var uid := int(args[1]) if args.size() > 1 else 77
	var sniffer := Sniffer.new()
	Net.addHandler(sniffer)
	add_child(load("res://scenes/main.tscn").instantiate())
	if not await _waitFor(func(): return get_tree().current_scene is LoginScene, 3.0):
		return 1
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().process_frame
	login._idLoginLayer._editbox.text = str(uid)
	login._idLoginLayer._onBtnLoginClicked()
	if not await _waitFor(func(): return not SystemModule.GAME_FUNCTION.is_empty(), 20.0):
		print("no SYSTEM_GAME_FUNCS")
		return 1
	await get_tree().create_timer(1.0).timeout
	sniffer.sendProtobuf(ProtoCmd.EVENT_ACTIVE_LIST_INFO)
	sniffer.sendPacketId(PacketId.EVENT22_INFO)
	for id in [ProtoCmd.EVENT_28_INFO, ProtoCmd.EVENT_30_INFO, ProtoCmd.EVENT_31_INFO]:
		sniffer.sendProtobuf(id)
	await get_tree().create_timer(4.0).timeout
	print("now=%d" % Time.get_unix_time_from_system())
	for id in sniffer.got:
		print("PKT %d = %s" % [id, sniffer.got[id]])
	return 0
