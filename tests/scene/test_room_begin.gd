## Entering the room offline: my position (black spotlight from my corner + guide arrow + "text_pos_me" toast), the
## freemode hint call-out over a fish every cooldown (level <= tutorialLimitedLevel), the unlocked-guns popup after
## a payment (RoomModule.saveUnlockGunPowers), the server setting my gun + super mode (INGAME_CHANGE_GUN),
## the suggested gun (LuckyStar), the LuckyStar gold count, event tokens / items flying to my seat.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_begin.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	room.checkForNew()
	_check("spotlight in my corner", room.imageInGame.get_node_or_null("flight") != null)
	_check("guide arrow + my position toast", room.imageBgr.get_node_or_null("guideline") != null
		and room.imageBgr.get_node_or_null("toastPosMe") != null)
	_check("hints on (level 12 <= 100)", room._hintRunning)
	if shots != "":
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("room_begin.png"))
	await get_tree().create_timer(2.6).timeout
	_check("spotlight gone", room.imageInGame.get_node_or_null("flight") == null
		and room.imageBgr.get_node_or_null("guideline") == null)
	# the hint every cooldown
	room.setHintCooldown(0.3)
	await get_tree().create_timer(0.5).timeout
	_check("hint call-out shown", room._hint != null and room._hint.visible and room._hint.text.text.begins_with(""))
	_check("hint text from HINT_n", room._hint != null and room._hint.text.text != "" and not room._hint.text.text.begins_with("HINT_"))
	room.stopUpdateHint()
	room.setForceHint("forced")
	room.showHint(null, "", 0.3)
	_check("forced hint", room._hint.text.text == "forced")
	await get_tree().create_timer(1.0).timeout
	_check("hint hides after its time", not room._hint.visible)
	# unlocked guns after a payment
	var rm := RoomModule.getInstance()
	var keep := rm.gunByLevel
	rm.setSaveUnlockGunPowers([100, 200])
	room.checkUnlockGuns()
	_check("unlocked guns popup", room.get_node_or_null("guiUnlockGun") is UnlockGunPopup)
	rm.saveUnlockGunPowers = []
	rm.gunByLevel = keep
	# INGAME_CHANGE_GUN (proto): power 50000 with modes [1, 5, 25] = gun power 10000 in x5 (the first mode under 10000)
	var keepGuns := rm.gunList
	var keepModes := rm.listSuperMode
	rm.gunList = [{"gunID": 0, "gunPower": 10}, {"gunID": 1, "gunPower": 10000}]
	rm.listSuperMode = [1, 5, 25]
	_check("gun power -> gun + mode", rm.gunPowerToGunInfo(50000)["gunId"] == 1 and rm.gunPowerToGunInfo(50000)["gunModeValue"] == 5
		and rm.gunPowerToGunInfo(100)["gunModeValue"] == 1)
	room.onUserChangeGunPower(1, 50000)
	_check("server sets my gun + super mode", room.myGun.gunId == 1 and room.myGun._superModeId == 1)
	# the lobby's suggested gun (LuckyStar play): taken at the zone info when open, else the toast
	rm.curGunChannel = [{"gunPower": 10, "isActive": true}, {"gunPower": 10000, "isActive": true}]
	room.onUserChangeGunPower(1, 10)
	rm.setGunPowerSuggest(10000)
	rm.autoChooseGun(1000, 50000)
	_check("suggested gun taken", room.myGun.gunId == 1 and rm.gunPowerSuggest == 0)
	rm.setGunPowerSuggest(777)
	rm.checkAndChangeGun(0, true)
	_check("closed suggested gun: toast", room.find_children("label", "Label", false, false).size() > 0 and rm.gunPowerSuggest == 0)
	rm.gunList = keepGuns
	rm.listSuperMode = keepModes
	rm.curGunChannel = []
	# LuckyStar gold: the gold label counts up to the new total
	var g0: float = room.myGun.userInfo["gold"]
	room.myGun.updateGoldFromLuckyStar(4500)
	await get_tree().create_timer(0.5).timeout
	var mid := room.myGun.labelGold.text
	await get_tree().create_timer(1.5).timeout
	_check("lucky star gold counts up", room.myGun.userInfo["gold"] == g0 + 4500 and not room.myGun.inEffectGold
		and mid != room.myGun.labelGold.text)
	_check("no lucky star icon without a quest", room.find_child("iconLuckyStar", true, false) == null)
	# event tokens / items collected in the room: icons fly to my avatar, "+N" there
	room.collectGuildLeagueTokens(5, Vector2(640, 360))
	room.collectCardCollectionBossFreeChestReward({"id": ItemConstants.ITEM_ID.GEM, "amount": 3})
	room.collectItem({"id": ItemConstants.ITEM_ID.SPEED_UP, "amount": 2})
	await get_tree().process_frame
	var flying := room.get_children().filter(func(c): return c is Sprite2D)
	_check("collect icons flying", flying.size() >= 3)
	if shots != "":
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("room_collect.png"))
	await get_tree().create_timer(2.5).timeout
	_check("collect icons arrived", room.get_children().filter(func(c): return c is Sprite2D).is_empty())
	_check("small item icon", ItemUtils.getItemImageSmall(ItemConstants.ITEM_ID.GEM) == "common_small_diamond.png")
	room.queue_free()
	return _fail
