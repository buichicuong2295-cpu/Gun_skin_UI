## Offline test of Bingo: fake server packets drive enter (Bob seated, bet on the table) -> "Đặt đế" -> betting ->
## my bet + ticket -> Bob's ticket -> result (5 numbers called, my 3 match) -> coins fly to me -> "Thắng +N" -> reset.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_minigame_bingo.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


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
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _packet(cmd: int, fn: Callable) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(cmd)
	b.put_8(0)
	fn.call(b)
	return b.data_array


func _send(cmd: int, fn: Callable) -> void:
	BingoNetworkHandler.getInstance().onGameMessage(cmd, _packet(cmd, fn))


func _str(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


func _status(status: int, time: int, betTime: int) -> void:
	_send(PacketId.BINGO_STATUS, func(b):
		b.put_8(status); b.put_32(time); b.put_32(betTime); b.put_32(int(Time.get_unix_time_from_system())))


func _ticket(b: StreamPeerBuffer, nums: Array) -> void:
	b.put_8(nums.size())
	for n in nums:
		b.put_8(n)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 50
	me["userName"] = "Me"
	me["gold"] = 800000.0
	me["level"] = 30
	me["exp"] = 10
	UserData.currentUserId = 50
	LevelInfo.getInstance().setListLevelData([{"level": 30, "exp": 100.0}])
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BINGO, func(): return BingoScene.new())
	BingoData.getInstance().reset()

	# ── enter: Bob is seated and has a ticket already
	_send(PacketId.BINGO_ENTER, func(b: StreamPeerBuffer):
		b.put_double(800000)
		b.put_8(1)
		b.put_32(77); _str(b, "Bob"); _str(b, ""); b.put_16(0); b.put_double(0); b.put_32(9); b.put_8(0)
		b.put_8(1); b.put_8(0))
	_check("scene opened", await _waitFor(func(): return is_instance_valid(BingoScene.instance), 3.0))
	var scene: BingoScene = BingoScene.instance
	_check("rating badge: the loose particular/rating.png, bet table z", (scene.ui("_imgRating") as TextureRect).texture
		== ResMgr.getTexture(Res.rating_png) and (scene.ui("_imgRating") as Control).z_index == BingoScene.Z_ORDER.BET_TABLE)
	await _wait(0.3)
	_send(PacketId.BINGO_LIST_BET, func(b): b.put_8(3); b.put_double(10000); b.put_double(50000); b.put_double(100000))
	await _wait(0.3)
	var data := BingoData.getInstance()
	_check("bet buttons", (scene.guiUser.ui("_labelBet01") as Label).text == "10K" and data.indexActiveBetButton == 1)
	_check("my gold", (scene.guiUser.ui("_labelGold") as Label).text == "800K")
	var bob := scene.getGUIPlayer(77)
	_check("Bob seated", bob != null and not bob.isNone() and (bob.ui("_labelLevel") as Label).text == "Lv. 9")
	_check("coins already on the table", scene._listBetGold.size() == 10)
	await _shot("bingo_1_enter")

	# ── round: READY ("Đặt đế"), then STARTED with 15 s to bet
	_status(BingoNetworkHandler.STATUS.READY, 0, 15)
	_check("start text", (scene.ui("_imgStart") as Control).visible)
	_status(BingoNetworkHandler.STATUS.STARTED, 15, 15)
	_check("timer shown", scene.guiTimer.visible and BingoManager.getInstance().getCanBet())
	_check("bet button after the text", await _waitFor(func(): return (scene.ui("_btnBet") as Control).visible, 3.0))
	await _shot("bingo_2_betting")

	# ── my bet 50,000 + my ticket; Bob bets + his ticket
	_send(PacketId.BINGO_BET, func(b): b.put_8(1); b.put_32(50); b.put_double(50000); b.put_double(750000); b.put_8(2))
	_send(PacketId.BINGO_TOKEN, func(b): b.put_32(50); _ticket(b, [5, 17, 13]))
	_send(PacketId.BINGO_BET, func(b): b.put_8(1); b.put_32(77); b.put_double(50000); b.put_double(10000); b.put_8(2))
	_send(PacketId.BINGO_TOKEN, func(b): b.put_32(77); _ticket(b, [2, 9, 14]))
	await _wait(1.0)
	_check("my bet bar", (scene.guiUser.ui("_labelGoldBetting") as Label).text == "50K")
	var shown := 0
	for d in scene.guiUser.listImgDish:
		if (d as Control).visible:
			shown += 1
	_check("my ticket on 3 dishes", shown == 3)
	# the same ticket again in another order (setValue shuffles): every dish keeps its number
	var bobLabels := bob._listNumber.map(func(l): return (l as Label).text)
	bob.fastShowAllNumber([14, 2, 9])
	_check("same ticket reshuffled: dishes unchanged", bob._listNumber.map(func(l): return (l as Label).text) == bobLabels)
	_check("isSameTicketNumbers", BingoUtils.isSameTicketNumbers([2, 9, 14], [14, 2, 9])
		and not BingoUtils.isSameTicketNumbers([2, 9, 14], [2, 9, 15]) and not BingoUtils.isSameTicketNumbers([2, 9], [2, 9, 14]))
	_check("pot = 2 x 95 %", await _waitFor(func(): return (scene.ui("_labelGoldWin") as Label).text == "95,000", 1.5))
	await _shot("bingo_3_tickets")

	# ── result: 5 numbers, my 3 are called -> I win
	_status(BingoNetworkHandler.STATUS.RESULT, 0, 15)
	_send(PacketId.BINGO_RESULT, func(b: StreamPeerBuffer):
		_ticket(b, [5, 9, 17, 2, 13])
		b.put_8(2)
		b.put_32(50); b.put_8(1); _ticket(b, [5, 17, 13]); b.put_double(20); b.put_32(30); b.put_double(95000); b.put_double(750000)
		b.put_32(77); b.put_8(0); _ticket(b, [2, 9, 14]); b.put_double(0); b.put_32(9); b.put_double(0); b.put_double(10000)
		b.put_32(0))
	_check("calling numbers", await _waitFor(func(): return scene._listNumber.size() >= 2, 4.0))
	# resumed after the last number while I bet: rewound to the last number (1 + 4 x 2 s)
	var mgr := BingoManager.getInstance()
	_check("resume clamped to the last number", mgr._clampResumeTimeIfBetting(100.0, 5) == 9.0 and mgr._clampResumeTimeIfBetting(5.0, 5) == 5.0)
	await _wait(1.0)
	await _shot("bingo_4_calling")
	_check("all 5 called", await _waitFor(func(): return scene._listNumber.size() == 5, 12.0))
	_check("my ticket complete", await _waitFor(func(): return data.user.isBingo(), 3.0))
	_check("Bob waits (2 of 3)", data.getPlayer(77).isWaitingBingo())
	_check("win: my gold = 845K", await _waitFor(func(): return (scene.guiUser.ui("_labelGold") as Label).text == "845K", 10.0))
	await _wait(0.3)
	await _shot("bingo_5_win")

	# ── titles: my medal and Bob's
	scene.userShowTitle(1, 3)
	scene.playerShowTitle(77, 2, 5)
	await _wait(0.5)
	_check("titles shown", scene._layer().has_node("IconTitle_50") and scene._layer().has_node("IconTitle_77"))
	await _shot("bingo_6_titles")

	# ── finished: next round resets the table
	_status(BingoNetworkHandler.STATUS.FINISHED, 0, 15)
	await _wait(0.3)
	_check("reset", scene._listNumber.is_empty() and scene._listBetGold.is_empty() and not data.user.haveBet())

	# ── the popups over the table: interact menu (rings) on Bob, the tutorial (help), the chat panel
	scene._showInteractMenu(77, "Bob", "")
	await _wait(0.6)
	_check("interact menu", scene.getInteractMenu() != null)
	await _shot("bingo_7_interact")
	scene._hideInteractMenu()
	await _wait(0.6)
	scene._showTutorial()
	await _wait(0.6)
	await _shot("bingo_8_tutorial")
	scene._hideTutorial()
	await _wait(0.4)
	scene._guiChat.setChatPanelVisible(true)
	await _wait(0.6)
	await _shot("bingo_9_chat")
	scene._guiChat.setChatPanelVisible(false)
	await _checkTitles(scene._guiChat, scene._guiChat.ui("_scrollViewTitle"), scene._guiChat.ui("_txtNoTitle"), "bingo_9b_chat_titles")
	return _fail


