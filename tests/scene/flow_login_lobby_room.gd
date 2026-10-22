## End-to-end on the dev server: boot Main -> LOGIN -> login by id -> LOBBY -> Play -> ROOM (fish arrive) -> Esc -> LOBBY.
## Needs network + config_env.json (sandbox). Skipped (OK) when config_env.json is missing or points to live.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/flow_login_lobby_room.gd [shot_dir]
## (screenshots only with a window, i.e. without --headless)
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## mouse drag through the viewport (GUI first, then _unhandled_input), positions in viewport space
func _drag(from: Vector2, to: Vector2) -> void:
	var vp := get_viewport()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	vp.push_input(press, true)
	for i in range(1, 11):
		await get_tree().process_frame
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, i / 10.0)
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(m, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.position = to
	vp.push_input(release, true)


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	add_child(load("res://scenes/main.tscn").instantiate())

	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 20.0))
	var login: LoginScene = get_tree().current_scene
	_check("ID login button visible", login._ccs.visible and login._ccs.ui("_btnIDLogin").visible)
	await _shot("1_login")
	login._popupIDLogin()
	await get_tree().create_timer(0.5).timeout
	await _shot("2_id_login")
	login._idLoginLayer._editbox.text = str(GC.LOGIN_USER_ID if GC.LOGIN_USER_ID > 0 else 7)
	login._idLoginLayer._onBtnLoginClicked()

	_check("lobby after login", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	if not get_tree().current_scene is LobbyLayer:
		return _fail
	var lobby: LobbyLayer = get_tree().current_scene
	var info := LobbyModule.getInstance().getMyUserInfo()
	_check("lobby shows user", (lobby.ui("_txtUserID") as HtmlText).getPlainString().strip_edges() == "ID:  %d" % info["userId"])
	_check("lobby shows gold", (lobby.ui("_txtAmountGold") as Label).text == MeowUtils.formatNumber(info["gold"], 9, true))
	# inventory (INVENTORY_LIST) and item skill times (ITEM_CONSTANT_INFO)
	_check("inventory received", await _waitFor(func(): return LobbyModule.getInstance()._receivedInventory, 5.0))
	_check("item skill info received", await _waitFor(func(): return not LobbyModule.getInstance()._inventoryItemsMap.is_empty(), 5.0))
	var freemode := ItemsManager.getInstance().getItemsInventoryByCategory(ItemConstants.CATEGORY.FREEMODE, true)
	print("  freemode items: ", freemode.map(func(d): return "%d x%d (time %s)" % [d.getId(), d.getAmount(),
		LobbyModule.getInstance().getInventoryItem(d.getId()).get("time")]))
	# the lobby's auto popups (first enter: event 25, check-in, expired items, ...) would cover the carousel
	await get_tree().create_timer(1.5).timeout  # (checkPopups runs 0.5 s after the lobby shows)
	lobby._funcsQueue.clear()
	for c in get_tree().current_scene.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().process_frame
	# map saga carousel: one button per available map, the current one selected after the first changeMap
	_check("map saga buttons", lobby._mapBtns.size() == MapSagaUtils.getMapIds().size() and lobby._mapBtns.size() >= 1)
	await get_tree().create_timer(0.5).timeout
	print("maps=%s current=%d active=%d trial=%d" % [lobby._mapIds, lobby._currentMapId,
		MapSagaModule.getInstance().getActiveMapId(), MapSagaModule.getInstance().getTrialMapId()])
	_check("current map is in the carousel", lobby._mapIds.has(lobby._currentMapId))
	await _shot("3_lobby")
	if lobby._mapIds.size() > 1:
		# tap the next map: carousel rotates, background follows
		var next: int = lobby._getMapAfter()
		lobby._onBtnMapClicked(next)
		await get_tree().create_timer(0.6).timeout
		_check("tap map -> selected", lobby._currentMapId == next)
		await _shot("3b_lobby_next_map")
		# drag right-to-left over the carousel area (no widget there): moves to the next map
		var after: int = lobby._getMapAfter()
		await _drag(Vector2(450, 700), Vector2(350, 700))  # < one map distance: snaps to the next map on release
		await get_tree().create_timer(0.6).timeout
		_check("drag left -> next map", lobby._currentMapId == after)
		# the room part always uses the normal map (the active / trial map of a test user may be locked)
		lobby._onBtnMapClicked(RoomConstants.ROOM_TYPE.NORMAL)
		await get_tree().create_timer(0.6).timeout
	# Play joins the selected map; an unlocked map opens its room screen (all room types map to the room POC)
	var map: MapSagaBase = MapSagaModule.getInstance().getMapData(lobby._currentMapId)
	if not map.canJoinNow():
		print("SKIP room: selected map %d is locked" % lobby._currentMapId)
		Net.disconnectServer()
		return _fail
	lobby._onBtnPlayClicked()
	_check("room screen", await _waitFor(func(): return ScreenMgr.isInFreemodeScreen(), 10.0))
	print("room screen=%d zoneType=%d" % [ScreenMgr.getCurScreenId(), RoomModule.getInstance().zoneType])
	var room = get_tree().current_scene
	if not room is RoomScene:
		print("room not opened (join refused, e.g. a fresh sandbox account without gold)")
		Net.disconnectServer()
		return _fail
	_check("joined zone + fish", await _waitFor(func(): return room.users.has(room.myUserId) and room.fishManager.liveFish.size() > 0, 20.0))
	await _shot("4_room")

	# shoot at the first fish for a moment (touch held on it), then leave through the confirm popup
	if room is RoomScene:
		_check("my seat", room.myGun != null and room.myGun.isMe())
		await get_tree().create_timer(1.2).timeout  # seat move-in
		# item bar from the inventory; use x2 exp when the account has one (server starts it -> icon on my seat)
		_check("item bar", room.guiSkillItemList.visible and room.guiSkillItemList.listSkills.size() >= 4)
		print("  jackpot: on=%s data=%s" % [SystemModule.isOn("FREEMODE_JACKPOT"), room.jackpotData])
		print("  super mode: on=%s modes=%s available=%s" % [SystemModule.isOn("FREEMODE_SUPERMODE"),
			RoomModule.getInstance().listSuperMode, RoomModule.getInstance().isSuperModeAvailable()])
		var x2: ButtonItemSkill = room.guiSkillItemList.getSkillById(ItemConstants.ITEM_ID.X2EXP)
		if x2 and x2.getAmount() > 0 and not x2.isUsing():
			x2.useItem(false)
			_check("x2 exp started by the server", await _waitFor(func(): return room.myGun.iconX2 != null, 5.0))
			await _shot("4b_items")
		room._touching = true
		for k in 20:
			if room.fishManager.liveFish.is_empty():
				break
			room._target = room.fishManager.liveFish[0].getPos()
			await get_tree().create_timer(0.1).timeout
		room._touching = false
		_check("fired bullets", room._stats["fire"] > 0)
		# keep shooting until a fish dies: catch effect (bubble + fly to cannon) and reward label
		for k in 60:
			if room._stats["dead"] > 0:
				break
			room._touching = not room.fishManager.liveFish.is_empty()
			if room._touching:
				room._target = room.fishManager.liveFish[0].getPos()
			await get_tree().create_timer(0.1).timeout
		room._touching = false
		_check("caught a fish (reward %d)" % room._stats["rewardSum"], room._stats["dead"] > 0)
		await get_tree().create_timer(0.3).timeout
		await _shot("4d_catch")
		_check("my gold shown", room.myGun.labelGold.text != "" and room.myGun.labelGold.text != "0")
		await _shot("4b_room_fire")
		# gun list: avatar opens it, an unlocked item changes the gun (server confirms with INGAME_GUN_CHANGE)
		var g: GuiUserInRoom = room.myGun
		_check("gun list items", g.gunItemDisplay.size() > 0)
		g.onBtnAvatarTouched()
		await get_tree().create_timer(0.5).timeout
		_check("gun list open", g.isShowSelectGun and not room.btnQuit.visible)
		await _shot("4c_gun_list")
		var before := g.getPower()
		var pick: GunItem = null
		for it in g.gunItemDisplay:
			if RoomModule.getInstance().gunIsActive(it.gunPower) and it.gunPower <= g.userInfo["gold"] 					and RoomModule.getInstance().checkGunByLevel(it.gunPower, int(g.userInfo["level"])):
				pick = it
				break
		if pick:
			var want := pick.gunPower  # the items are reassigned after a change (current gun is skipped)
			pick.onTouchEndEvent(pick.btnBg)
			await get_tree().create_timer(1.0).timeout
			_check("gun changed %d -> %d" % [before, g.getPower()], g.getPower() == want and not g.isShowSelectGun)
			_check("gun list skips the current gun", not g.gunItemDisplay.any(func(x): return x.gunPower == want))
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await get_tree().create_timer(0.6).timeout
	var confirm = PopupManager.getParentForPopup().get_children().filter(func(c): return c is PopupConfirmWithEmo)
	_check("leave confirm popup", confirm.size() == 1)
	if confirm.size() == 1:
		confirm[0].onBtnYesClicked()
	# the session summary first (GuiResultEndGame), its close goes to the lobby
	var room2 := RoomScene.instance
	var hasSummary: bool = await _waitFor(func(): return is_instance_valid(room2) and room2.has_node("guiResultEndGame"), 10.0)
	_check("session summary after leaving", hasSummary)
	if hasSummary:
		await _shot("4b_summary")
		room2.get_node("guiResultEndGame").onBtnCloseClicked()
	_check("back to lobby after leaving", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0))
	print("  unhandled packets: ", Net.unhandled.keys().map(func(k): return "%d %s x%d" % [k, PacketId.getMessageName(k), Net.unhandled[k]]))
	await _shot("5_lobby_again")
	Net.disconnectServer()
	return _fail
