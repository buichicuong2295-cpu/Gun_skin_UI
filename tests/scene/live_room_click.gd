## Sandbox: in a room, real mouse clicks (Viewport.push_input) must fire: the control under the cursor must let the
## click through to RoomScene._unhandled_input. Prints the hovered control at a few points, the shots fired.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_room_click.gd [mapId] [shot_dir]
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


func _click(p: Vector2, hold: float) -> void:
	var vp := get_viewport()
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	vp.push_input(m)
	var d := InputEventMouseButton.new()
	d.button_index = MOUSE_BUTTON_LEFT
	d.pressed = true
	d.position = p
	d.global_position = p
	vp.push_input(d)
	await get_tree().create_timer(hold).timeout
	var u := d.duplicate()
	u.pressed = false
	vp.push_input(u)


func _path(c: Node) -> String:
	if c == null:
		return "<none>"
	return str(c.get_path()).replace("/root/", "") + " (%s, filter %d)" % [c.get_class(), c.mouse_filter if c is Control else -1]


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
	_check("room", await _waitFor(func(): return get_tree().current_scene is RoomScene, 10.0))
	var room = get_tree().current_scene
	if not room is RoomScene:
		Net.disconnectServer()
		return _fail
	await _waitFor(func(): return room.myGun != null, 20.0)
	await get_tree().create_timer(3.0).timeout
	_dump(room.myGun, 0)
	var vs := get_viewport().get_visible_rect().size
	print("VIEWPORT ", vs, " window ", DisplayServer.window_get_size())
	for f in [Vector2(0.5, 0.4), Vector2(0.5, 0.6), Vector2(0.3, 0.3), Vector2(0.7, 0.7)]:
		var p: Vector2 = vs * f
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		get_viewport().push_input(m)
		await get_tree().process_frame
		print("  at ", p, " hovered: ", _path(get_viewport().gui_get_hovered_control()))
	var fired0: int = room._stats["fire"]
	await _click(vs * Vector2(0.5, 0.4), 1.5)
	await get_tree().create_timer(0.3).timeout
	print("FIRED by the click: ", room._stats["fire"] - fired0)
	_check("a held click fires", room._stats["fire"] - fired0 > 0)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("room_click_%d.png" % mapId))
	room._room.sendIngameLeaveZone(true)
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0)
	Net.disconnectServer()
	return _fail


## the seat's tree: draw order (child index), z_index, visible, global position / size, scale
func _dump(n: Node, depth: int) -> void:
	if depth > 6:
		return
	var info := ""
	if n is CanvasItem:
		var ci := n as CanvasItem
		var gp := ci.get_global_transform_with_canvas().origin
		info = "z=%d%s vis=%s gpos=(%d,%d)" % [ci.z_index, "" if ci.z_as_relative else "abs", ci.visible, gp.x, gp.y]
		if ci is Control:
			info += " size=%s" % (ci as Control).size
		if ci is Node2D or ci is Control:
			info += " scale=%s" % ci.scale
		if ci is TextureRect and (ci as TextureRect).texture:
			info += " tex=%s" % (ci as TextureRect).texture.resource_path.get_file()
		if ci is Sprite2D and (ci as Sprite2D).texture:
			info += " tex=%s" % (ci as Sprite2D).texture.resource_path.get_file()
	print("DUMP ", "  ".repeat(depth), n.name, " [", n.get_class(), "] ", info)
	for c in n.get_children():
		_dump(c, depth + 1)