## the titles tab: "no title" without any record; with 10 medals (gold / VIP / big boss gold) the grid (4 + 4 + 2),
## the rows don't overlap
func _checkTitles(chat, sv: Control, noTitle: Control, shot: String) -> void:
	var data := PersonalRecordData.getInstance()
	data.setMilestones([])
	chat.setChatPanelVisible(true)
	chat.showChatType(GuiBCChat.TYPE.TITLE)
	_check(shot + ": no title yet", noTitle.visible and not sv.visible)
	var ms := []
	var ids := [21, 10, 8, 7, 15, 32, 40, 41, 38, 23]
	var levels := [9, 7, 4, 8, 9, 2, 9, 7, 5, 9]
	for i in ids.size():
		var m := PersonalRecordData.Milestone.new()
		m.setID(ids[i])
		m.setLevel(levels[i])
		m.setCurrentAccumulate(888000000000.0)
		ms.append(m)
	data.setMilestones(ms)
	data.setUpdated(true)
	chat.showChatType(GuiBCChat.TYPE.TITLE)
	await get_tree().process_frame
	var grid: Control = chat._gridView
	_check(shot + ": title grid", not noTitle.visible and sv.visible and grid != null and grid.get_child_count() == 10)
	if grid:
		var rows := {}  # row y -> [top, bottom] of the medals + ribbons + icons
		for icon in grid.get_children():
			var r: Rect2 = icon._imgMedal.get_global_rect().merge(icon._imgMark.get_global_rect())
			if icon._imgIcon.texture:
				r = r.merge(icon._imgIcon.get_global_rect())
			var y: float = icon.position.y
			var span: Array = rows.get(y, [r.position.y, r.end.y])
			rows[y] = [minf(span[0], r.position.y), maxf(span[1], r.end.y)]
		var ys := rows.keys()
		ys.sort()
		var apart := ys.size() == 3
		for i in ys.size() - 1:
			if rows[ys[i]][1] > rows[ys[i + 1]][0] + 1.0:
				apart = false
		_check(shot + ": 3 rows, not overlapping", apart)
		_check(shot + ": the first row not cut at the top", ys.size() > 0 and rows[ys[0]][0] >= sv.get_global_rect().position.y - 1.0)
		_check(shot + ": scrolls (3 rows)", sv.get_node("_listTitle").scroll_enabled)
	await _shot(shot)
	chat.setChatPanelVisible(false)
	data.setMilestones([])
