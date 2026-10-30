## Offline test of Lật Cá: fake server packets drive enter -> round start (deal) -> betting -> my bet -> a player joins
## and bets -> result (I win) -> balls open -> coins fly to me -> "Thắng +N".
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_minigame_latca.gd [shot_dir]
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
	LatCaModule.getInstance().onGameMessage(cmd, _packet(cmd, fn))


func _str(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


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
	UserData.setBoolFromKey(LatCaModule.CACHED_KEY_LATCA_TUTORIAL + "50", true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LATCA, func(): return LatCaScene.new())

	# ── enter: Bob is seated and has already bet
	_send(PacketId.MINIGAME3_ENTER, func(b: StreamPeerBuffer):
		b.put_double(800000)
		b.put_8(3); b.put_double(10000); b.put_double(50000); b.put_double(100000)
		b.put_32(0); b.put_32(0)
		b.put_8(1)
		b.put_32(77); _str(b, "Bob"); _str(b, ""); b.put_16(0); b.put_double(0); b.put_32(9); b.put_8(1))
	_check("scene opened", await _waitFor(func(): return is_instance_valid(LatCaScene.instance), 3.0))
	var scene: LatCaScene = LatCaScene.instance
	_check("rating badge: the loose particular/rating.png", (scene.ui("imgRating") as TextureRect).texture == ResMgr.getTexture(Res.rating_png))
	await _wait(0.5)
	var data := LatCaModule.getInstance().getData()
	_check("bet buttons", (scene.guiLatCaUser._label(0) as Label).text == "10K" and data.indexActiveBetButton == 1)
	_check("my gold", (scene.guiLatCaUser.ui("labelNumGold") as Label).text == "800K")
	_check("Bob seated", scene.listGuiLatCaPlayers[0].visible and scene.listGuiLatCaPlayers[0].playerId == 77)
	await _shot("lc_1_enter")

	# ── round starts: deal, "đặt đế", betting opens
	_send(PacketId.MINIGAME3_STATUS, func(b): b.put_32(1); b.put_32(LatCaModule.STATUS_STARTED); b.put_32(15))
	_check("dealing", scene.isDealing())
	_check("my ball dealt", await _waitFor(func(): return scene.guiLatCaUser.hasBall(), 2.0))
	_check("betting opens", await _waitFor(func(): return data.flagCanBet and (scene.ui("btnBet") as Control).visible, 6.0))
	_check("Bob's ball lit (bet before I came)", scene.listGuiLatCaPlayers[0].hasBet())
	await _shot("lc_2_betting")

	# ── my bet 50,000
	_send(PacketId.MINIGAME3_BET, func(b): b.put_8(1); b.put_32(50); b.put_double(50000); b.put_double(750000); b.put_8(2))
	await _wait(0.5)
	_check("my bet bar", (scene.guiLatCaUser.ui("labelGoldBetting") as Label).text == "50K")
	_check("coins on the table", scene.listBetGold.size() >= 15)
	_check("pot = 2 x 95 %", await _waitFor(func(): return scene.curGoldWin == 95000, 1.5))
	# ── Ann joins and bets
	_send(PacketId.MINIGAME3_JOIN, func(b): b.put_32(88); _str(b, "Ann"); _str(b, ""); b.put_double(90000); b.put_16(0); b.put_double(0); b.put_32(3))
	await _wait(0.2)
	_check("Ann seated", scene.listGuiLatCaPlayers[1].visible)
	_send(PacketId.MINIGAME3_BET, func(b): b.put_8(1); b.put_32(88); b.put_double(50000); b.put_double(40000); b.put_8(3))
	await _wait(1.0)
	_check("Ann bet", scene.listGuiLatCaPlayers[1].hasBet())
	# ── a second JOIN for Bob (joined while I entered): same seat, bet kept, no extra seat
	_send(PacketId.MINIGAME3_JOIN, func(b): b.put_32(77); _str(b, "Bob"); _str(b, ""); b.put_double(0); b.put_16(0); b.put_double(0); b.put_32(9))
	await _wait(0.2)
	var bobSeats := data.listPlayers.filter(func(p): return p and p.userId == 77).size()
	_check("Bob JOIN again: one seat, bet kept", bobSeats == 1 and data.listPlayers[0].userId == 77 and data.listPlayers[0].isBet())
	# ── Cid joins; his bet packet is lost: the result must still show and light his ball
	_send(PacketId.MINIGAME3_JOIN, func(b): b.put_32(99); _str(b, "Cid"); _str(b, ""); b.put_double(90000); b.put_16(0); b.put_double(0); b.put_32(3))
	await _wait(0.2)
	var cid := scene.getPlayer(99)
	_check("Cid seated, no ball", cid != null and not cid.hasBall())
	await _shot("lc_3_bets")

	# ── result: I win with fish 17
	_send(PacketId.MINIGAME3_STATUS, func(b): b.put_32(1); b.put_32(LatCaModule.STATUS_RESULT); b.put_32(0))
	_send(PacketId.MINIGAME3_RESULT, func(b: StreamPeerBuffer):
		b.put_8(4)
		b.put_32(50); b.put_32(16); b.put_double(20); b.put_32(30)
		b.put_32(77); b.put_32(3); b.put_double(0); b.put_32(9)
		b.put_32(88); b.put_32(8); b.put_double(0); b.put_32(3)
		b.put_32(99); b.put_32(5); b.put_double(0); b.put_32(3)
		b.put_32(50); b.put_double(142500); b.put_double(892500))
	_check("result effect", scene.resultEffect)
	_check("balls opening", await _waitFor(func(): return scene.numPlayer == 4, 3.0))
	_check("Cid's ball forced on and lit from the result", cid.hasBall() and cid.isCardActive())
	await _wait(2.5)
	await _shot("lc_4_open")
	_check("coins flew to me + my gold", await _waitFor(func(): return (scene.guiLatCaUser.ui("labelNumGold") as Label).text == "892K", 12.0))
	_check("result over", await _waitFor(func(): return not scene.resultEffect, 4.0))
	await _wait(0.6)
	await _shot("lc_5_win")
	# ── layout shots: chat panel, interact menu on Bob, tutorial (help)
	scene.guiLatCaChat.setChatPanelVisible(true)
	await _wait(0.6)
	await _shot("lc_6_chat")
	scene.guiLatCaChat.setChatPanelVisible(false)
	await _checkTitles(scene.guiLatCaChat, scene.guiLatCaChat.ui("scrollViewTitle"), scene.guiLatCaChat.ui("labelNoTitle"), "lc_6b_chat_titles")
	LatCaModule.getInstance().showInteractMenu(77)
	await _wait(0.8)
	await _shot("lc_7_interact")
	scene.hideInteractMenu()
	await _wait(0.6)
	scene.showTutorial()
	await _wait(0.6)
	await _shot("lc_8_tutorial")
	scene.hideTutorial()
	# emoticons from the edge seats (Bob left, Ann right)
	scene.playerChat(77, "emo_1.png", true)
	scene.playerChat(88, "emo_2.png", true)
	await _wait(0.6)
	await _shot("lc_9_emo")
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
