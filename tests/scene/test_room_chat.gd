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
	# with 5 personal record medals: the grid, a tap asks the server to show it
	var ms := []
	for i in 5:
		var m := PersonalRecordData.Milestone.new()
		m.setID(i + 1)
		m.setLevel(1 + i % 3)
		ms.append(m)
	PersonalRecordData.getInstance().setMilestones(ms)
	PersonalRecordData.getInstance().setUpdated(true)
	gui.showChatType(GuiChat.TYPE.TITLE)
	_check("title grid", not gui._labelNoTitle.visible and gui._gridView != null and gui._gridView.get_child_count() == 5)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("chat_titles.png"))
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
