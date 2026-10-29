## Tracker (hồng tâm) on the crab jackpot: auto aim picks it when no fish is left to continue, a touch on it locks
## it, my locked bullets go through the fish and hit the jackpot, the lock drops once it is caught.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_jackpot_target.gd [shot_dir]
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
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	var info := JackpotInfo.getInstance()
	info.setSkin(JackpotInfo.SKIN.CRAB)
	info.setId(888)
	info.setTime(30)
	info.setReward(106540556640)  # a big reward: number + gold icon stay on one line
	info.setAppearTime(JackpotInfo.now() - 1)
	room.updateShowJackpot()
	await get_tree().create_timer(2.5).timeout
	var jp: JackpotCrab = room._jackpot
	_check("jackpot alive", jp != null and room.jackpotIsAvailableHit())
	if jp == null:
		room.queue_free()
		return _fail
	_check("jackpot answers as a target", jp.hordeId == 888 and jp.isValid() and jp.getPosAutoFire2() == jp.getTrackerPos())

	# auto aim (tracker on, no fish): the jackpot
	room.myGun.activeItemHongTam()
	room.autoSelectFishTarget()
	_check("auto aim: the jackpot", room.myGun.getFishTarget() == jp and room.typeAutoFire == RoomScene.AUTO_FIRE_TYPE.AUTO_AIM
		and jp.spriteHongTam != null and jp.spriteHongTam.visible)
	await get_tree().create_timer(0.3).timeout
	room._updateLineTargets()
	_check("aim line to the jackpot", room._lineFor(room.myGun._chair).visible)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("jackpot_target.png"))

	# a touch on the crab locks it, a touch far away does not hit it
	_check("touch on the crab", jp.isTouchOn(jp.getTrackerPos()) and not jp.isTouchOn(jp.getTrackerPos() + Vector2(0, 400)))

	# my locked bullet hits the jackpot (not the fish)
	var b := room.genBullet(room.myGun, jp.getTrackerPos(), true)
	_check("bullet locked on the jackpot", b.getFishTarget() == jp)
	var jpos := jp.getPos()
	b.posX = jpos.x
	b.posY = jpos.y
	b.catchable = false  # no fire packet
	room._checkJackpotCollision()
	_check("locked bullet hits the jackpot", not room.bullets.has(b))

	# caught: the lock drops on the next auto fire
	room.onResponseFire({"userId": 2, "hordeId": 888, "amountDead": 1, "reward": 1000000, "goldBonus": 0,
		"gold": 0, "exp": 0, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 0})
	await get_tree().create_timer(0.2).timeout
	room.autoFire(0.0)
	_check("lock dropped once caught", room.myGun.getFishTarget() != jp)
	room.queue_free()
	await get_tree().process_frame
	return _fail
