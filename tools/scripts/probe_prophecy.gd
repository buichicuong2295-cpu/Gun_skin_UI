## Dev probe: log in on the dev server and print the Prophecy packets (PROPHECY_INFO) that come back
## (TUTORIAL_INFO_NEW: version 2 steps, TUTORIAL_BOT_INFO). Not a test, not part of run_tests.sh.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tools/scripts/probe_prophecy.gd [userId]
extends Node

const PROTO := {
	ProtoCmd.PROPHECY_INFO: "prophecy.ResponseProphecyInfo",
}


class Sniffer extends RootNetworkHandler:
	var got := {}

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		if PROTO.has(id):
			got[id] = Proto.decode(PROTO[id], InPacket.new(data).getFlatBuffer())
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
	var uid := int(args[1]) if args.size() > 1 else 32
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
	await _waitFor(func(): return sniffer.got.has(ProtoCmd.PROPHECY_INFO), 25.0)
	await get_tree().create_timer(2.0).timeout
	print("PROBE user ", uid, " level ", LobbyModule.getInstance().getMyUserInfo().get("level"))
	for id in sniffer.got:
		print("PROBE ", id, " ", JSON.stringify(sniffer.got[id]).left(4000))
	if sniffer.got.is_empty():
		print("PROBE no prophecy packet")
	return 0
