## Live check on the dev server: login -> Lật Cá -> wait for betting -> bet once -> wait for the result -> quit. Needs config_env.json (sandbox); skipped otherwise.
## UserId 50 (mini-game session, has gold) unless one is passed.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_minigame_latca.gd [shot_dir] [userId]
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
	LatCaModule.getInstance().goToMinigame()
	_check("lat ca opened", await _waitFor(func(): return is_instance_valid(LatCaScene.instance), 10.0))
	var scene: LatCaScene = LatCaScene.instance
	if scene == null:
		return _fail
	await get_tree().create_timer(1.0).timeout
	await _shot("live_lc_1_enter")
	var data := LatCaModule.getInstance().getData()
	print("  bets=", data.listBetAmounts, " players=", data.getUserIds(), " me=", data.user.nGold)
	_check("betting opens", await _waitFor(func(): return data.flagCanBet, 90.0))
	var before: float = data.user.nGold
	LatCaModule.getInstance().activeBetButton(0, 0)
	LatCaModule.getInstance().onLatCaUserBet()
	_check("my bet accepted", await _waitFor(func(): return scene.guiLatCaUser.goldBetting > 0, 5.0))
	print("  bet ", scene.guiLatCaUser.goldBetting, " gold ", before, " -> ", data.user.nGold)
	await _shot("live_lc_2_bet")
	_check("result came", await _waitFor(func(): return scene.cmdResult != null, 60.0))
	if scene.cmdResult:
		print("  winner ", scene.cmdResult.winID, " cards ", scene.cmdResult.usersList.map(func(r): return [r.userId, r.card]))
	await get_tree().create_timer(4.0).timeout
	await _shot("live_lc_3_result")
	_check("result over", await _waitFor(func(): return not scene.resultEffect, 20.0))
	print("  gold after ", data.user.nGold, "  Net.unhandled=", Net.unhandled)
	scene._exit()
	_check("back to lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0))
	await get_tree().create_timer(1.0).timeout
	return _fail
