## Live check on the dev server: login -> mini-game menu -> Bầu Cua (gold) -> wait for betting -> bet once ->
## wait for the result and the pay out -> quit. Needs config_env.json (sandbox); skipped otherwise.
## UserId 50 (mini-game session, has gold) unless one is passed.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_minigame_baucua.gd [shot_dir] [userId]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var uid := int(args[2]) if args.size() > 2 else 50
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 5.0))
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().process_frame
	login._idLoginLayer._editbox.text = str(uid)
	login._idLoginLayer._onBtnLoginClicked()
	_check("lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 20.0))
	await _waitFor(func(): return not SystemModule.GAME_FUNCTION.is_empty(), 10.0)
	await get_tree().create_timer(1.0).timeout
	BCModule.getInstance().goToMinigame(BCUtils.BC_MODE.GOLD)
	_check("bau cua opened", await _waitFor(func(): return is_instance_valid(BCScene.instance), 10.0))
	var scene: BCScene = BCScene.instance
	if scene == null:
		return _fail
	await get_tree().create_timer(1.0).timeout
	await _shot("live_bc_1_enter")
	var data := BCModule.getInstance().getData()
	print("  bets=", data.listBetAmounts, " players=", data.listPlayers.filter(func(p): return p.userId > 0).size(),
		" me=", data.user.nDiamonds)
	_check("betting opens", await _waitFor(func(): return data.flagCanBet, 60.0))
	var before := data.user.nDiamonds
	BCModule.getInstance().activeBetButton(0)
	BCModule.getInstance().onUserBet(0)
	_check("my bet accepted", await _waitFor(func(): return data.user.listCurrentBets[0] > 0, 5.0))
	print("  bet ", data.user.listCurrentBets[0], " gold ", before, " -> ", data.user.nDiamonds)
	await _shot("live_bc_2_bet")
	_check("result came", await _waitFor(func(): return data.resultType > 0, 40.0))
	print("  results ", data.listResults, " type ", data.resultType)
	await get_tree().create_timer(5.0).timeout
	await _shot("live_bc_3_result")
	_check("round reset", await _waitFor(func(): return data.user.listCurrentBets[0] == 0, 20.0))
	print("  gold after ", data.user.nDiamonds, "  Net.unhandled=", Net.unhandled)
	BCModule.getInstance().leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)
	BCModule.getInstance().sendMG2LeaveRequest()
	_check("back to lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0))
	await get_tree().create_timer(1.0).timeout
	return _fail
