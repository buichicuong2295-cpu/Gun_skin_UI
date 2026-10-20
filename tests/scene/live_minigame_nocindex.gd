## Live check on the dev server: login -> NocIndex (info, the session, the tutorial or the market) -> a price tick ->
## the 4 tabs -> close. Needs config_env.json (sandbox); skipped otherwise. UserId 50 unless one is passed.
## The tutorial is skipped when it would start (SKIP is what a user can do too), then the market is checked.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_minigame_nocindex.gd [shot_dir] [userId]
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
	print("  NOCINDEX_FEATURE_ENABLED=", SystemModule.isOn("NOCINDEX_FEATURE_ENABLED"))
	var data := NocIndexData.getInstance()
	_check("info preloaded (red dot)", await _waitFor(func(): return data.getItems().size() > 0, 10.0))
	await get_tree().create_timer(1.0).timeout
	NocIndexManager.getInstance().goToMinigame()
	var mgr := NocIndexManager.getInstance()
	_check("scene opened", await _waitFor(func(): return mgr.getScene() != null, 10.0))
	var scene = mgr.getScene()
	if scene == null:
		return _fail
	await get_tree().create_timer(2.0).timeout
	var tut := data.getTutorial()
	print("  session ", data.getSessionNo(), "/", data.getSessionsPerDay(), " inSession ", data.isInSession(),
		" candle ", data.getDisplayCandle(), " items ", data.getItems().size(),
		" tutorial seen/started/claimed ", [tut.isSeen(), tut.isStarted(), tut.isRewardClaimed()] if tut else null)
	if NocIndexTutorialManager.getInstance().isRunning():
		await _shot("live_noc_0_tutorial")
		NocIndexTutorialManager.getInstance()._onSkip()
		_check("tutorial skipped", await _waitFor(func(): return not data.isTutorialActive(), 5.0))
	_check("in session", await _waitFor(func(): return data.isInSession(), 15.0))
	await get_tree().create_timer(1.0).timeout
	_check("market slots", scene._market.visible and scene._market._slots().size() == data.getItems().size())
	await _shot("live_noc_1_market")
	var tick := data.getTickIndex()
	var t0 := Time.get_ticks_msec()
	_check("price tick", await _waitFor(func(): return data.getTickIndex() != tick, 40.0))
	print("  tick ", tick, " -> ", data.getTickIndex(), " after ", (Time.get_ticks_msec() - t0) / 1000.0, " s; prices ",
		data.getItems().map(func(i): return i.getCurrentPrice()))
	await _shot("live_noc_2_tick")
	var T := NocIndexConstants.Tab
	for pair in [[T.NEWS, "live_noc_3_news"], [T.RANKING, "live_noc_4_ranking"], [T.FUNDING, "live_noc_5_funding"]]:
		scene._switchTab(pair[0])
		await get_tree().create_timer(2.0).timeout
		await _shot(pair[1])
	print("  news ", data.getNews().size(), " ranking users ", data.getUsersRanking().size(), "  Net.unhandled=", Net.unhandled)
	scene._onClose()
	_check("closed", await _waitFor(func(): return mgr.getScene() == null, 5.0))
	await get_tree().create_timer(1.0).timeout
	return _fail
