## On the dev server (USE_BOT_CLIENT on): log in, play the normal map, and when I am the only real player a client
## bot (the server's random player for user -1) sits down and shoots within ~10 s; leaving removes it.
## Needs network + config_env.json (sandbox). Skipped (OK) when config_env.json is missing or points to live.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/live_room_bots.gd [shot_dir]
extends Node

var _fail := 0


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


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	add_child(load("res://scenes/main.tscn").instantiate())
	if not await _waitFor(func(): return get_tree().current_scene is LoginScene, 20.0):
		_check("login screen", false)
		return _fail
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().create_timer(0.3).timeout
	login._idLoginLayer._editbox.text = "32"  # the room session's sandbox user (not the shared flow test's)
	login._idLoginLayer._onBtnLoginClicked()
	_check("lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	if not get_tree().current_scene is LobbyLayer:
		return _fail
	await _waitFor(func(): return SystemModule.GAME_FUNCTION.has("USE_BOT_CLIENT"), 5.0)
	print("USE_BOT_CLIENT = ", SystemModule.isOn("USE_BOT_CLIENT"))
	# LION_BOSS_INFO is asked with the game functions: the AOE pace comes from the server
	await get_tree().create_timer(1.0).timeout
	print("LION_BOSS_INFO timeSendAOE=", Lion.timeSendServer, " gifts=", Lion.caughtGifts)
	# (dev server, 2026-10-21: timeSendAOE 1.0, no gifts — the same as the defaults)
	# ITEMS_ACTION_CONSTANT: the item attributes (skin bonuses) come from the server
	var withAtt := 0
	for id in ItemsManager.getInstance()._configs:
		if not ItemsManager.getInstance().getItemConfig(id).getAttributes().is_empty():
			withAtt += 1
	print("ITEMS_ACTION_CONSTANT items with attributes: ", withAtt, " secret skins: ", ItemsManager.getInstance().getSkinHasSecretIds().size())
	_check("item attributes received", withAtt > 0)
	# Event16 (festival fruits, live on dev): the active list asks EVENT_16_INFO, then ENTER gives my fruits
	var e16 := Event16Data.getInstance()
	await _waitFor(func(): return e16.isEnabled(), 8.0)
	print("EVENT16 theme=", Event16Manager.getInstance().getTheme(), " exchanges=", e16.getMilestones().size(),
		" gunMap=", e16._fruitGunMap.keys().size(), " fruits=", e16.getCurrentFruit(), " timeLeft=", e16.getTimeLeft())
	_check("event16 info", e16.isEnabled() and not e16.getMilestones().is_empty())
	var lobby: LobbyLayer = get_tree().current_scene
	lobby._onBtnMapClicked(RoomConstants.ROOM_TYPE.NORMAL)
	await get_tree().create_timer(0.6).timeout
	lobby._onBtnPlayClicked()
	_check("room", await _waitFor(func(): return get_tree().current_scene is RoomScene, 10.0))
	var room = get_tree().current_scene
	if not room is RoomScene:
		Net.disconnectServer()
		return _fail
	await _waitFor(func(): return room.myGun != null, 10.0)
	await get_tree().create_timer(1.0).timeout
	var real: int = room.getNumberRealUser()
	print("real players in the room: ", real)
	if not SystemModule.isOn("USE_BOT_CLIENT") or real != 1:
		print("SKIP bots: bots off or other real players here")
	else:
		var mgr := BotFreemodeManager.getInstance()
		_check("a bot sat down", await _waitFor(func(): return mgr.hasBot() and room.getUserById(mgr.getBots()[0].getUserId()) != null, 12.0))
		if mgr.hasBot():
			var bot := mgr.getBots()[0]
			print("bot: ", bot.getUserInfo()["userName"], " gold ", bot.getGold(), " gun ", bot._currentGunPower)
			_check("bot name from the server", str(bot.getUserInfo()["userName"]) != "")
			var g0 := bot.getGold()
			_check("bot shoots", await _waitFor(func(): return not mgr.hasBot() or bot.getGold() != g0, 20.0))
			if shots != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(shots.path_join("live_bot.png"))
	room._room.sendIngameLeaveZone(true)
	_check("back to lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0))
	_check("bots removed", not BotFreemodeManager.getInstance().hasBot())
	Net.disconnectServer()
	return _fail
