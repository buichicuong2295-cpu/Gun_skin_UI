## Lobby wheel / pinball offline: CONSTANTS (3 gems per shot) -> "X3" on the wheel when I can afford it; the wheel shown when
## unlocked; low gold + gems -> the pinball tip and the hand on the wheel (once per user); the wheel tap enters the pinball
## and removes the tip.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_lobby_wheel.gd [shot_dir]
extends Node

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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	me["userId"] = 777031
	me["level"] = 60
	me["gold"] = 500
	me["ticket"] = 40
	UserData.setBoolFromKey("777031_tips_pinball", false)
	lm.onConstantsResponse2({"pinball": {"ticketPerRound": 3, "minGold": 0, "minTicket": 3}})
	_check("constants kept", int(lm.getData().get("evtWheelTicket", 0)) == 3)
	var deal := MedalShopData.HotDeal.new()
	deal.setItemID(ItemConstants.ITEM_ID.FREEZE)
	deal.setAvailableAmount(3)
	deal.setDiscountPercent(30)
	deal.setEndTime(int(TimeUtil.now()) + 3600)
	MedalShopData.getInstance()._listItemsHotDeal[ItemConstants.ITEM_ID.FREEZE] = deal
	StreakManager.getInstance().getData().setCurrentStreak(7)
	lm.getData()["timesEnterMenu"] = 1  # the tip is in the later enters' popups (not the first one after login)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.8).timeout
	var lobby: LobbyLayer = get_tree().current_scene
	_check("wheel shown (unlocked)", lobby.ui("_imgWheel").visible)
	var x := lobby.ui("_imgWheel").get_node_or_null("textWheelX") as Label
	_check("X3 on the wheel", x != null and x.text == "X3")
	_check("pinball tip + hand", lobby._tip != null and is_instance_valid(lobby._tip) and lobby._arrow != null)
	_check("streak fire: 7", lobby._streakIcon != null and lobby._streakIcon.getNumber() == "7")
	var stamp := lobby.ui("_btnMedalShop").get_node_or_null("imgHotDealMedalShop")
	_check("medal shop sale stamp -30%", stamp != null and (stamp.get_child(0) as Label).text == "-30%")
	_check("assistant (level 60)", lobby.getAssistant() != null)
	_check("tip once per user", UserData.getBoolFromKey("777031_tips_pinball", false))
	await get_tree().create_timer(0.5).timeout
	await _shot("lobby_wheel_tip")
	SystemModule.GAME_FUNCTION["USE_WHEEL"] = true
	lobby.onBtnWheelClicked()
	_check("tap removes the tip", lobby._tip == null and lobby._arrow == null)
	me["ticket"] = 1
	lobby._syncWheelX()
	await get_tree().process_frame
	_check("no X when gems are short", lobby.ui("_imgWheel").get_node_or_null("textWheelX") == null)
	lobby.getAssistant()._onPetClicked()
	await get_tree().create_timer(0.8).timeout
	var lib := get_tree().current_scene.get_node_or_null(FishLibLayer.NODE_NAME) as FishLibLayer
	_check("assistant -> fish guide", lib != null and lib.getActiveTab() == FishConstant.FishLibTabIndex["Tutorial"])
	return _fail
