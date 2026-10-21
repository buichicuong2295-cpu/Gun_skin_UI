## Room types offline: the VIP gold / VIP platinum / aquarium / dragon palace rooms (map-saga/view/room) differ by
## background, scales and room type; the VIP room closes at the KICK_ROOM_VIP time (the leave confirm pops).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_variants.gd [shot_dir]
extends Node

const S := ScreenMgr.SCREEN_ID
const RT := RoomConstants.ROOM_TYPE
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var cases := [[S.ROOM_NORMAL, 0, 0.8, 0.9, RT.NORMAL], [S.ROOM_VIP, 5, 0.8, 0.9, RT.VIP_GOLD],
		[S.ROOM_VIP_ROYAL, 8, 0.8, 0.9, RT.VIP_GOLD], [S.ROOM_AQUARIUM, 6, 0.8, 0.8, RT.AQUARIUM],
		[S.ROOM_DRAGON_PALACE, 7, 0.9, 0.9, RT.DRAGON_PALACE]]
	for c in cases:
		var r := RoomScene.createForScreen(c[0])
		_check("room %d: bgr %d, scales, type" % [c[0], c[1]], r.getDefaultBgrIndex() == c[1] and is_equal_approx(r.getMapElementScale(), c[2])
			and is_equal_approx(r.getUserHudScale(), c[3]) and r.getRoomType() == c[4])
		r.free()
	# the dragon palace room on screen, then a VIP room closing in 0.5 s
	var dp := RoomScene.createForScreen(S.ROOM_DRAGON_PALACE)
	add_child(dp)
	await get_tree().create_timer(0.5).timeout
	_check("dragon palace background", dp.firstBackground != null and dp.firstBackground.lastIndex == 7)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.starInRoom = 3
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	dp.onZoneInfo(z)
	await get_tree().process_frame
	_check("star board: 3 stars", dp.getChannel() == 3 and dp.ui("imageStarLevelBg").visible and dp.nodeStar != null 		and (dp.nodeStar.get_node("labelStarNum") as Label).text == "3")
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("room_dragon_palace.png"))
	dp.queue_free()
	await get_tree().process_frame
	# a background skin I own and wear (7003, backgroundIndex 3) replaces the room's background
	var mine := ItemSet.getMine()
	ItemsManager.getInstance().addItemInventory(7003, ItemData.create(7003, 1, -1), true)
	mine.addFishSkin(ItemData.create(7003, 1, -1))
	var skinned := RoomScene.createForScreen(S.ROOM_NORMAL)
	add_child(skinned)
	await get_tree().process_frame
	_check("background skin worn", skinned.firstBackground != null and skinned.firstBackground.lastIndex == 2)
	skinned.queue_free()
	mine.useFishSkinDefault(RoomConstants.FishType.BACKGROUND)
	ItemsManager.getInstance()._inventoryItems.erase(7003)
	await get_tree().process_frame
	if get_tree().current_scene == null:
		get_tree().current_scene = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
	var vip := RoomScene.createForScreen(S.ROOM_VIP)
	add_child(vip)
	# a dragon in a VIP room carries the DragonAnim_ effect (not in the normal room)
	var orbitN := OrbitConfig.getOrbitById(OrbitConfig.orbitList.keys()[0]).size()
	var dragonData := {"hordeId": 901, "fishId": RoomConstants.FishType.DRAGON, "orbitId": OrbitConfig.orbitList.keys()[0],
		"appearSecond": -orbitN / 60.0 * 0.5, "transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}
	vip.addFishToWave(dragonData)
	var vipDragon: Fish = vip.fishManager.getFishByHordeId(901)
	_check("VIP room dragon effect", vipDragon != null and vipDragon._spriteEffectBuff != null)
	vip.setLeaveTime(Time.get_unix_time_from_system() + 0.5)
	await get_tree().create_timer(0.9).timeout
	_check("VIP room closes: the leave confirm", get_tree().current_scene.find_child("leave_zone", true, false) != null)
	var normal := RoomScene.createForScreen(S.ROOM_NORMAL)
	normal.setLeaveTime(Time.get_unix_time_from_system() + 0.1)
	_check("a normal room ignores the VIP leave time", normal._leaveTime == 0)
	normal.free()
	var pop := get_tree().current_scene.find_child("leave_zone", true, false)
	if pop:
		pop.queue_free()
	# INGAME_KICK_ROOM_VIP: the VIP buy popup (null offline: no VIP data) + the room closes at that time
	vip._leaveTime = 0
	RoomModule.getInstance().cmdReceiveRoomVipKick(int(Time.get_unix_time_from_system()) + 60)
	await get_tree().process_frame
	_check("VIP kick: the leave time", vip._leaveTime > 0)
	for n in get_tree().root.find_children("*", "", true, false):
		if n is VipBuyPopup or n.name == "PopupUnavailable":
			n.queue_free()
	vip.queue_free()
	return _fail
