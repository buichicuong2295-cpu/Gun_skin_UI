## Offline test of Bầu Cua (gold mode): fake server packets drive enter (protobuf) -> round start -> my bet ->
## a player joins and bets -> result (nai x1, gà x2) -> pay out; checks state along the animation chain.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_minigame_baucua.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func _packet(cmd: int, fn: Callable) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(cmd)
	b.put_8(0)
	fn.call(b)
	return b.data_array


## protobuf body: 4-byte little-endian size + bytes (InPacket.getFlatBuffer)
func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	return _packet(cmd, func(b: StreamPeerBuffer):
		b.big_endian = false
		b.put_32(body.size())
		b.put_data(body))


func _send(cmd: int, data: PackedByteArray) -> void:
	BCModule.getInstance().onGameMessage(cmd, data)


func _str(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 41
	me["userName"] = "Me"
	me["gold"] = 500000.0
	me["ticket"] = 50
	me["level"] = 20
	me["exp"] = 10
	UserData.currentUserId = 41
	LobbyModule.getInstance()._data["MINIGAME2_DAILY_GOLD_SEND"] = 5
	LevelInfo.getInstance().setListLevelData([{"level": 20, "exp": 100.0}, {"level": 21, "exp": 200.0}])
	UserData.setBoolFromKey(BCModule.CACHED_KEY_BC_TUTORIAL + "41", true)  # no tutorial on enter
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BAUCUA, func(): return BCScene.new())

	# ── enter (protobuf, gold)
	var T: Dictionary = ProtoEnum.minigame02.Minigame02Type
	_send(ProtoCmd.MINIGAME2_ENTER_NEW, _proto(ProtoCmd.MINIGAME2_ENTER_NEW, "minigame02.ResponseMinigame02Enter",
		{"type": T.GOLD, "currencyValue": 500000, "betChannels": [1000, 5000, 10000], "giftCnt": 1,
		"players": [{"userId": 77, "userName": "Bob", "avatar": "", "currency": 90000, "avatarCountry": 0, "exp": 0, "level": 5}]}))
	_check("scene opened", await _waitFor(func(): return is_instance_valid(BCScene.instance), 3.0))
	var scene: BCScene = BCScene.instance
	await _wait(0.5)
	var rating := scene.imgRating
	_check("rating badge bottom right (margin 12 / 8)", is_instance_valid(rating) and rating.texture == ResMgr.getTexture(Res.rating_png)
		and rating.get_rect().end.distance_to(scene.size - BCScene.RATING_MARGIN) < 2)
	var data := BCModule.getInstance().getData()
	_check("mode gold", data.getMode() == BCUtils.BC_MODE.GOLD)
	print("  labels: ", (scene.guiBCUser._label(0) as Label).text, " | ", (scene.guiBCUser._label(2) as Label).text, " | gold ", (scene.guiBCUser.ui("labelNumDiamond") as Label).text)
	_check("bet buttons 1K / 10K (formatNumber 4)", (scene.guiBCUser._label(0) as Label).text == "1K" and (scene.guiBCUser._label(2) as Label).text == "10K")
	_check("active bet button 1", data.indexActiveBetButton == 1)
	_check("my gold label", (scene.guiBCUser.ui("labelNumDiamond") as Label).text == "500K")
	_check("seat 0 = Bob", scene.listGuiBCPlayers[0].visible and scene.listGuiBCPlayers[0].playerId == 77)
	_check("6 cards", scene.guiBCBetTable.listCards.size() == 6)
	_check("result effect knows cards", scene.guiBCResultEffect.listCardsPositions.size() == 6)
	await _shot("bc_1_enter")

	# ── round starts: machine idle anim -> "đặt đế" -> cards jump -> betting on
	_send(PacketId.MINIGAME2_STATUS, _packet(PacketId.MINIGAME2_STATUS, func(b): b.put_32(1); b.put_32(BCModule.STATUS_STARTED); b.put_32(15)))
	_check("betting opens", await _waitFor(func(): return data.flagCanBet, 8.0))
	_check("timer visible", scene.guiBCTimer.visible)
	_check("all-in = my gold", data.listBetAmounts[2] == 500000.0)
	await _shot("bc_2_betting")

	# ── x2 exp item used: the countdown ring stays under the amount badge (JS: local z 10 inside _imgCountDownBgr)
	var item: MiniGameItemSkill = scene.guiBCUser.itemSkill
	item.setQuantity(100)
	scene.guiBCUser.useX2ExpItem(1, SystemModule.getInstance().getTimeServer() / 1000.0 + 60)
	await _wait(0.3)
	var badge: Control = item.ui("_imgQuantityBgr")
	var cdBgr: Control = item.ui("_imgCountDownBgr")
	_check("x2 exp countdown ring shown", is_instance_valid(item._imgCountDown) and cdBgr.visible and item._imgCountDown.value > 90)
	_check("x2 exp ring under the amount badge", item._imgCountDown.z_index == 0 and cdBgr.get_index() < badge.get_index()
		and badge.z_index == cdBgr.z_index)
	if _shots != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
		var c := Vector2i((item.get_global_transform_with_canvas().origin) * k)
		var crop := img.get_region(Rect2i(c - Vector2i(60, 60), Vector2i(120, 120)))
		crop.resize(360, 360, Image.INTERPOLATE_NEAREST)
		crop.save_png(_shots.path_join("bc_2b_x2exp_ring.png"))

	# ── my bet: 5000 on nai (gold bet response)
	_send(PacketId.MINIGAME2_BET_GOLD, _packet(PacketId.MINIGAME2_BET_GOLD, func(b):
		b.put_8(1); b.put_32(41); b.put_8(0); b.put_double(5000); b.put_double(495000)))
	await _wait(0.4)
	var card0: GuiBCBetCard = scene.guiBCBetTable.listCards[0]
	_check("my bet on card 0", data.user.listCurrentBets[0] == 5000 and card0.listUserDiamonds.size() == 5)
	_check("card 0 total frame", (card0.ui("imageNumberFrame") as Control).visible and (card0.ui("labelDiamond") as Label).text == "5,000")
	_check("my gold after bet", (scene.guiBCUser.ui("labelNumDiamond") as Label).text == "495K")

	# ── a player joins seat 1 and bets 2000 on gà
	_send(PacketId.MINIGAME2_JOIN, _packet(PacketId.MINIGAME2_JOIN, func(b):
		b.put_32(88); _str(b, "Ann"); _str(b, ""); b.put_32(0); b.put_double(30000); b.put_16(0); b.put_double(0); b.put_32(3)))
	await _wait(0.2)
	_check("Ann seated", scene.listGuiBCPlayers[1].visible and scene.listGuiBCPlayers[1].playerId == 88)
	_send(PacketId.MINIGAME2_BET_GOLD, _packet(PacketId.MINIGAME2_BET_GOLD, func(b):
		b.put_8(1); b.put_32(88); b.put_8(2); b.put_double(2000); b.put_double(28000)))
	await _wait(0.4)
	var card2: GuiBCBetCard = scene.guiBCBetTable.listCards[2]
	_check("Ann's icons on card 2", card2.listPlayersDiamonds.size() == 1 and card2.listPlayersDiamonds[0].listDiamonds.size() == 2)
	await _shot("bc_3_bets")

	# ── result: nai x1 + gà x2; I win 5000, Ann wins 4000
	_send(PacketId.MINIGAME2_RESULT_GOLD, _packet(PacketId.MINIGAME2_RESULT_GOLD, func(b):
		b.put_8(6)
		for v in [1, 0, 2, 0, 0, 0]:
			b.put_8(v)
		b.put_8(2)
		b.put_32(41); b.put_double(505000); b.put_double(10000); b.put_double(60); b.put_32(20)
		b.put_32(88); b.put_double(34000); b.put_double(6000); b.put_double(0); b.put_32(3)))
	_check("results sorted", data.listResults == [0, 2, 2] or data.listResults == [2, 2, 0])
	_check("x2", data.resultType == 2)
	_check("winners", data.listIdPlayersWin.has(41) and data.listIdPlayersWin.has(88))
	_check("result animals shown", await _waitFor(func(): return scene.guiBCResultEffect.listResults.size() == 3, 8.0))
	await _wait(0.5)
	var hl: ColorRect = scene.guiBCBetTable.highLightLayer
	print("  highlight: vis=", hl.is_visible_in_tree(), " a=", hl.modulate.a, " rect=", hl.get_global_rect(), " z=", hl.z_index, " zrel=", hl.z_as_relative)
	await _shot("bc_4_result")
	print("  type ", scene.guiBCResultEffect.resultType, " fusion ", scene.guiBCResultEffect.spriteResultFusion)
	_check("fusion x2", await _waitFor(func(): return scene.guiBCResultEffect.spriteResultFusion != null, 6.0))
	# pay out: my label counts to 505,000, the table resets
	_check("my gold paid", await _waitFor(func(): return (scene.guiBCUser.ui("labelNumDiamond") as Label).text == "505K", 12.0))
	_check("bets reset", await _waitFor(func(): return data.user.listCurrentBets[0] == 0, 4.0))
	await _wait(1.5)
	await _shot("bc_5_paid")

	# ── chat + leave
	_send(PacketId.MINIGAME2_CHAT, _packet(PacketId.MINIGAME2_CHAT, func(b): _str(b, "Ann"); b.put_32(88); _str(b, "hello"); b.put_8(0)))
	await _wait(0.2)
	_check("chat box line", scene.chatBox.content.text.contains("Ann: hello"))
	_check("chat box over the machine", scene.chatBox.z_index > scene.guiBCDealer.z_index)
	await _shot("bc_6_chat_box")
	# ── help, chat panel, interact menu (screenshots only)
	scene.onBtnHelpClicked()
	await _wait(0.3)
	await _shot("bc_7_tutorial")
	scene.hideTutorial()
	scene.guiBCChat.setChatPanelVisible(true)
	await _wait(0.4)
	await _shot("bc_8_chat_panel")
	scene.guiBCChat.setChatPanelVisible(false)
	await _checkTitles(scene.guiBCChat, scene.guiBCChat.ui("scrollViewTitle"), scene.guiBCChat.ui("labelNoTitle"), "bc_8b_chat_titles")
	scene.showInteractMenu(88, "Ann", "")
	await _wait(0.5)
	await _shot("bc_9_interact")
	scene.hideInteractMenu()
	await _wait(0.4)
	_send(PacketId.MINIGAME2_LEAVE, _packet(PacketId.MINIGAME2_LEAVE, func(b): b.put_32(88); _str(b, ""); b.put_32(0); b.put_double(0); b.put_double(0)))
	await _wait(0.2)
	_check("Ann left", not scene.listGuiBCPlayers[1].visible)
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
