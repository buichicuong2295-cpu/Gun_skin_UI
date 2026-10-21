## Turtle wheel offline: I catch the turtle boss -> no gold yet (pending); INGAME_WHEEL_BOSS_MULTIPLE -> the wheel
## spins and stops on the drawn multiple (the slot under the needle), then the board and the gold; another player's
## turtle shows its board at once.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_turtle_wheel.gd [shot_dir]
extends Node

const T := RoomConstants.FishType
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var rm := RoomModule.getInstance()
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	var n := OrbitConfig.getOrbitById(107).size()
	room.addFishToWave({"hordeId": 3000, "fishId": T.WHEEL_BOSS, "orbitId": 107, "appearSecond": -n / 60.0 * 0.5,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}})
	await get_tree().create_timer(0.2).timeout
	var gold0: float = room.myGun.userInfo["gold"]
	room.onResponseFire({"userId": 1, "hordeId": 3000, "amountDead": 1, "reward": 10000, "goldBonus": 0, "gold": gold0 + 10000,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 0})
	_check("turtle gold pending", room.myGun.userInfo["gold"] == gold0 and room.getGoldPendingFromGacha() == 10000)
	var r := RoomPackets.WheelBossResultResponse.new()
	r.userID = 1
	r.reward = 50000
	r.multiples = [2, 3, 4, 5, 6, 8, 10, 20]
	r.multipleResult = 5
	r.boardId = 8
	rm.onWheelBossMultipleResponse(r)
	var wheel := room.getTurtleWheel()
	_check("wheel shown", wheel != null and wheel.visible)
	_check("multiples ordered (best at the top)", wheel.getMultiples()[0] == 20 and wheel.getMultiples().size() == 8)
	await get_tree().create_timer(2.0).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("turtle_wheel.png"))
	await get_tree().create_timer(5.0).timeout
	_check("stopped on x5", not wheel.visible and wheel.getMultiples()[wheel.getCurrentIndex()] == 5)
	_check("wheel reward text", wheel.getRewardText().replace(",", "").replace(".", "") == "50000")
	_check("turtle gold paid", room.myGun.userInfo["gold"] >= gold0 + 10000 and room.getGoldPendingFromGacha() == 0)
	# another player's turtle: the board right away
	r.userID = 2
	rm.onWheelBossMultipleResponse(r)
	_check("other player's board", room.get_children().any(func(c): return c is ShareBoard))
	room.queue_free()
	return _fail
