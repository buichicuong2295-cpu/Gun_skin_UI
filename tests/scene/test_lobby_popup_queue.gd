## Lobby popup queue offline: the first lobby enter after login runs checkPopups (here: an item ending soon -> the expired
## items popup), one popup at a time (closing one opens the next); a later enter runs _processCheckPopups (streak up
## pending -> StreakUpPopup, then the pinball tip once it closes).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_lobby_popup_queue.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _lobby() -> LobbyLayer:
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.8).timeout
	return get_tree().current_scene as LobbyLayer


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	me["userId"] = 778000 + randi() % 1000
	me["level"] = 60
	me["gold"] = 500
	me["ticket"] = 40
	lm.getData()["timesEnterMenu"] = 0
	var it := MedalShopData.Item.new()
	it.setItemId(IID.FREEZE)
	MedalShopData.getInstance()._listItems.append(it)
	ItemsManager.getInstance().addItemInventory(IID.FREEZE, ItemData.create(IID.FREEZE, 0, 5 * 3600), true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	var lobby: LobbyLayer = await _lobby()
	var scene := get_tree().current_scene
	var exp := scene.get_node_or_null("PopupNotiExpiredItems") as PopupNotiExpiredItems
	_check("first enter: expired items popup", exp != null)
	_check("enter counted", int(lm.getData().get("timesEnterMenu", 0)) == 1)
	_check("no pinball tip on the first enter", lobby._tip == null)
	if exp:
		exp.hide_popup()
		await get_tree().create_timer(0.6).timeout
	_check("queue drained", lobby.getFuncsQueue().is_empty())
	# a later enter: streak up pending -> the streak-up popup, then the pinball tip
	var sm := StreakManager.getInstance()
	sm._pendingStreakUp = true
	sm.getData().setCurrentStreak(sm.getData().getLastShownStreak() + 1)
	UserData.setBoolFromKey(str(me["userId"]) + "_tips_pinball", false)
	# back from the room with items and an achievement
	var fd := FreemodeData.getInstance()
	fd.collectItem(IID.FREEZE, 3)
	fd.collectItem(ItemConstants.ITEM_ID.GOLD, 5000)
	fd.achievementFinished({"icon": "achievement_icon_1.png", "description": 5})
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(0.5).timeout
	lobby = get_tree().current_scene as LobbyLayer
	_check("achievement flies to the avatar", lobby.get_children().any(func(c): return c is GuiResultEndGame.AchieveItem))
	_check("session data reset", fd.getCollectedItems().is_empty() and fd.getAllAchievementFinished().is_empty())
	await get_tree().create_timer(0.3).timeout
	await _shot("lobby_items_back")
	await get_tree().create_timer(1.3).timeout
	scene = get_tree().current_scene
	var up := scene.get_node_or_null("StreakUpPopup")
	_check("later enter: streak up popup", up != null)
	_check("tip waits in the queue", lobby._tip == null and lobby.getFuncsQueue().size() == 1)
	if up:
		up._onBtnCloseClicked()
		await get_tree().create_timer(1.0).timeout
	_check("then the pinball tip", lobby._tip != null)
	sm._pendingStreakUp = false
	return _fail
