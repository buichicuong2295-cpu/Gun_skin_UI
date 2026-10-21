## Interact items offline: INGAME_USE_ITEM of an INTERACT item -> the item flies from the sender to the receiver,
## the receiver gets the item gold, the sender pays.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_interact.gd [shot_dir]
extends Node

const ID := ItemConstants.ITEM_ID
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
	lobby._listGameItems = [{"itemId": ID.ROSE, "goldReceivedByChannel": 100}, {"itemId": ID.BRICK, "goldReceivedByChannel": 50},
		{"itemId": ID.CASH, "goldReceivedByChannel": 300}, {"itemId": ID.SHIT, "goldReceivedByChannel": 20}]
	var rm := RoomModule.getInstance()
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	await get_tree().create_timer(1.0).timeout
	var bob := room.getUserById(2)
	# I send a rose to bob
	var u := RoomPackets.CmdReceiveIngameUseItem.new()
	u.result = RoomPackets.USE_ITEM.SUCCESS
	u.itemId = ID.ROSE
	u.userId = 1
	u.toUserId = 2
	u.money = 49000
	rm.cmdReceiveIngameUseItem(u)
	_check("rose flying", room.imageBgr.get_children().any(func(c): return c is Sprite2D and c.name.begins_with("sprite")))
	_check("my gold after paying", room.myGun.userInfo["gold"] == 49000)
	await get_tree().create_timer(0.6).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("interact_rose.png"))
	await get_tree().create_timer(3.8).timeout
	_check("bob got the rose gold", bob.userInfo["gold"] == 9100)
	# bob throws a brick and cash at me
	u.userId = 2
	u.toUserId = 1
	u.money = 8000
	u.itemId = ID.BRICK
	rm.cmdReceiveIngameUseItem(u)
	await get_tree().create_timer(0.5).timeout
	_check("broken glass", room.imageBgr.get_children().any(func(c): return c is Sprite2D and c.texture == ResMgr.getFrame("bottle_splash.png")))
	u.itemId = ID.CASH
	rm.cmdReceiveIngameUseItem(u)
	await get_tree().create_timer(1.2).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("interact_cash.png"))
	await get_tree().create_timer(2.5).timeout
	_check("my gold got brick + cash", room.myGun.userInfo["gold"] >= 49000 + 50 + 300)
	_check("bob paid", bob.userInfo["gold"] == 8000)
	u.itemId = ID.SHIT
	rm.cmdReceiveIngameUseItem(u)
	await get_tree().create_timer(0.6).timeout
	_check("face mask emoticon", room.imageBgr.get_children().any(func(c): return c is Sprite2D and c.texture == ResMgr.getFrame("emo_17.png")))
	# tapping bob's avatar opens the interact popup (users row, item row, profile)
	rm.onPlayerProfileResponse({"userId": 2, "permanentSkins": [30001, 30002], "rankingMedal": {10022: 3}, "streakLevel": 7})
	bob.onBtnAvatarTouched()
	await get_tree().create_timer(0.5).timeout
	var pop := rm.guiUseItem
	_check("interact popup for bob", pop != null and pop.isShowing() and pop.getCurrentUserId() == 2)
	_check("users row: me + bob", pop._visibleAvatars().size() == 2)
	var bobAvatar = pop._visibleAvatars().filter(func(u): return u.getUserId() == 2)
	_check("bob's streak fire", bobAvatar.size() == 1 and bobAvatar[0].getStreakIcon().visible and bobAvatar[0].getStreakIcon().getNumber() == "7")
	_check("item row without the brick", pop.getItemRow().getItems().size() == 3)
	_check("profile skins + medals", pop.getProfileTab().getSkinCount() == 2 and pop.getProfileTab().getMedalCount() == 1)
	# free roses from GET_HORDES: 3 now, the next one 0.5 s away
	var rose = null
	for it in pop.getItemRow().getItems():
		if it.itemId == ID.ROSE:
			rose = it
	rm.guiUsingItemUpdateRoseAmount(3, SystemModule.getInstance().getTimeServer() / 1000.0 - 59.5)
	_check("free roses 3/9", rose != null and rose.getQuantity() == 3)
	await get_tree().create_timer(0.8).timeout
	_check("a free rose every minute", rose != null and rose.getQuantity() == 4 and rose.getRoseProgress() < 10)
	_check("items unlocked for bob", not pop._pnlLockItems.visible)
	# tap a medal / a skin: the hint bubble over the popup
	var tab = pop.getProfileTab()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = false
	(tab._medals[0].get_node("hintHit") as Control).gui_input.emit(click)
	await get_tree().create_timer(0.3).timeout
	_check("medal hint", pop.getHint() != null and pop.getHint().visible)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("interact_hint.png"))
	(tab._skins[0].get_node("hintHit") as Control).gui_input.emit(click)
	await get_tree().create_timer(0.3).timeout
	_check("skin hint by item id", pop.getHint().getCurrentItemID() == 30001)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("interact_popup.png"))
	# the big avatar: not a member -> the lock panel; as a member, browse to me and the interact popup follows
	if get_tree().current_scene == null:
		get_tree().current_scene = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
	var big := pop._openBigAvatar()
	await get_tree().create_timer(0.4).timeout
	_check("big avatar popup (locked)", big != null and (big.ui("_panelLock") as CanvasItem).visible)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("big_avatar.png"))
	big.hide_()
	await get_tree().create_timer(0.4).timeout
	var ms := MemberShipModule.getInstance()
	ms.data.setExpireTime(Time.get_unix_time_from_system() + 3600)
	big = pop._openBigAvatar()
	await get_tree().create_timer(0.4).timeout
	_check("member browses the room", big != null and not (big.ui("_panelLock") as CanvasItem).visible and big.getCurrentUserId() == 2)
	big._switchUser(1)
	_check("interact popup follows", big.getCurrentUserId() == 1 and pop.getCurrentUserId() == 1)
	big._switchUser(1)  # back to bob
	big.hide_()
	ms.data.setExpireTime(0)
	await get_tree().create_timer(0.4).timeout
	pop._switchUser(1)
	_check("switch to me: items locked", pop.getCurrentUserId() == 1 and pop._pnlLockItems.visible)
	pop.hide_()
	await get_tree().create_timer(0.4).timeout
	_check("popup hidden", not pop.isShowing())
	room.queue_free()
	return _fail
