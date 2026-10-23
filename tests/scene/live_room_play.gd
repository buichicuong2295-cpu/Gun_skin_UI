## Soak test on the dev server: log in (user 32), play the normal map ~90 s — keep shooting the fish (bosses first),
## use the freeze / tracker / x2 exp items when owned — then leave. Prints the catches, the boards seen and the
## packets nobody handled (Net.unhandled); the runner output is grepped for SCRIPT ERROR by the caller.
## Needs network + config_env.json (sandbox). Skipped (OK) when config_env.json is missing or points to live.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/live_room_play.gd [seconds] [mapId] [shot_dir]
extends Node

var _fail := 0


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


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	var seconds := float(args[1]) if args.size() > 1 and args[1].is_valid_float() else 90.0
	var mapId := int(args[2]) if args.size() > 2 and args[2].is_valid_int() else RoomConstants.ROOM_TYPE.NORMAL
	add_child(load("res://scenes/main.tscn").instantiate())
	if not await _waitFor(func(): return get_tree().current_scene is LoginScene, 20.0):
		_check("login screen", false)
		return _fail
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().create_timer(0.3).timeout
	login._idLoginLayer._editbox.text = "32"
	login._idLoginLayer._onBtnLoginClicked()
	_check("lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	if not get_tree().current_scene is LobbyLayer:
		return _fail
	await get_tree().create_timer(2.0).timeout
	var lobby: LobbyLayer = get_tree().current_scene
	var map := MapSagaModule.getInstance().getMapData(mapId)
	print("MAP ", mapId, " unlocked=", map.isUnlocked() if map else null, " canJoin=", map.canJoinNow() if map else null)
	if map == null or not map.canJoinNow():
		print("SKIP: map %d not joinable for this user" % mapId)
		Net.disconnectServer()
		return 0
	lobby._onBtnMapClicked(mapId)
	await get_tree().create_timer(0.6).timeout
	lobby._onBtnPlayClicked()
	_check("room", await _waitFor(func(): return get_tree().current_scene is RoomScene, 10.0))
	var room = get_tree().current_scene
	if not room is RoomScene:
		Net.disconnectServer()
		return _fail
	await _waitFor(func(): return room.myGun != null and room.fishManager.liveFish.size() > 0, 20.0)
	await get_tree().create_timer(1.5).timeout
	var oc = room._offerIconContainer
	print("OFFER ICONS in the room column: ", oc.getNIcons() if oc else -1, " / freemode offers ",
		OfferData.getInstance().getOffersByType(OfferConstant.TYPE.FREEMODE).size())
	if args.size() > 3 and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[3].path_join("offer_room.png"))
	var t := 0.0
	var usedItems := {}
	var boards := {}
	var T := RoomConstants.FishType
	var bosses := [T.FISH_GA, T.FISH_FOX, T.DRAGON, T.FISH_COC, T.FISH_CATHANTAI, T.FISH_TIENCAVANG, T.PIRANHA,
		T.ELECTRIC_EEL, T.LION, T.THUNDER_CAT, T.FESTIVAL_FISH]
	while t < seconds and is_instance_valid(room) and room.is_inside_tree():
		var live: Array = room.fishManager.liveFish.filter(func(f): return is_instance_valid(f) and f.isValid(room._rect))
		var target: Fish = null
		for f in live:
			if f.type in bosses:
				target = f
				break
		if target == null and not live.is_empty():
			target = live[0]
		room._touching = target != null
		if target:
			room._target = target.getPos()
		# items once each, when owned
		for id in [ItemConstants.ITEM_ID.FREEZE, ItemConstants.ITEM_ID.TRACKER, ItemConstants.ITEM_ID.X2EXP]:
			if usedItems.has(id) or t < 10:
				continue
			var b: ButtonItemSkill = room.guiSkillItemList.getSkillById(id) if room.guiSkillItemList else null
			if b and b.getAmount() > 0 and not b.isUsing():
				b.useItem(false)
				usedItems[id] = true
				print("  used item ", id)
				break
		for c in room.get_children():
			if c is ShareBoard and not boards.has(c.get_instance_id()):
				boards[c.get_instance_id()] = c.boardClass
				print("  board ", c.boardClass)
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	if not is_instance_valid(room) or not room.is_inside_tree():
		_check("room still open (kicked / disconnected?)", false)
		Net.disconnectServer()
		return _fail
	room._touching = false
	print("PLAY fired=%d dead=%d reward=%d boards=%s gold=%s" % [room._stats["fire"], room._stats["dead"], room._stats["rewardSum"],
		boards.values(), room.myGun.labelGold.text if room.myGun else "?"])
	_check("fired", room._stats["fire"] > 0)
	_check("caught", room._stats["dead"] > 0)
	print("UNHANDLED ", Net.unhandled.keys().map(func(k): return "%d %s x%d" % [k, PacketId.getMessageName(k), Net.unhandled[k]]))
	room._room.sendIngameLeaveZone(true)
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0)
	Net.disconnectServer()
	return _fail
