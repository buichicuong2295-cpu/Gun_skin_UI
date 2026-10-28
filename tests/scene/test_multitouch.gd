## Multi-touch (TouchRouter): holding the room to fire with the first finger (its emulated mouse), a tap with a 2nd
## finger presses the HUD: the quest icon (a gui_input handler reading InputEventMouseButton) gets its tap, a
## BaseButton fires pressed once; the held finger keeps firing. With the router off the quest icon gets nothing (the
## old code).
## Real input pushed into the viewport (push_input in viewport coordinates).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_multitouch.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.position = pos
	t.pressed = pressed
	get_viewport().push_input(t, true)
	if index == 0:  # the first finger also sends its emulated mouse (Input.parse_input_event does it on a device)
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = pressed
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		m.position = pos
		m.global_position = pos
		get_viewport().push_input(m, true)


func _tap(index: int, pos: Vector2) -> void:
	_touch(index, pos, true)
	await get_tree().process_frame
	_touch(index, pos, false)
	await get_tree().process_frame


func run() -> int:
	await get_tree().process_frame  # DebugOverlay adds the router deferred
	var TouchRouter := get_tree().root.get_node(^"TouchRouter")
	_check("the router is the root's first child", TouchRouter != null and TouchRouter.get_index() == 0)
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	await get_tree().create_timer(0.8).timeout
	var panel := room.iconQuest._panelContainer
	var questPos := panel.get_global_transform_with_canvas() * (panel.size * 0.5)
	var btn := Button.new()
	btn.text = "test"
	btn.size = Vector2(120, 60)
	btn.position = Vector2(560, 40)
	btn.z_index = 100
	room.add_child(btn)
	var presses := [0]
	btn.pressed.connect(func(): presses[0] += 1)
	# the quest icon's tap = a left mouse release reaching its panel's gui_input (QuestIcon._onIconTouched opens the
	# quest layer from it; no popup parent offline)
	var questTaps := [0]
	panel.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			questTaps[0] += 1)
	var btnPos := btn.get_global_transform_with_canvas() * (btn.size * 0.5)
	var firePos := Vector2(900, 360)
	_check("the router finds the quest icon under its centre", TouchRouter.findControlAt(questPos) == panel)

	# the old code: the 2nd finger's touch reaches no mouse handler (a Button takes it on its own in Godot 4.7)
	TouchRouter.set_process_input(false)
	_touch(0, firePos, true)
	await get_tree().process_frame
	_check("finger 0 holds the fire", room.typeAutoFire == RoomScene.AUTO_FIRE_TYPE.TOUCH_MOVE)
	await _tap(1, questPos)
	_check("router off: the quest icon gets no tap", questTaps[0] == 0)
	_touch(0, firePos, false)
	await get_tree().process_frame

	TouchRouter.set_process_input(true)
	var overlayShown := DebugOverlay.visible
	DebugOverlay.visible = true  # it counts the fingers only while shown
	_touch(0, firePos, true)
	await get_tree().process_frame
	var before: int = presses[0]
	await _tap(1, btnPos)
	_check("2nd finger presses the button once", presses[0] == before + 1)
	await _tap(1, questPos)
	_check("2nd finger taps the quest icon once", questTaps[0] == 1)
	_check("DebugOverlay still counts the 2nd finger (it sees the touch before the router)",
		GC.isLiveBuild() or DebugOverlay._touchMax >= 2)
	DebugOverlay.visible = overlayShown
	_check("finger 0 still fires", room.typeAutoFire == RoomScene.AUTO_FIRE_TYPE.TOUCH_MOVE)
	_touch(0, firePos, false)
	await get_tree().process_frame
	_check("finger 0 up: fire stops", room.typeAutoFire != RoomScene.AUTO_FIRE_TYPE.TOUCH_MOVE)
	# a press that slides off before the release does not fire
	before = presses[0]
	_touch(1, btnPos, true)
	await get_tree().process_frame
	_touch(1, btnPos + Vector2(300, 0), false)
	await get_tree().process_frame
	_check("release outside: no press", presses[0] == before)
	room.queue_free()
	return _fail
