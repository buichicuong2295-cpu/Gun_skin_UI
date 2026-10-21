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
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	var lst := _pk(PacketId.RANKING_LIST_NEW)
	lst.putInt(55); lst.putShort(1); lst.putShort(3); lst.putInt(now - 86400); lst.putInt(now + 2 * 86400)
	lst.putShort(30)
	for i in 30:
		var uid := 777000 + i
		lst.putInt(uid); lst.putString("Player %d" % i); lst.putDouble((30 - i) * 1000.0 + (5 if uid == 777012 else 0))
		lst.putDouble(now); lst.putDouble(1000000.0 * i); lst.putShort(0)
	lst.putShort(2)
	lst.putShort(0); lst.putShort(2); lst.putByte(2)
	lst.putInt(ItemConstants.ITEM_ID.GOLD); lst.putInt(500000); lst.putInt(ItemConstants.ITEM_ID.GEM); lst.putInt(50)
	lst.putShort(3); lst.putShort(19); lst.putByte(1); lst.putInt(ItemConstants.ITEM_ID.GOLD); lst.putInt(100000)
	net.onGameMessage(PacketId.RANKING_LIST_NEW, lst.getData())
	_check("list sorted, my rank 13", m.getListRank().size() == 30 and m.getMyRank() == 13 and m.getListRank()[0].userID == 777000)
	_check("gifts by rank", m.getListRank()[0].rewards.size() == 2 and m.getListRank()[10].rewards.size() == 1 \
		and m.getListRank()[25].rewards.is_empty())
	var icon := RankingIcon.new()
	scene.add_child(icon)
	icon.position = Vector2(80, 300)
	await get_tree().process_frame
	_check("icon: rank 13", (icon.ui("_labelRank") as Label).text == "13")
	m.isRewards = false
	m.setMyRankOld(13)
	var layer := m.showPopupMain() as RankingNewLayer
	await get_tree().create_timer(1.0).timeout
	_check("table: 30 rows, my row", layer != null and layer.getRows().size() == 30 and layer.getMyRankItem() != null)
	await _shot("ranking_table")
	var row: Control = layer.getRows()[2]
	layer.showUserDetails(m.getListRank()[2], row.get_meta(&"item"))
	await get_tree().create_timer(0.4).timeout
	_check("player card", layer._userDetails != null and layer._userDetails.visible)
	await _shot("ranking_detail")
	layer.hide_popup()
	await get_tree().create_timer(0.6).timeout
	var rw := _pk(PacketId.RANKING_REWARDS)
	rw.putShort(1); rw.putShort(5); rw.putShort(3); rw.putByte(2)
	rw.putInt(ItemConstants.ITEM_ID.GOLD); rw.putInt(300000); rw.putInt(ItemConstants.ITEM_ID.GEM); rw.putInt(30)
	net.onGameMessage(PacketId.RANKING_REWARDS, rw.getData())
	await get_tree().create_timer(0.8).timeout
	var cg := scene.get_node_or_null("RankingNewPopupCongratulation")
	_check("congrat popup with 2 gifts", cg != null and cg.getRewards().size() == 2 and not m.hasReward())
	await _shot("ranking_congrat")
	return _fail
