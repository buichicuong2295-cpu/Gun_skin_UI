## Live check on the dev server: login -> EndlessBoss enter -> the 5 tabs with the server's data -> back to the lobby.
## Needs config_env.json (sandbox); skipped otherwise. UserId 50 unless one is passed.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_endless_boss.gd [shot_dir] [userId]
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
	print("  USE_ENDLESS_BOSS=", SystemModule.isOn("USE_ENDLESS_BOSS"))
	await get_tree().create_timer(1.0).timeout
	var mgr := EndlessBossManager.getInstance()
	mgr.getNetwork().sendEnterRequest()
	_check("layer opened", await _waitFor(func(): return mgr.getLayer() != null, 15.0))
	var layer = mgr.getLayer()
	if layer == null:
		return _fail
	await get_tree().create_timer(3.0).timeout
	var data := mgr.getData()
	var inv := data.getInventory()
	print("  scenario ", data.getCurrentScenarioID(), " finished ", data.getFinishedScenarioID(), " tutorial done ",
		data.isTutorialFinished(), " energy ", inv.getEnergyData().getEnergy(), " pearl ", inv.getPearl(), " flame ",
		inv.getCurrency(ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME), " gears ", inv.getGears().size(), " power ",
		inv.getTotalPower(), " rankings ", data.getAllRankingData().size(), " gear packs ",
		data.getShop().getGearShopPacks().size(), " skin packs ", data.getShop().getSkinShopPacks().size())
	_check("home tab", layer._getHomeTab() != null and layer._getHomeTab().visible)
	await _shot("live_eb_1_home")
	print("  ascension loop ", data.getAscensionLoop(), " map ", data.getAscensionMap(), " next milestone ",
		data.getNextMilestoneMap(), " map rewards ", data.getMapRewards().size(), " offer ", mgr.getOffer() != null)
	for t in [["shop", layer._btnTabShop], ["equipment", layer._btnTabEquipment], ["ranking", layer._btnTabRanking]]:
		layer._onBtnTabPressed(t[1])
		await get_tree().create_timer(2.0).timeout
		var tab = layer._getLayoutTab(t[0])
		_check(t[0] + " tab", tab != null and tab.visible)
		await _shot("live_eb_%s" % t[0])
	# the payment (forge) tab: the server's purchase packs + the SHOP_ENDLESS_BOSS channels (asked with the purchase info)
	var payment := mgr.getPaymentData()
	await _waitFor(func(): return payment.getShopData().getListChannelsData().size() > 0, 5.0)
	layer.gotoPaymentTab()
	await get_tree().create_timer(2.0).timeout
	var payTab = layer.getPaymentTab()
	print("  payment packs ", payment.getPurchasePacks().size(), " today ", payment.getTodayCnt(), "/",
		payment.getLimitPerDay(), " channels ", payment.getShopData().getListChannelsData().size(), " currencies ",
		payment.getCurrencyIds(), " bought ", payment.getPaidPackIdMap())
	_check("payment tab", payTab != null and payTab.visible and payment.getPurchasePacks().size() > 0)
	if payTab and not payment.getShopData().getListChannelsData().is_empty() and payment.getPaidPackIdMap().is_empty() \
			and payment.hasRemainPaymentTimeToday():
		_check("payment tab: pack buttons", payTab.getNodePay().getButtons().size() > 0 and payTab.getSelectedRollPack() != null)
	await _shot("live_eb_payment")
	# the skin tab is the Skin sub-tab of the equipment slot
	layer.gotoSkinTab()
	await get_tree().create_timer(2.0).timeout
	_check("skin tab", layer.getSkinTab() != null and layer.getSkinTab().visible)
	await _shot("live_eb_skin")
	layer._onBtnTabPressed(layer._btnTabHome)
	await get_tree().create_timer(1.0).timeout
	# ── a play: start, move around for a while, leave
	if "--play" in args or OS.get_environment("EB_PLAY") == "1":
		# the lobby tutorial first (taps, the play button's hand tap)
		var g := 0
		while mgr.getTutorialLayer() != null and g < 30:
			await _shot("live_eb_lobbytut_%d" % g)
			EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_TAP, null)
			EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_HAND_TAP, null)
			await get_tree().create_timer(1.0).timeout
			g += 1
		mgr.play()
		_check("play layer", await _waitFor(func(): return mgr.getPlayLayer() != null, 15.0))
		var pl = mgr.getPlayLayer()
		if pl == null:
			return _fail
		_check("playing", await _waitFor(func(): return pl._updating, 15.0))
		await _shot("live_eb_play_1")
		var win := EndlessBossUtils.visibleSize()
		var tutShots := 0
		for i in 40:
			# a tutorial stage: tapped through (shots of the first steps)
			var guard := 0
			while mgr.getTutorialLayer() != null and guard < 40:
				if tutShots < 4:
					await _shot("live_eb_tut_%d" % tutShots)
					tutShots += 1
				EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_TAP, null)
				await get_tree().create_timer(1.0).timeout
				guard += 1
			if not is_instance_valid(pl):
				break
			pl._isTouching = true
			pl._touchPosition = Vector2(win.x * (0.3 + 0.4 * (i % 2)), win.y * 0.25)
			await get_tree().create_timer(0.5).timeout
			if i == 20:
				await _shot("live_eb_play_2")
			if pl._endedGame:
				break
		if not is_instance_valid(pl):
			_check("play layer kept", false)
			return _fail
		pl._isTouching = false
		print("  time ", pl._time, " actions ", pl._actionID, " boss hp ", pl._boss.getHP() if pl._boss else -1,
			" player hp ", pl._player.getHP(), " monsters ", pl._monsters.size())
		await _shot("live_eb_play_3")
		# the end game tutorial (a win in the tutorial map) before the result
		var g2 := 0
		await get_tree().create_timer(2.0).timeout
		while mgr.getTutorialLayer() != null and g2 < 30:
			if g2 < 3:
				await _shot("live_eb_endtut_%d" % g2)
			EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_TAP, null)
			await get_tree().create_timer(1.0).timeout
			g2 += 1
		if not pl._endedGame:
			pl._onBtnExitPressed()
		_check("result shown", await _waitFor(func(): return pl._popupWin.visible or pl._popupLose.visible, 15.0))
		await get_tree().create_timer(0.5).timeout
		await _shot("live_eb_play_4_result")
	return _fail
