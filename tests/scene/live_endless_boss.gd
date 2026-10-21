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
	for t in [["shop", layer._btnTabShop], ["equipment", layer._btnTabEquipment], ["skin", layer._btnTabSkin],
			["ranking", layer._btnTabRanking]]:
		layer._onBtnTabPressed(t[1])
		await get_tree().create_timer(2.0).timeout
		var tab = layer._getLayoutTab(t[0])
		_check(t[0] + " tab", tab != null and tab.visible)
		await _shot("live_eb_%s" % t[0])
	layer._onBtnTabPressed(layer._btnTabHome)
	await get_tree().create_timer(1.0).timeout
	return _fail
