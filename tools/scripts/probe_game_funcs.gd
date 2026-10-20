## Dev probe: log in on the dev server and print every GAME_FUNCTION flag the server sends (which events /
## mini-games are live). Not a test, not part of run_tests.sh.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tools/scripts/probe_game_funcs.gd [userId]
extends Node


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
	var uid := int(args[1]) if args.size() > 1 else 41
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
	var keys := SystemModule.GAME_FUNCTION.keys()
	keys.sort()
	for k in keys:
		print("FUNC %s = %s" % [k, SystemModule.GAME_FUNCTION[k]])
	return 0
