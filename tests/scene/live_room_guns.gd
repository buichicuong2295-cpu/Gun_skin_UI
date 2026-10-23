## Sandbox: in a room, open the gun list (and the super mode board) and print what each gun item shows (power, icon
## frame, texture), the zone's gun list / modes, and per gun power the cannon + bullet pictures, to check icons and
## gun / bullet types against the JS rules. Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_room_guns.gd [mapId] [shot_dir]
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


func _tex(c) -> String:
	var t = c.texture if c is TextureRect else (c.texture_normal if c is TextureButton else null)
	return t.resource_path.get_file() if t else "<none>"


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	var mapId := int(args[1]) if args.size() > 1 and args[1].is_valid_int() else RoomConstants.ROOM_TYPE.NORMAL
	var shots: String = args[2] if args.size() > 2 and DisplayServer.get_name() != "headless" else ""
	add_child(load("res://scenes/main.tscn").instantiate())
	await _waitFor(func(): return get_tree().current_scene is LoginScene, 20.0)
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().create_timer(0.3).timeout
	login._idLoginLayer._editbox.text = "32"
	login._idLoginLayer._onBtnLoginClicked()
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0)
	await get_tree().create_timer(2.0).timeout
	var lobby: LobbyLayer = get_tree().current_scene
	lobby._onBtnMapClicked(mapId)
	await get_tree().create_timer(0.6).timeout
	lobby._onBtnPlayClicked()
	await _waitFor(func(): return get_tree().current_scene is RoomScene, 10.0)
	var room = get_tree().current_scene
	if not room is RoomScene:
		_check("room", false)
		Net.disconnectServer()
		return _fail
	await _waitFor(func(): return room.myGun != null and room.myGun.isReady, 20.0)
	await get_tree().create_timer(2.0).timeout
	var m := RoomModule.getInstance()
	print("GUNLIST ", m.gunList.map(func(g): return g["gunPower"]))
	print("MODES ", m.listSuperMode, " my mode ", room.myGun.getSuperModeId(), " my power ", room.myGun.getPower(), " ori ", room.myGun.getPowerOri())
	var g = room.myGun
	print("MY GUN id=", g.gunId, " gunNode=", _tex(g.gun.gunNode), " skin=", g.typeGunSkin)
	g.setShowSelectGun(true)
	await get_tree().create_timer(0.8).timeout
	for item in g.gunItemDisplay:
		print("  ITEM power=%d icon=%s tex=%s active=%s vis=%s" % [item.gunPower, RoomUtil.getGunIconImageByGunPower(item.gunPower),
			_tex(item.imageGun), m.gunIsActive(item.gunPower), item.visible])
	var sm = g.imageBgSuperMode
	if sm:
		for c in sm.get_children():
			if c.name.begins_with("btn_Super"):
				var lbl := ""
				for cc in c.get_children():
					if cc is Label:
						lbl += (cc as Label).text + " "
				print("  SUPER ", c.name, " vis=", c.visible, " labels=", lbl, " children=", c.get_children().map(func(x): return x.name))
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("room_guns_%d.png" % mapId))
	# gun -> bullet pictures for each gun of the zone (my seat changes gun locally, no packet)
	for i in m.gunList.size():
		g.gun.changeGun(i)
		var b := Bullet.new()
		room._bulletLayer.add_child(b)
		b.setup(i, 1, Vector2(100, 100), Vector2(200, 200), 1.0)
		print("  GUN %d power=%d gunNode=%s bullet=%s" % [i, m.gunList[i]["gunPower"], _tex(g.gun.gunNode),
			b.imageBullet.texture.resource_path.get_file() if b.imageBullet and b.imageBullet.texture else "<none>"])
		b.queue_free()
	room._room.sendIngameLeaveZone(true)
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0)
	Net.disconnectServer()
	return _fail
