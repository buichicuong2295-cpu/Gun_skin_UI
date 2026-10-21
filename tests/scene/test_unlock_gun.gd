## UnlockGunPopup offline: a level up that reaches the level of locked guns shows them (ribbon timeline, the guns pop
## one by one), the popup hides itself after n * 0.3 + 2.5 s into my seat and my gun list red dot shows.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_unlock_gun.gd [shot_dir]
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
	var rm := RoomModule.getInstance()
	rm.updateGunByLevel({1: 1, 10: 5, 20: 13, 50: 13, 100: 20, 200: 30})
	_check("next locked gun 20", rm.getNextGunPowerUnlock() == 20 and rm.getNextGunLevelUnlock() == 13)
	_check("locked guns", rm.getListGunPowerLock().size() == 4)
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	room.myGun.isMine = true
	room.myGun.ui("imageReddotGun").visible = false
	var lu := RoomPackets.CmdReceiveIngameLevelUp.new()
	lu.isIngame = true
	lu.userId = 1
	lu.newLevel = 13
	rm.cmdReceiveIngameLevelUp(lu)
	var popup := rm.guiUnlockGun
	_check("unlock popup", popup != null and popup.get_parent() == room)
	_check("2 guns (20, 50)", popup.getGuns().map(func(g): return g.gunPower) == [20, 50])
	_check("next locked gun now 100", rm.getNextGunPowerUnlock() == 100)
	await get_tree().create_timer(1.4).timeout
	_check("guns shown", popup.getGuns().all(func(g): return g.visible))
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("unlock_gun.png"))
	await get_tree().create_timer(2.6).timeout
	_check("popup gone into the seat", not is_instance_valid(popup))
	_check("gun red dot", room.myGun.ui("imageReddotGun").visible)
	# a level that opens nothing new: no popup
	lu.newLevel = 14
	rm.cmdReceiveIngameLevelUp(lu)
	_check("no popup at 14", rm.guiUnlockGun == null)
	room.queue_free()
	return _fail
