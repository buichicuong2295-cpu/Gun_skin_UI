## Live check on the dev server: login -> Bingo -> wait for betting -> bet once (ticket) -> watch the numbers called -> quit. Needs config_env.json (sandbox); skipped otherwise.
## UserId 50 (mini-game session, has gold) unless one is passed.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_minigame_bingo.gd [shot_dir] [userId]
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
	BingoManager.getInstance().goToMinigame()
	_check("bingo opened", await _waitFor(func(): return is_instance_valid(BingoScene.instance), 10.0))
	var scene: BingoScene = BingoScene.instance
	if scene == null:
		return _fail
	await get_tree().create_timer(1.0).timeout
	await _shot("live_bingo_1_enter")
	var data := BingoData.getInstance()
	var manager := BingoManager.getInstance()
	print("  bets=", data.listBetAmounts, " players=", data.getListPlayer().filter(func(p): return p.userId > 0).size(), " me=", data.user.nGold)
	_check("betting opens", await _waitFor(func(): return manager.getCanBet() and (scene.ui("_btnBet") as Control).visible, 120.0))
	var before: float = data.user.nGold
	scene._onBtnBetClicked()
	_check("my bet accepted", await _waitFor(func(): return data.user.haveBet(), 5.0))
	print("  bet ", data.user.getTotalBetAmount(), " gold ", before, " -> ", data.user.nGold)
	_check("my ticket", await _waitFor(func(): return data.user.getTicket().getValue().any(func(v): return v > 0), 60.0))
	print("  ticket ", data.user.getTicket().getValue())
	await _shot("live_bingo_2_ticket")
	var resulted := await _waitFor(func(): return manager.getCmdResult() != null, 90.0)
	# the server deals a round only with 2+ bettors: alone (no other bettor) it never starts -> skip, not a failure
	# (run a second client with UserId 60 betting at the same time to see the result part)
	var others: int = data.getListPlayer().filter(func(p): return p.userId > 0 and p.userId != data.user.userId and p.haveBet()).size()
	if not resulted and others == 0:
		print("SKIP result: no other bettor in the room (the server needs 2 bettors to deal a round)")
		return _fail
	_check("result came", resulted)
	var cmd := manager.getCmdResult()
	if cmd == null:
		return _fail
	print("  called ", cmd.result, " winners ", cmd.playersWin.map(func(r): return r.userId), " myWin ", cmd.myWinId, " time ", cmd.time)
	var afterBet: float = data.user.nGold
	var t0 := Time.get_ticks_msec()
	var last = manager.getStatus()
	var lastN := -1
	var lastFx := false
	while Time.get_ticks_msec() - t0 < 20000:
		var st = manager.getStatus()
		if st != last or scene._listNumber.size() != lastN or scene.resultEffect != lastFx:
			print("  t=%.1f status %s numbers %d resultEffect %s coins %d" % [(Time.get_ticks_msec() - t0) / 1000.0, st, scene._listNumber.size(), scene.resultEffect, scene._listBetGold.size()])
			last = st
			lastN = scene._listNumber.size()
			lastFx = scene.resultEffect
		if Time.get_ticks_msec() - t0 > 6000 and Time.get_ticks_msec() - t0 < 6200:
			await _shot("live_bingo_3_calling")
		await get_tree().process_frame
	# the sandbox sends FINISHED ~10 s after the result for 4 numbers while the client effect (same timings as the JS)
	# needs ~12.5 s: the reset cuts the coins flying / "Thắng +N"; the data still has the server gold
	_check("my gold from the result", data.user.nGold == cmd.myGold)
	print("  myWin ", cmd.myWinId == UserData.currentUserId, " won ", cmd.myGoldWin, " server gold ", cmd.myGold, " label ", scene.guiUser._currGold)
	_check("round reset", await _waitFor(func(): return not data.user.haveBet(), 60.0))
	print("  gold after ", data.user.nGold, "  Net.unhandled=", Net.unhandled)
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	BingoNetworkHandler.getInstance().sendBingoLeaveRequest()
	_check("back to lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0))
	await get_tree().create_timer(1.0).timeout
	return _fail
