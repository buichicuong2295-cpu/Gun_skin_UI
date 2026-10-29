## Ranking offline: RANKING_INFO (a table + a reward table) -> red dot; RANKING_LIST_NEW (30 players, gifts per rank range)
## -> sorted, my rank; the icon; the table (rows, my row, a player's card); RANKING_REWARDS -> congratulation popup.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_ranking.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


static func _pk(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 777012
	me["level"] = 50
	var net := RankingNewModule.getInstance().getNetwork()
	var m := RankingNewModule.getInstance()
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var info := _pk(PacketId.RANKING_INFO)
	info.putShort(1); info.putShort(1); info.putInt(55)
	info.putShort(1); info.putShort(1); info.putInt(54)
	_check("info handled", net.onGameMessage(PacketId.RANKING_INFO, info.getData()))
	_check("table + reward", m.hasTable() and m.hasReward() and m.tableId == 55)
	_check("valid list request info", m.hasValidListRequestInfo())
	# a later INFO with only a reward table: the current table ids are kept (only the lists that came are read)
	var info2 := _pk(PacketId.RANKING_INFO)
	info2.putShort(0)
	info2.putShort(1); info2.putShort(1); info2.putInt(56)
	net.onGameMessage(PacketId.RANKING_INFO, info2.getData())
	_check("reward only: ids kept", not m.hasTable() and m.tableId == 55 and m.tableRewardId == 56
		and not m.hasValidListRequestInfo())
	net.onGameMessage(PacketId.RANKING_INFO, info.getData())
	_check("table again", m.hasTable() and m.tableId == 55 and m.tableRewardId == 54)
	# RankingDataBehavior: an expired table keeps its users but has no score update
	var rdb := RankingDataBehavior.new()
	var u := UserRankingData.new()
	u.setUserID(UserData.currentUserId)
	u.setUserScore(100)
	rdb.setRankingUsers([u])
	_check("no current table: no score update", rdb.getScoreUpdate() == 0)
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	var lst := _pk(PacketId.RANKING_LIST_NEW)
	lst.putInt(55); lst.putShort(1); lst.putShort(3); lst.putInt(now - 86400); lst.putInt(now + 2 * 86400)
	lst.putShort(30)
	for i in 30:
		var uid := 777000 + i
		lst.putInt(uid); lst.putString("Player %d" % i if i % 3 else "ThuyKulathuy%d" % i)
		# scores of a real table (14 digits with commas: they ran under the gifts before meow.cc.fixTextWidth)
		lst.putDouble((60.46e12 if i == 0 else (30 - i) * 24120972383.0) + (5 if uid == 777012 else 0))
		lst.putDouble(now); lst.putDouble(1000000.0 * i); lst.putShort(0)
	lst.putShort(2)
	lst.putShort(0); lst.putShort(2); lst.putByte(3)
	lst.putInt(10201); lst.putInt(1)
	lst.putInt(ItemConstants.ITEM_ID.GOLD); lst.putInt(500000); lst.putInt(ItemConstants.ITEM_ID.GEM); lst.putInt(50)
	lst.putShort(3); lst.putShort(19); lst.putByte(1); lst.putInt(ItemConstants.ITEM_ID.GOLD); lst.putInt(100000)
	net.onGameMessage(PacketId.RANKING_LIST_NEW, lst.getData())
	_check("list sorted, my rank 13", m.getListRank().size() == 30 and m.getMyRank() == 13 and m.getListRank()[0].userID == 777000)
	_check("gifts by rank", m.getListRank()[0].rewards.size() == 3 and m.getListRank()[10].rewards.size() == 1 \
		and m.getListRank()[25].rewards.is_empty())
	var icon := RankingIcon.new()
	scene.add_child(icon)
	icon.position = Vector2(80, 300)
	await get_tree().process_frame
	_check("icon: rank 13", (icon.ui("_labelRank") as Label).text == "13")
	m.isRewards = false
	m.setMyRankOld(16)
	var layer := m.showPopupMain() as RankingNewLayer
	await get_tree().process_frame
	var animMine = m.getListRank()[15] if m.getListRank().size() > 15 else null
	_check("rank up animation: a copy at the old rank, my info keeps 13", m.getMyRank() == 13 and animMine != null
		and animMine.userID == 777012 and animMine.rank == 16 and animMine != m.getMyRankInfo())
	await get_tree().create_timer(1.0).timeout
	_check("table: 30 rows, my row", layer != null and layer.getRows().size() == 30 and layer.getMyRankItem() != null)
	await _shot("ranking_table")
	var wide := 0.0
	for r in layer.getRows():
		var lp := (r.get_meta(&"item").ui("_labelPoint") as Label)
		var f: Font = lp.label_settings.font if lp.label_settings.font else lp.get_theme_font(&"font")
		wide = maxf(wide, f.get_string_size(lp.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lp.label_settings.font_size).x)
	_check("scores fit 165 px (%.0f)" % wide, wide <= 166)
	var lp1 := (layer.getRows()[1].get_meta(&"item").ui("_labelPoint") as Label)
	# 3 gifts (rank medal + 2): the leftmost one right of the score's 165 px
	var it1 = layer.getRows()[1].get_meta(&"item")
	var leftGift: Control = it1._gifts[2].ui("imageBgr")
	var f1: Font = lp1.label_settings.font if lp1.label_settings.font else lp1.get_theme_font(&"font")
	var scoreEnd: float = lp1.get_global_rect().position.x + f1.get_string_size(lp1.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		lp1.label_settings.font_size).x * lp1.get_global_transform().get_scale().x
	_check("3 gifts clear of the score (%.0f >= %.0f)" % [leftGift.get_global_rect().position.x, scoreEnd],
		leftGift.get_global_rect().position.x >= scoreEnd)
	_check("a 15 char score shrinks (%d)" % lp1.label_settings.font_size, lp1.text.length() == 15 and lp1.label_settings.font_size < 35)
	layer._scroll.scroll_to(0)
	await get_tree().create_timer(0.6).timeout
	await _shot("ranking_table_top")
	var row: Control = layer.getRows()[2]
	layer.showUserDetails(m.getListRank()[2], row.get_meta(&"item"))
	await get_tree().create_timer(0.4).timeout
	_check("player card", layer._userDetails != null and layer._userDetails.visible)
	await _shot("ranking_detail")
	# RootPopup closes on a touch outside the panel, not inside it
	var card := layer._userDetails
	var tap := func(p: Vector2):
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = get_tree().root.get_final_transform() * p
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			await get_tree().process_frame
	await tap.call((card.ui("_imgPanel") as Control).get_global_rect().get_center())
	await get_tree().create_timer(0.3).timeout
	_check("tap on the card: stays", card.visible)
	await tap.call(Vector2(20, 1100))
	await get_tree().create_timer(0.3).timeout
	_check("tap outside the card: closed", not card.visible)
	layer.hide_popup()
	await get_tree().create_timer(0.6).timeout
	var rw := _pk(PacketId.RANKING_REWARDS)
	rw.putShort(1); rw.putShort(5); rw.putShort(3); rw.putByte(2)
	rw.putInt(ItemConstants.ITEM_ID.GOLD); rw.putInt(300000); rw.putInt(ItemConstants.ITEM_ID.GEM); rw.putInt(30)
	net.onGameMessage(PacketId.RANKING_REWARDS, rw.getData())
	await get_tree().create_timer(0.8).timeout
	var cg := scene.get_node_or_null("RankingNewPopupCongratulation")
	_check("congrat popup with 2 gifts", cg != null and cg.getRewards().size() == 2 and not m.hasReward())
	_check("congrat above the popups", cg != null and cg.z_index == RankingNewViews.Z_ORDER_TOP)
	await _shot("ranking_congrat")
	return _fail
