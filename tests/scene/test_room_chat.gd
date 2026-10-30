## Room chat offline: btnChat opens GuiChat (emo / sentences / title / fish cheat tabs), INGAME_CHAT shows the speech
## bubble at the seat and goes to the history, INGAME_CHAT_EMO makes the emoticon rise and fade, bad words -> ***.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_chat.gd [shot_dir]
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
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3, "userName": "bob"}]
	room.onZoneInfo(z)
	# a message before the board was ever opened goes to the module history
	var c := RoomPackets.CmdReceiveIngameChat.new()
	c.userName = "bob"
	c.userId = 2
	c.content = "xin chao ca nha"
	rm.cmdReceiveIngameChat(c)
	_check("history kept", rm.getChatHistory().size() == 1)
	_check("speech bubble at seat 2", room.imageBgr.get_node_or_null("toast") != null)
	room.onTouchEndEvent(room.btnChat)
	await get_tree().create_timer(0.6).timeout
	var gui := rm.guiChat
	_check("chat board open", gui != null and gui.isShowing() and room.isShowGuiChat)
	_check("history loaded", gui.chatHistoryData.size() == 1 and gui._labelHistory.text.contains("bob: xin chao"))
	_check("15 emoticons", gui._listEmo.get_child_count() == 15 and gui._listEmo.visible)
	gui.showChatType(GuiChat.TYPE.TEXT)
	_check("8 sentences", gui._listText.get_child_count() == 8 and gui._listText.visible and not gui._listEmo.visible)
	gui.showChatType(GuiChat.TYPE.TITLE)
	_check("no title yet", gui._labelNoTitle.visible)
	# with 6 gold / VIP / big boss gold medals (the icons rise over the medal): the grid, a tap asks the server to show it
	var ms := []
	var ids := [21, 10, 8, 7, 40, 41]
	var levels := [9, 7, 4, 8, 9, 7]
	for i in ids.size():
		var m := PersonalRecordData.Milestone.new()
		m.setID(ids[i])
		m.setLevel(levels[i])
		m.setCurrentAccumulate(888000000000.0)
		ms.append(m)
	PersonalRecordData.getInstance().setMilestones(ms)
	PersonalRecordData.getInstance().setUpdated(true)
	gui.showChatType(GuiChat.TYPE.TITLE)
	await get_tree().process_frame
	_check("title grid", not gui._labelNoTitle.visible and gui._gridView != null and gui._gridView.get_child_count() == 6)
	_check("2 rows (170 apart, the view 253 tall): scroll", gui._listTitle.scroll_enabled)
	var rowBottom := -INF
	var rowTop := INF
	for icon in gui._gridView.get_children():
		var r: Rect2 = icon._imgMedal.get_global_rect().merge(icon._imgMark.get_global_rect())
		if icon._imgIcon.texture:
			r = r.merge(icon._imgIcon.get_global_rect())
		if icon.get_index() < 4:
			rowBottom = maxf(rowBottom, r.end.y)
		else:
			rowTop = minf(rowTop, r.position.y)
	_check("the 2 rows don't overlap", rowBottom <= rowTop + 1.0)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("chat_titles.png"))
	await _checkTitleDrag(gui, shots)
	room.onTouchEndEvent(room.btnChat)  # the medal tap closed the board
	await get_tree().create_timer(0.6).timeout
	gui = rm.guiChat
	if gui._listFish:
		gui.showChatType(GuiChat.TYPE.CHEAT_FISH)
		_check("fish cheat grid", gui._listFish.visible and gui._listFish.get_child_count() == GuiChat.getListFishCheat().size())
	gui.showChatType(GuiChat.TYPE.EMO)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("chat_board.png"))
	# tapping an emoticon closes the board
	gui._onEmoClicked(3)
	_check("board closed after emo", not gui.isShowing() and not room.isShowGuiChat)
	# server answers: emoticons of both seats, a new message while the board exists -> its history
	var e := RoomPackets.CmdReceiveIngameChatEmo.new()
	e.userId = 1
	e.emo = "3"
	rm.cmdReceiveIngameChatEmo(e)
	e.userId = 2
	e.emo = "7"
	rm.cmdReceiveIngameChatEmo(e)
	var emos := room.imageBgr.get_children().filter(func(n): return str(n.name).begins_with("emoticon"))
	_check("2 emoticons", emos.size() == 2)
	# INGAME_SHOW_TITLE: the medal pops on seat 2
	var st := RoomPackets.CmdReceiveIngameShowTitle.new()
	st.userId = 2
	st.id = 3
	st.level = 2
	room.receiveShowTitle(st.userId, st.id, st.level)
	_check("title medal on seat 2", room.imageBgr.get_node_or_null("IconTitle_2") is PersonalRecordIcon)
	c.userName = "me"
	c.userId = 1
	c.content = "hello"
	rm.cmdReceiveIngameChat(c)
	_check("board history updated", gui.chatHistoryData.size() == 2 and rm.getChatHistory().size() == 1)
	await get_tree().create_timer(1.0).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("chat_room.png"))
	await get_tree().create_timer(3.5).timeout
	emos = room.imageBgr.get_children().filter(func(n): return str(n.name).begins_with("emoticon"))
	_check("emoticons gone", emos.is_empty())
	# a pause of 12 s: the room waits for my timestamp emo, the fish are dropped; the fresh echo ends the wait
	room.onGamePaused()
	room._pausedTime -= 12000
	room.onGameResumed()
	_check("waiting the server after a long pause", rm.waitingTcpReceive and room.fishManager.liveFish.is_empty())
	var echo := RoomPackets.CmdReceiveIngameChatEmo.new()
	echo.userId = 1
	echo.emo = str(int(Time.get_unix_time_from_system() * 1000))
	rm.cmdReceiveIngameChatEmo(echo)
	_check("fresh echo ends the wait", not rm.waitingTcpReceive)
	room.onGamePaused()
	room.onGameResumed()
	_check("short pause: no wait", not rm.waitingTcpReceive)
	# bad words
	var words: Array = JSON.parse_string(FileAccess.get_file_as_string(BadWordConfig.PATH))["words"]
	var bad: String = words[0]
	_check("bad word filtered", BadWordConfig.filterBadWord("abc " + bad.to_upper() + " xyz") == "abc *** xyz")
	_check("clean text kept", BadWordConfig.filterBadWord("ban tot qua") == "ban tot qua")
	room.queue_free()
	return _fail


