## Client bots of the freemode room offline (bot-freemode): the server's random player (avatar answer for user -1)
## sits in a free seat with a gun, shoots fish, catches by the fish's hit rate (FIRE made up on the client: the fish
## flies to its cannon, its gold goes up), uses items, sends a rose to the other bot, and leaves when a real player
## joins.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_bot_freemode.gd [shot_dir]
extends Node

const T := RoomConstants.FishType
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _fishData(hordeId: int, fishId: int, orbitId: int, along: float) -> Dictionary:
	var n := OrbitConfig.getOrbitById(orbitId).size()
	return {"hordeId": hordeId, "fishId": fishId, "orbitId": orbitId, "appearSecond": -n / 60.0 * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}


func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 200 and pts[pts.size() / 2].distance_to(RoomUtil.WIN_SIZE * 0.5) < 200:
			return id
	return OrbitConfig.orbitList.keys()[0]


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var rm := RoomModule.getInstance()
	rm.myUserId = 1
	rm.gunList = [{"gunID": 0, "gunPower": 10}, {"gunID": 1, "gunPower": 20}, {"gunID": 2, "gunPower": 50}]
	rm.curGunChannel = [{"gunPower": 10, "isActive": true}, {"gunPower": 20, "isActive": true}, {"gunPower": 50, "isActive": true}]
	SystemModule.GAME_FUNCTION["USE_BOT_CLIENT"] = true
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 10, "level": 12}]
	room.onZoneInfo(z)
	_check("alone: 1 real player", room.getNumberRealUser() == 1)
	var mgr := BotFreemodeManager.getInstance()
	# the avatar answer for user -1 = a new bot
	var av := AvatarModule.ProfileAvatarResponse.new()
	av.userId = -1
	av.userName = "Bot Một"
	av.avatar = ""
	AvatarModule.getInstance().onGetAvatarResponse(av)
	var bot := mgr.getBotById(-1)
	var seat := room.getUserById(-1)
	_check("bot joined a free seat", bot != null and seat != null and seat.getBotId() == -1 and seat != room.myGun)
	_check("bot has a gun it can pay", bot != null and bot._currentGunPower in [10, 20, 50] and seat.userInfo["gunPower"] == bot._currentGunPower)
	_check("still 1 real player", room.getNumberRealUser() == 1)
	bot.setActionWeight(BotConstants.ACTION_IDLE, 1)  # no random leave while testing
	# a fish on the table; the bot shoots it
	var orbit := _orbitAcrossTable()
	room.addFishToWave(_fishData(5001, T.FISH_NEMO, orbit, 0.5))
	await get_tree().create_timer(1.7).timeout
	_check("bot live", bot.isLive())
	var shots0 := bot.getGold()
	var sawBullet := [false]
	var spy := func():
		if room.bullets.any(func(b): return b.botId == -1 and b.power == bot._currentGunPower):
			sawBullet[0] = true
	get_tree().process_frame.connect(spy)
	bot._forceAction(BotConstants.ACTION_FISH_SHOOT, 0.0)
	await get_tree().create_timer(1.5).timeout
	get_tree().process_frame.disconnect(spy)
	_check("bot shoots (bullets, gold paid)", sawBullet[0] and bot.getGold() < shots0)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("bot_shoot.png"))
	# a catch on the client: hit rate 1 -> always; the fish flies to the bot's cannon, its gold goes up
	var fish := room.fishManager.getFishByHordeId(5001)
	if fish == null:
		room.addFishToWave(_fishData(5001, T.FISH_NEMO, orbit, 0.5))
		await get_tree().create_timer(0.2).timeout
		fish = room.fishManager.getFishByHordeId(5001)
	fish.setScaleFactor(3, 1)
	bot.setActionWeight(BotConstants.ACTION_IDLE, 1)
	var g0 := bot.getGold()
	mgr.onBulletBotCollision(5001, 20, -1)
	await get_tree().create_timer(0.3).timeout
	_check("bot caught the fish", room.fishManager.getFishByHordeId(5001) == null and is_equal_approx(bot.getGold(), g0 + 60))
	# a fish the bot may not catch (boss) and a fish without a hit rate: nothing
	room.addFishToWave(_fishData(5002, T.LION, orbit, 0.4))
	room.addFishToWave(_fishData(5003, T.FISH_NEMO, orbit, 0.45))
	await get_tree().create_timer(0.2).timeout
	mgr.onBulletBotCollision(5002, 20, -1)
	mgr.onBulletBotCollision(5003, 20, -1)
	await get_tree().create_timer(0.2).timeout
	_check("no catch: boss / no hit rate", room.fishManager.getFishByHordeId(5002) != null and room.fishManager.getFishByHordeId(5003) != null)
	# items: x2 exp on the bot's seat
	LobbyModule.getInstance()._inventoryItemsMap[ItemConstants.ITEM_ID.X2EXP] = {"itemId": ItemConstants.ITEM_ID.X2EXP, "time": 5}
	bot._activateItem(ItemConstants.ITEM_ID.X2EXP)
	_check("bot uses x2 exp", bot.isUsingItem(ItemConstants.ITEM_ID.X2EXP))
	# a second bot; the first sends it a rose
	av.userId = -2
	av.userName = "Bot Hai"
	AvatarModule.getInstance().onGetAvatarResponse(av)
	var bot2 := mgr.getBotById(-2)
	bot2.setActionWeight(BotConstants.ACTION_IDLE, 1)
	_check("second bot", bot2 != null and room.getUserById(-2) != null and mgr.getOtherBot(-1) == bot2)
	var g2 := bot2.getGold()
	bot.sendItemInteract()
	await get_tree().create_timer(2.5).timeout
	_check("rose to the other bot", bot.sendItemCount == 1 and room.getUserById(-2).userInfo["gold"] >= g2)
	# a real player joins: the bots leave
	room.updateUserInRoom({"userId": 7, "seat": room.getFreeSeat() if room.getFreeSeat() != null else RoomUtil.CHAIR.TOP_LEFT,
		"gold": 1000, "gunPower": 10, "level": 5, "userName": "real"})
	_check("2 real players", room.getNumberRealUser() == 2)
	await get_tree().create_timer(6.0).timeout
	_check("bots left", not mgr.hasBot() and room.getUserById(-1) == null and room.getUserById(-2) == null)
	SystemModule.GAME_FUNCTION.erase("USE_BOT_CLIENT")
	room.queue_free()
	return _fail
