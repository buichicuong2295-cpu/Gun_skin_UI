## Dev probe: log in on the dev server with a (new) user id and print the tutorial packets that come back
## (TUTORIAL_INFO_NEW: version 2 steps, TUTORIAL_BOT_INFO). Not a test, not part of run_tests.sh.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tools/scripts/probe_tutorial.gd [userId] [accept]
## "accept": then send TUTORIAL_ACCEPT(true) as a new account would, and print what comes back.
extends Node

const PROTO := {
	1705: "tutorial.ResponseTutorialInfo",
	1741: "tutorial.ResponseTutorialBotInfo",
	1709: "tutorial.ResponseTutorialCountUpdate",
	1706: "tutorial.ResponseTutorialStepFinish",
	1707: "tutorial.ResponseTutorialStepUpdate",
	1708: "tutorial.ResponseTutorialFinish",
}


class Sniffer extends RootNetworkHandler:
	var got := {}

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		if PROTO.has(id):
			got[id] = Proto.decode(PROTO[id], InPacket.new(data).getFlatBuffer())
		elif id == PacketId.TUTORIAL_INFO:  # version 1: available, finished, step, steps
			var p := InPacket.new(data)
			var d := {"available": p.getBool(), "finished": p.getBool()}
			if d["available"] and not d["finished"]:
				d["step"] = p.getInt()
				var steps := []
				for i in p.getShort():
					steps.append([p.getInt(), p.getInt(), p.getInt()])
				d["steps"] = steps
			got[id] = d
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
	var uid := int(args[1]) if args.size() > 1 else 3291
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
	await _waitFor(func(): return sniffer.got.has(1705) or sniffer.got.has(1701), 25.0)
	await get_tree().create_timer(2.0).timeout
	print("PROBE user ", uid, " level ", LobbyModule.getInstance().getMyUserInfo().get("level"))
	for id in sniffer.got:
		print("PROBE ", id, " ", JSON.stringify(sniffer.got[id]).left(1500))
	if sniffer.got.is_empty():
		print("PROBE no tutorial packet")
	if args.size() > 2 and args[2] == "accept":
		sniffer.got.clear()
		TutorialNetworkHandler.getInstance().sendRequestTutorialAccept(true)
		await get_tree().create_timer(5.0).timeout
		for id in sniffer.got:
			print("PROBE after accept ", id, " ", JSON.stringify(sniffer.got[id]).left(1500))
		if sniffer.got.is_empty():
			print("PROBE after accept: no tutorial packet")
	return 0
