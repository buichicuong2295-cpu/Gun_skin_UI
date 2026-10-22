## Thunder cat offline: caught -> waits; INGAME_SKILL THUNDER_CAT_SKILL -> "catch" animation, every fish stunned
## (still, fast animation) and the stunned list sent; INGAME_THUNDER_CAT_SKILL -> gold, the board, the stunned fish
## fly to my cannon, the shock ends.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_thunder_cat.gd [shot_dir]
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
	LobbyModule.getInstance()._data["ANTI_BOMB_FISH_IDS"] = [T.FISH_CADUOI]  # CONSTANTS: the ray is protected
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	room.myGun.isMine = true
	var orbitId := _orbitAcrossTable()
	room.addFishToWave(_fishData(2300, T.THUNDER_CAT, orbitId, 0.5))
	for i in 4:
		room.addFishToWave(_fishData(2310 + i, [T.FISH_NEMO, T.FISH_CACHIM, T.FISH_RUA, T.FISH_CADUOI][i], orbitId, 0.3 + 0.1 * i))
	await get_tree().create_timer(0.3).timeout
	var cat := room.fishManager.getFishByHordeId(2300)
	_check("thunder cat spawned", cat is ThunderCat and cat.spineSkin != null)
	var gold0: float = room.myGun.userInfo["gold"]
	room.onResponseFire({"userId": 1, "hordeId": 2300, "amountDead": 1, "reward": 5000, "goldBonus": 0, "gold": gold0 + 5000,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0})
	_check("cat waits for the skill", is_instance_valid(cat) and room._caughtThunderCats.has(cat) and room.fishManager.getFishByHordeId(2300) == null)
	var c := RoomPackets.CmdReceiveIngameSkill.new()
	c.skillType = RoomConstants.BuffId.THUNDER_CAT_SKILL
	c.isActive = true
	c.userId = 1
	rm.onBuffResponse(c)
	var nemo := room.fishManager.getFishByHordeId(2310)
	_check("cat catch animation", (cat as ThunderCat).playedAnimShock and cat.spineSkin.get_animation_state().get_current(0).get_animation().get_name() == "catch")
	_check("stunned list = 3 fish (the ray is anti-shock)", (cat as ThunderCat).catchFishes.size() == 3 and not (cat as ThunderCat).catchFishes.has(2313))
	_check("anti-shock ray not stunned", not room.fishManager.getFishByHordeId(2313).isShocked())
	_check("fish shocked", nemo.isShocked() and nemo.blockMove)
	var p0 := nemo.position
	await get_tree().create_timer(0.5).timeout
	_check("shocked fish hold still", nemo.position == p0)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("thunder_cat.png"))
	await get_tree().create_timer(0.5).timeout
	_check("cat flies to the cannon", not is_instance_valid(cat) or cat.isDead)
	var r := RoomPackets.IngameThunderCatSkillResponse.new()
	r.result = 1
	r.userId = 1
	r.deadFishList = [{"hordeId": 2310, "reward": 100, "dead": 1}, {"hordeId": 2311, "reward": 200, "dead": 1}]
	r.totalReward = 300
	var g1: float = room.myGun.userInfo["gold"]
	room.receiveThunderCatShockMsg(r.userId, r.deadFishList, r.totalReward, 0)
	_check("cat gold", room.myGun.userInfo["gold"] >= g1 + 300)
	await get_tree().create_timer(3.8).timeout  # board at 1.2 s, flights from +0.4 s every 1 s
	_check("stunned fish caught", room.fishManager.getFishByHordeId(2310) == null and room.fishManager.getFishByHordeId(2311) == null)
	_check("caught cat freed after its catch effect", not is_instance_valid(cat))
	await get_tree().create_timer(0.8).timeout
	var left := room.fishManager.getFishByHordeId(2312)
	_check("the ray raised its shield", room.fishManager.getFishByHordeId(2313).hasShield())
	_check("shock over", left != null and not left.isShocked() and not left.blockMove)
	LobbyModule.getInstance()._data.erase("ANTI_BOMB_FISH_IDS")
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
