## Lion offline: caught -> its board, flies to my extra gun slot, activation effect, roar + AOE loop; fish caught by
## the lion (FIRE with lionHordeId / INGAME_LION_AOE) fly into it and count on its board (not my gold); SKILL_UPDATE
## sets the board; the LION_AOE end makes it leave and BOARD_INFO (lion) pays me.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_lion.gd [shot_dir]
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
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	room.myGun.isMine = true
	await get_tree().create_timer(1.0).timeout  # the seat moves in
	var orbitId := _orbitAcrossTable()
	room.addFishToWave(_fishData(2500, T.LION, orbitId, 0.5))
	for i in 3:
		room.addFishToWave(_fishData(2510 + i, [T.FISH_NEMO, T.FISH_CACHIM, T.FISH_RUA][i], orbitId, 0.35 + 0.1 * i))
	await get_tree().create_timer(0.3).timeout
	var lion := room.fishManager.getFishByHordeId(2500) as Lion
	_check("lion spawned", lion != null and lion.spineEffect != null)
	var gold0: float = room.myGun.userInfo["gold"]
	room.onResponseFire({"userId": 1, "hordeId": 2500, "amountDead": 1, "reward": 7000, "goldBonus": 0, "gold": gold0 + 7000,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 0})
	room.activeBossSkill(RoomConstants.BuffId.LION_AOE, 1, 20)
	_check("lion active for me", room.getLionActiveByUserId(1) == lion and lion.isActiveSkill() and room.myGun.getExtraGunLion() == lion)
	_check("gold not paid yet", room.myGun.userInfo["gold"] == gold0)
	await get_tree().create_timer(0.5).timeout
	_check("lion board", lion._imgBoard != null and lion._txtCoin != null and lion.getBoardText().contains("7"))
	await get_tree().create_timer(3.5).timeout  # flight (1 s) + EffectActiveLion (~2.6 s)
	_check("roar + AOE loop", lion._aoeTimer >= 0 and lion._animFrames.size() == Lion.ROAR_FRAMES)
	# the caught lion (and its board) draws over the seats: a board next to a big gold panel is not hidden under it
	var order := preload("res://tests/scene/test_room_overlay_order.gd")
	var goldPanel: CanvasItem = room.myGun.ui("imageBgUserInRoom")
	_check("lion board over my gold panel (z %d / %d)" % [order.effectiveZ(lion._imgBoard), order.effectiveZ(goldPanel)],
		order.drawnOver(lion._imgBoard, goldPanel))
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("lion.png"))
		# the board moved onto the gold panel for a moment: the overlap the order above decides
		var boardPos: Vector2 = lion._imgBoard.global_position
		lion._imgBoard.global_position = room.myGun.labelGold.get_global_rect().get_center()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("lion_over_gold.png"))
		lion._imgBoard.global_position = boardPos
	# a fish the lion kills
	room.onResponseFire({"userId": 1, "hordeId": 2510, "amountDead": 1, "reward": 300, "goldBonus": 0, "gold": gold0 + 7300,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 2500})
	_check("fish into the lion", room.fishManager.getFishByHordeId(2510) == null and lion.getGold() == 7300)
	room.receiveLionAOE(1, 2500, [{"hordeId": 2511, "reward": 200}])
	_check("AOE kill counted", lion.getGold() == 7500 and room.fishManager.getFishByHordeId(2511) == null)
	# the jackpot crab caught by the lion: bubble into the lion, its gold on the lion board
	var jinfo := JackpotInfo.getInstance()
	jinfo.setId(778)
	jinfo.setTime(60)
	jinfo.setReward(1000)
	jinfo.setAppearTime(JackpotInfo.now() - 1)
	room.updateShowJackpot()
	await get_tree().create_timer(1.5).timeout
	room.onResponseFire({"userId": 1, "hordeId": 778, "amountDead": 1, "reward": 500, "goldBonus": 0, "gold": gold0,
		"exp": 0, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 2500})
	_check("jackpot into the lion", room._jackpot != null and not room._jackpot.isAlive() and jinfo.getId() == -1
		and lion.getGold() == 8000 and room.myGun.userInfo["gold"] == gold0)
	_check("my gold still without the lion", room.myGun.userInfo["gold"] == gold0)
	var su := RoomPackets.IngameSkillUpdateResponse.new()
	su.userId = 1
	su.skillType = RoomConstants.BuffId.LION_AOE
	su.value = 9000
	rm.cmdReceiveSkillUpdate(su)
	_check("skill update sets the board", lion.getGold() == 9000)
	# the buff ends: the lion leaves, the board pays
	room.deactiveBossSkill(RoomConstants.BuffId.LION_AOE, 1, 2500)
	var bi := RoomPackets.BoardInfoResponse.new()
	bi.userID = 1
	bi.fishID = T.LION
	bi.boardType = RoomModule.BOARD_TYPE.LION
	bi.reward = 9000
	bi.totalGold = gold0 + 9000  # the server total after the board
	Lion.caughtGifts = [{"id": ItemConstants.ITEM_ID.FREEZE, "amount": 2}]
	var freeze0 := ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.FREEZE)
	rm.onBoardInfoResponse(bi)
	_check("lion board gold", room.myGun.userInfo["gold"] >= gold0 + 9000)
	await get_tree().create_timer(4.0).timeout  # the board (3 s) then the gifts
	_check("lion gifts to me", ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.FREEZE) == freeze0 + 2)
	Lion.caughtGifts = []
	await get_tree().create_timer(0.6).timeout
	_check("lion gone", not is_instance_valid(lion) and room.getLionActiveByUserId(1) == null and room.myGun.getExtraGunLion() == null)
	# a player joins with LION_AOE on: their lion comes back on their extra gun slot (updateSkill); reborn badge
	room.updateUserInRoom({"userId": 2, "seat": RoomUtil.CHAIR.TOP_LEFT, "gold": 1000, "gunPower": 1, "level": 5,
		"skillType": RoomConstants.BuffId.LION_AOE, "regeneratesCount": 3, "userName": "p2"})
	await get_tree().create_timer(0.8).timeout
	var u2 := room.getUserById(2)
	var lion2 := room.getLionActiveByUserId(2)
	_check("rejoin lion", lion2 != null and lion2.getUserOwner() == 2 and u2 != null and u2.hasSkill(RoomConstants.BuffId.LION_AOE))
	_check("reborn badge", u2 != null and is_instance_valid(u2._imgRank))
	room.updateUserInRoom({"userId": 3, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 1000, "gunPower": 1, "level": 5,
		"skillType": RoomConstants.BuffId.PHOENIX, "userName": "p3"})
	_check("rejoin phoenix", room.getUserById(3) != null and room.getUserById(3).havePhoenixBuff())
	if shots != "":
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("lion_rejoin.png"))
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


func _fishData(hordeId: int, fishId: int, orbitId: int, along: float) -> Dictionary:
	var n := OrbitConfig.getOrbitById(orbitId).size()
	return {"hordeId": hordeId, "fishId": fishId, "orbitId": orbitId, "appearSecond": -n / 60.0 * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}