func _win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


func _mouse(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = _win(p)
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _mouseMove(from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = _win(to)
	e.global_position = e.position
	e.relative = _win(to) - _win(from)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _touch(p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = pressed
	e.position = _win(p)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _touchDrag(from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = _win(to)
	e.relative = _win(to) - _win(from)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## press at p (viewport), move up by dy in 8 frames, release
func _drag(p: Vector2, dy: float, useTouch: bool) -> void:
	if useTouch:
		_touch(p, true)
	else:
		_mouse(p, true)
	await get_tree().process_frame
	var cur := p
	for i in 8:
		var nxt := p + Vector2(0, dy * (i + 1) / 8.0)
		if useTouch:
			_touchDrag(cur, nxt)
		else:
			_mouseMove(cur, nxt)
		cur = nxt
		await get_tree().process_frame
	if useTouch:
		_touch(cur, false)
	else:
		_mouse(cur, false)
	await get_tree().create_timer(1.2).timeout


func _medalCentre(icon: PersonalRecordIcon) -> Vector2:
	var m: Control = icon._imgMedal
	return m.get_global_transform_with_canvas() * (m.size * 0.5)


## the title tab with 4 rows: a real drag from a medal (mouse, then touch) or from the gap between medals scrolls the
## grid and doesn't show the title; a tap on a medal still sends INGAME_SHOW_TITLE and closes the board
func _checkTitleDrag(gui: GuiChat, shots: String) -> void:
	var ms := []
	for i in 14:
		var m := PersonalRecordData.Milestone.new()
		m.setID(i % 8 + 1)
		m.setLevel(1 + i % 3)
		ms.append(m)
	PersonalRecordData.getInstance().setMilestones(ms)
	PersonalRecordData.getInstance().setUpdated(true)
	gui.showChatType(GuiChat.TYPE.TITLE)
	await get_tree().create_timer(0.3).timeout
	var list: ScrollList = gui._listTitle
	_check("14 titles: 4 rows scroll", list.scroll_enabled and list.has_overflow() and gui._gridView.get_child_count() == 14)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("chat_titles_drag_before.png"))
	var icon: PersonalRecordIcon = gui._gridView.get_child(4)  # 2nd row
	await _drag(_medalCentre(icon), -150, false)
	_check("mouse drag from a medal scrolls (to the end, a fling)", list._scroll_offset > 50)
	_check("the drag shows no title (board open)", gui.isShowing())
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("chat_titles_drag_after.png"))
	icon = gui._gridView.get_child(12)  # 4th row: the 2nd went out of the view
	await _drag(_medalCentre(icon), 150, true)
	_check("touch drag from a medal scrolls back", list._scroll_offset < 10 and gui.isShowing())
	# the gap between two medals of a row (the grid node is not touch enabled)
	var a := _medalCentre(gui._gridView.get_child(0))  # 1st row (the 2nd is below the view: rows 170 apart)
	var b := _medalCentre(gui._gridView.get_child(1))
	await _drag((a + b) * 0.5 + Vector2(0, 30), -150, false)
	_check("drag from the gap scrolls", list._scroll_offset > 50 and gui.isShowing())
	for i in 120:  # the fling settles (a tap on a moving list only stops it)
		if not list.is_scrolling():
			break
		await get_tree().process_frame
	var view := list.get_global_rect()
	var visible := gui._gridView.get_children().filter(func(c): return view.has_point(_medalCentre(c)))
	icon = visible[0] if visible.size() > 0 else gui._gridView.get_child(9)  # a medal in the view after the scroll
	var p := _medalCentre(icon)
	_mouse(p, true)
	await get_tree().process_frame
	_mouse(p, false)
	await get_tree().process_frame
	_check("tap on a medal shows the title (board closed)", not gui.isShowing())
