## Spine jackpots (dragon palace / VIP gold / VIP platinum): appear, alive with the board, hit, caught into my cannon.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_jackpot_skins.gd [shot_dir]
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
	var S := JackpotInfo.SKIN
	for skin in [S.DRAGON, S.LION, S.TURTLE]:
		var nm: String = S.find_key(skin)
		var room := RoomScene.new()
		add_child(room)
		var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
		z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
		room.onZoneInfo(z)
		var info := JackpotInfo.getInstance()
		info.setSkin(skin)
		info.setId(888)
		info.setTime(30)
		info.setReward(2222222)
		info.setAppearTime(JackpotInfo.now() - 1)
		room.updateShowJackpot()
		await get_tree().create_timer(2.5).timeout
		var jp = room._jackpot
		_check("%s jackpot spine" % nm, jp is JackpotSpine and jp.getSpine() != null)
		_check("%s alive with its board" % nm, jp.isAlive() and jp._imgBoard.visible)
		jp.beHit(100)
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("jackpot_%s.png" % nm.to_lower()))
		room.onResponseFire({"userId": 1, "hordeId": 888, "amountDead": 1, "reward": 2222222, "goldBonus": 0,
			"gold": 50000 + 2222222, "exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 0})
		await get_tree().create_timer(0.2).timeout
		_check("%s caught" % nm, not jp.isAlive() and info.getId() == -1)
		room.queue_free()
		await get_tree().process_frame
	JackpotInfo.getInstance().setSkin(S.CRAB)
	return _fail
