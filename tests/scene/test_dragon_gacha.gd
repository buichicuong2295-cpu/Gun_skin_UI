## Dragon gacha offline: I catch an element dragon -> gold pending; INGAME_DRAGON_WHEEL -> the dragon spine, the aura
## jumps over the 5 multipliers and stops on the drawn one, then my gold.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_dragon_gacha.gd [shot_dir]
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
	var n := OrbitConfig.getOrbitById(107).size()
	room.addFishToWave({"hordeId": 6600, "fishId": T.WOOD_DRAGON, "orbitId": 107, "appearSecond": -n / 60.0 * 0.5,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}})
	await get_tree().create_timer(0.2).timeout
	var gold0: float = room.myGun.userInfo["gold"]
	room.onResponseFire({"userId": 1, "hordeId": 6600, "amountDead": 1, "reward": 20000, "goldBonus": 0, "gold": gold0 + 20000,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 0})
	_check("dragon gold pending", room.myGun.userInfo["gold"] == gold0 and room.getGoldPendingFromGacha() == 20000)
	var r := RoomPackets.WheelDragonResultResponse.new()
	r.userID = 1
	r.reward = 300000
	r.multiples = [100, 300, 200, 500, 150]
	r.multipleResult = 200
	r.boardId = 13
	r.fishId = T.WOOD_DRAGON
	rm.onWheelDragonMultipleResponse(r)
	var g := room.getDragonGacha()
	_check("gacha shown", g != null and g.visible and g._spine != null)
	_check("biggest multiple on top", g._txtX[0].text == "x500")
	# Cocos BlendFunc 770/1 of the layouts (csd2tscn CanvasItemMaterial): the choose aura lights glow additively
	var light: CanvasItem = g._chooses[0].ui("_aura_light_1") if g._chooses.size() > 0 else null
	var lightMat := light.material as CanvasItemMaterial if light else null
	_check("_aura_light_1 additive", lightMat != null and lightMat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD)
	var frameMat := g._frame2.material as CanvasItemMaterial
	_check("_frame2 additive", frameMat != null and frameMat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD)
	# mid-roll moments: the aura jumping over the multipliers
	for i in 4:
		await get_tree().create_timer(0.75).timeout
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("dragon_gacha_%d.png" % i))
	var waited := 0.0
	while g.visible and waited < 10.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	_check("stopped on x200", not g.visible and g.getResultMultiple() == "x200")
	_check("dragon gold paid", room.myGun.userInfo["gold"] >= gold0 + 20000 and room.getGoldPendingFromGacha() == 0)
	var boards := room.get_children().filter(func(c): return c is ShareBoard and c.boardClass == "Dragon5Board")
	_check("Dragon5Board (wood big)", boards.size() == 1)
	await get_tree().create_timer(0.8).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("dragon5_board.png"))
	room.queue_free()
	return _fail
