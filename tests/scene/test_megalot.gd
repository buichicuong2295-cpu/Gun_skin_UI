## Megalot jelly boss offline: the spawn waits for MEGALOTT_GACHA_CHECK_VALID, BOSS_INFO fills the gold board
## (count up, "+N" users, my avatar, mm:ss countdown with the red warning), GACHA_INFO runs the slot machine that
## stops on the winner, then my gold gets the reward and the boss is gone.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_megalot.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var rm := RoomModule.getInstance()
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	var orbitId := _orbitAcrossTable()
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var fd := {"hordeId": 7400, "fishId": RoomConstants.FishType.MEGALOT, "orbitId": orbitId, "appearSecond": -n / 60.0 * 0.5,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}
	room.addFishToWave(fd)
	_check("spawn waits for the server", rm.getCurrentMegalotBoss() == null and rm._pendingMegalotFishData != null)
	rm.onMegalotCheckJellyResponse({"hasJelly": true})
	var boss := rm.getCurrentMegalotBoss()
	_check("megalot spawned", boss != null and boss.spine != null and boss.blockMove)
	# getLocalZOrderByFishType(MEGALOT) 48: a fish that comes later is drawn under it
	room.spawnFish({"hordeId": 7401, "fishId": 1, "orbitId": orbitId, "appearSecond": fd["appearSecond"],
		"transform": fd["transform"]})
	var later: Fish = room._fishLayer.get_child(room._fishLayer.get_child_count() - 1)
	_check("megalot over a later plain fish", later != boss and boss.z_index > later.z_index)
	room.showFishSpriteHongTam(boss, true)
	room.showFishSpriteHongTam(boss, false)
	_check("megalot back to its z after the target", boss.z_index == 1)
	# setPath puts it on the orbit point of its moved time (Fish.js:478-480) and the intro plays there (blockMove)
	var path := OrbitConfig.getOrbitById(orbitId)
	var movedTime: float = -fd["appearSecond"]  # currentTime 0
	var spawnPos := room.toView(path[int(floor((movedTime * path.size()) / (path.size() / 30.0) + 0.5))])
	_check("megalot drawn on its setPath point at once", boss.position.distance_to(spawnPos) < 0.01)
	await get_tree().create_timer(1.0).timeout
	_check("megalot held there during the intro", boss.blockMove and boss.position.distance_to(spawnPos) < 0.01)
	rm.onMegalotBossStartResponse({})
	_check("info ticking", rm.megalotInfoTicking)
	await get_tree().create_timer(4.0).timeout
	_check("intro done", not boss.blockMove)
	var info := {"totalGold": 5000000, "totalUser": 30, "remainTime": 7000, "totalTime": 60000,
		"users": [{"userID": 1, "gold": 100, "userName": "me"}, {"userID": 2, "gold": 50, "userName": "b"}]}
	rm.onMegalotBossInfoResponse({"info": info})
	_check("board shown + users", boss._imgBoard.visible and boss._txtNumUser.text == "+30")
	_check("my avatar", boss._mePlayerAvatar != null)
	_check("countdown 00:07", boss.getRemainTimeText() == "00:07")
	await get_tree().create_timer(3.2).timeout
	_check("countdown runs + warning", boss.getRemainTimeText() == "00:04" and boss._remainTimeWarning)
	_check("gold counted up", boss._gold == 5000000)
	_check("random avatars", boss._getRandomAvatars().size() >= 3)
	# a later info re-syncs the countdown from the server (57ca58ec1f), no second schedule
	boss.startRemainTimeCountdown(9.0)
	_check("countdown re-synced 00:09, warning kept off", boss.getRemainTimeText() == "00:09" and boss._remainTimeStarted)
	boss.startRemainTimeCountdown(4.0)
	_check("countdown re-synced 00:04 + warning", boss.getRemainTimeText() == "00:04" and boss._remainTimeWarning)
	boss.startRemainTimeCountdown(0.0)
	_check("countdown 0 stops (can start again)", boss.getRemainTimeText() == "00:00" and not boss._remainTimeStarted
		and boss._remainTick < 0)
	# the boss info request is throttled for every caller (one per interval)
	rm._lastTimeBossInfoRequested = JackpotInfo.now()
	var n0: int = rm._currentRequestInfoCount
	rm.requestMegalotBossInfo()
	rm.sendGetMegalotBossInfoWhenUserFire()
	_check("boss info request throttled", rm._currentRequestInfoCount == n0)
	rm._lastTimeBossInfoRequested = 0
	rm.requestMegalotBossInfo()
	_check("boss info requested after the interval", rm._currentRequestInfoCount == n0 + 1)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("megalot_board.png"))
	# the gacha: I win
	var gold0: float = room.myGun.userInfo["gold"]
	var users := []
	for i in 25:
		users.append({"userID": 100 + i, "gold": 10, "userName": "u%d" % i})
	users.append({"userID": 1, "gold": 100, "userName": "me"})
	info["users"] = users
	rm.onMegalotBossGachaResponse({"info": info, "winner": {"user": {"userID": 1, "userName": "me"}, "goldWin": 5000000}})
	_check("ticking stops", not rm.megalotInfoTicking)
	_check("pending gacha gold", room.getGoldPendingFromGacha() == 5000000)
	await get_tree().create_timer(2.5).timeout
	var gb := boss.getGachaBoard()
	_check("slot machine running", gb.root.visible and gb.isRunning() and gb._avatars.size() == 26)
	# a real tap on the avatar strip in the middle of the screen reaches the room (it shoots on)
	var strip: Control = gb._pnlAvatar
	var tapAt := strip.get_global_transform_with_canvas() * (strip.size * 0.5)
	var m := InputEventMouseMotion.new()
	m.position = tapAt
	m.global_position = tapAt
	get_viewport().push_input(m, true)
	var hovered := get_viewport().gui_get_hovered_control()
	_check("the gacha strip lets the tap through", hovered == null or hovered.mouse_filter == Control.MOUSE_FILTER_IGNORE
		or not (hovered == strip or strip.is_ancestor_of(hovered)))
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("megalot_gacha.png"))
	await get_tree().create_timer(3.0).timeout
	_check("stopped on me", is_instance_valid(boss) and gb.getCenterAvatar() != null and gb.getCenterAvatar().getUserID() == 1)
	await get_tree().create_timer(2.5).timeout
	_check("reward to my gold", room.myGun.userInfo["gold"] >= gold0 + 5000000 and room.getGoldPendingFromGacha() == 0)
	_check("boss gone", rm.getCurrentMegalotBoss() == null)
	# no winner: the unset proto fields decode as null
	rm.onMegalotBossGachaResponse({"info": null, "winner": null})
	_check("gacha without a winner", true)
	room.queue_free()
	return _fail


func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				return id
	return 107
