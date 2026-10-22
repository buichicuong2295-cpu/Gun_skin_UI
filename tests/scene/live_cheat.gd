## Live (dev/sandbox) check of the cheat tools: login (user 120), open the cheat menu from the lobby menu, add 1000
## gold with the menu (quick value + Add -> "gold;1000"), wait for CHEAT_SUCCESSFUL and the profile refresh.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_cheat.gd [shot_dir] [user_id]
extends Node

const DEFAULT_USER := 120

var _fail := 0
var _shots := ""
var _gotResponse = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


## records CHEAT_SUCCESSFUL (registered before the real handler, never consumes it)
class Spy extends RootNetworkHandler:
	var owner_test = null

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		if id == PacketId.CHEAT_SUCCESSFUL:
			owner_test._gotResponse = CheatHandler.CheatResponse.new(data)
		return false


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var userId := int(args[2]) if args.size() > 2 else DEFAULT_USER
	var spy := Spy.new()
	spy.owner_test = self
	Net.addHandler(spy)
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 3.0))
	GC.LOGIN_USER_ID = userId
	LoginManager.loginWithID(userId)
	_check("lobby after login", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	if not get_tree().current_scene is LobbyLayer:
		return _fail
	var lobby: LobbyLayer = get_tree().current_scene
	await get_tree().create_timer(2.5).timeout
	lobby._funcsQueue.clear()
	for c in lobby.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().process_frame
	var lm := LobbyModule.getInstance()
	var gold0 := float(lm.getMyUserInfo().get("gold", 0))
	print("  gold before: ", gold0)
	var cm := CheatModule.getInstance().showView() as CheatMenu
	await get_tree().create_timer(0.6).timeout
	_check("cheat menu", cm != null)
	cm._setLayoutPropertySelected(0)
	cm._editBoxCustomValue.text = "1000"
	cm.editBoxReturn(cm._editBoxCustomValue)
	cm._onAddPropertyValuePressed()
	_check("sent gold;1000", CheatModule.getInstance().getHandler().sentCommands.back() == "gold;1000")
	_check("CHEAT_SUCCESSFUL received", await _waitFor(func(): return _gotResponse != null, 8.0))
	if _gotResponse:
		print("  response: result=%s command=%s full=%s" % [_gotResponse.result, _gotResponse.command, _gotResponse.fullCommand])
	_check("gold +1000 after the profile refresh", await _waitFor(func(): return float(lm.getMyUserInfo().get("gold", 0)) >= gold0 + 1000, 8.0))
	print("  gold after: ", lm.getMyUserInfo().get("gold", 0))
	await get_tree().create_timer(0.5).timeout
	await _shot("live_cheat_gold")
	Net.removeHandler(spy)
	return _fail
