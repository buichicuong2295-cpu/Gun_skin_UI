## Live check on the dev server: login -> lobby -> mini-game button -> menu -> Slot 3 -> spin once -> leave.
## Needs config_env.json (sandbox); skipped otherwise. Uses UserId 41 (mini-game session) unless one is passed.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/live_minigame_slot3.gd [shot_dir] [userId]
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
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var uid := int(args[2]) if args.size() > 2 else 41
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 5.0))
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().process_frame
	login._idLoginLayer._editbox.text = str(uid)
	login._idLoginLayer._onBtnLoginClicked()
	_check("lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 20.0))
	var lobby: LobbyLayer = get_tree().current_scene
	await _waitFor(func(): return not SystemModule.GAME_FUNCTION.is_empty(), 10.0)
	await get_tree().create_timer(1.0).timeout
	var me := LobbyModule.getInstance().getMyUserInfo()
	print("  user level=", me.get("level"), " gold=", me.get("gold"), " slot3 lv=",
		UnlockFeatureData.getInstance().getLevelRequired(UnlockFeatureData.FEATURE_ID.SLOT3),
		" ids=", MiniGameManager.getInstance().getMiniGameIds())
	lobby.onTouchEndEvent(lobby.ui("_btnMinigame"))
	_check("menu opened", await _waitFor(func(): return MiniGameManager.getInstance().getMenu() != null, 3.0))
	await get_tree().create_timer(1.2).timeout
	await _shot("live_1_menu")
	var menu: MiniGameMenu = MiniGameManager.getInstance().getMenu()
	var item: MiniGameSingleItem = menu.getBtnMinigame(MiniGameConstants.MINIGAME_ID.SLOT_THREE) if menu else null
	_check("slot3 tile", item != null)
	if item == null:
		return _fail
	if item._btn.disabled:
		print("  slot3 locked for this user (level) -> stop")
		return _fail
	item.onClicked()
	_check("slot3 opened", await _waitFor(func(): return SlotThreeManager.getInstance().getScene() != null, 10.0))
	var scene = SlotThreeManager.getInstance().getScene()
	if scene == null:
		return _fail
	await get_tree().create_timer(1.0).timeout
	await _shot("live_2_slot3")
	var gold0: float = me["gold"]
	scene._onTouchBtnSpinBegan()
	scene._onTouchBtnSpinEnded()
	_check("spin answered (gold spent)", await _waitFor(func(): return me["gold"] < gold0, 5.0))
	_check("spin finished", await _waitFor(func(): return not scene._isRunning, 15.0))
	await _shot("live_3_after_spin")
	print("  gold ", gold0, " -> ", me["gold"], "  Net.unhandled=", Net.unhandled if "unhandled" in Net else "?")
	scene.hide_popup()
	_check("left slot3", await _waitFor(func(): return SlotThreeManager.getInstance().getScene() == null, 5.0))
	await get_tree().create_timer(1.0).timeout
	return _fail
