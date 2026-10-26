## Quest offline: fake QUEST_LIST / QUEST_CLAIM / QUEST_WEEKLY / QUEST_RENEW packets -> QuestModuleData (sort, special,
## weekly), QuestLayer rows (QuestItemWidget), claim removes the row + gift to the chest, weekly gift effect, empty state.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_quest.gd [shot_dir]
extends Node

const A := QuestConstants.QUEST_ACTION
const S := QuestConstants.QUEST_STATUS

var _fail := 0
var _shots := ""
var _redDots := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _send(p: OutPacket) -> bool:
	var data := p.getData()
	return QuestModule.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)


## quest: [id, status, action, item, total, current, [[itemId, amount]...]]
func _questList(status: int, quests: Array, specialIds: Array, ticket: int, weekly: Array, gifts: Array) -> OutPacket:
	var p := _packet(PacketId.QUEST_LIST)
	p.putByte(status)
	p.putShort(quests.size())
	for q in quests:
		p.putInt(q[0])
		p.putByte(q[1])
		p.putInt(q[2])
		p.putInt(q[3])
		p.putInt(q[4])
		p.putInt(q[5])
		p.putByte(q[6].size())
		for r in q[6]:
			p.putInt(r[0])
			p.putInt(r[1])
	p.putByte(specialIds.size())
	for id in specialIds:
		p.putInt(id)
	p.putInt(ticket)
	if status == QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL:
		for v in weekly:
			p.putInt(v)
	p.putByte(gifts.size())
	for g in gifts:
		p.putInt(g[0])
		p.putInt(g[1])
	p.putInt(5)  # quick finish cost
	p.putInt(ItemConstants.ITEM_ID.GEM)
	p.putByte(1)  # used refreshes
	p.putByte(3)  # refreshes
	return p


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	SystemModule.GAME_FUNCTION["QUEST_WEEKLY"] = true
	var data := QuestModuleData.getInstance()
	data.reset()
	EventBus.addListenerToNode(self, QuestConstants.EVENT_UPDATE_REDDOT, func(_v): _redDots += 1)
	var GOLD := ItemConstants.ITEM_ID.GOLD
	var GEM := ItemConstants.ITEM_ID.GEM
	var EXP := ItemConstants.ITEM_ID.EXP
	var FT := RoomConstants.FishType
	var quests := [
		[1, S.PROCESSING, A.FREEMODE_PLAY, 0, 10, 3, [[GOLD, 5000]]],
		[2, S.FINISHED, A.FISH_CATCH, FT.GOLDFISH, 20, 20, [[GOLD, 10000], [EXP, 300]]],
		[3, S.PROCESSING, A.FINISH_ALL, 0, 5, 1, [[GEM, 10], [GOLD, 20000], [EXP, 1000]]],
		[4, S.PROCESSING, A.GUN_CATCH, 100, 15, 7, [[GOLD, 0], [EXP, 200]]],
		[5, S.PROCESSING, A.WHEEL_TURN, 0, 2, 0, [[GOLD, 3000]]],
	]
	_check("QUEST_LIST handled", _send(_questList(QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL, quests, [5], 20,
		[3, 10, 20], [[GOLD, 50000], [GEM, 30], [ItemConstants.ITEM_ID.MEDAL, 100]])))
	var list := data.getListQuests()
	_check("5 quests", list.size() == 5)
	_check("sorted: finished first, then special", list[0].getId() == 2 and list[1].isSpecial() and list[2].isSpecial())
	_check("FINISH_ALL + listed id are special", data.getQuest(3).isSpecial() and data.getQuest(5).isSpecial())
	_check("zero amount rewards dropped", data.getQuest(4).getListItems().size() == 1)
	_check("weekly / gifts / quick finish / refreshes", data.weekly == 3 and data.max1 == 10 and data.max2 == 20 \
		and data.getListGift().size() == 3 and data.getQuickFinishCost() == 5 and data.remainOfRefresh == 2 and data.numOfRefresh == 3)
	_check("red dot (finished quest)", data.hasRedDot() and _redDots >= 1)
	_check("descriptions filled", not data.getQuest(2).getDescription().contains("@num@") \
		and data.getQuest(2).getDescription() != "" and not data.getQuest(4).getDescription().contains("@item@"))
	print("  desc: ", data.getQuest(2).getDescription(), " | ", data.getQuest(4).getDescription(), " | ", data.getQuest(5).getDescription())

	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var layer := QuestModule.getInstance().showQuestLayer()
	await get_tree().create_timer(0.6).timeout
	_check("quest layer shown", layer != null and QuestModule.getInstance().getQuestLayer() == layer)
	if layer == null:
		return _fail
	_check("5 rows", layer._tableViewItems.get_item_count() == 5)
	var first: QuestItemWidget = layer.getItem(2)
	_check("finished row: green box, gift status", first and first.status == S.FINISHED)
	_check("finished row shows 2 rewards", first and first.listImageReward.filter(func(i): return i.visible).size() == 2)
	_check("not empty", not layer.ui("imageFinishAll").visible)
	_check("progress 3/10", (layer.ui("labelProgress2") as Label).text == "3/10")
	_check("quick finish visible", layer.ui("btnQuickFinish").visible)
	await _shot("quest_layer")
	layer.showHintGift()
	await get_tree().create_timer(0.5).timeout
	_check("hint gift shown", layer.ui("nodeHintGift").visible and (layer.ui("labelAmountGift1") as Label).text != "")
	await _shot("quest_hint")

	# claim quest 2 -> weekly gifts arrive first (QUEST_WEEKLY), then QUEST_CLAIM ok
	data.setClaimingQuestId(2)
	var pw := _packet(PacketId.QUEST_WEEKLY)
	pw.putByte(2)
	pw.putInt(GOLD)
	pw.putInt(50000)
	pw.putInt(GEM)
	pw.putInt(30)
	_send(pw)
	_check("weekly gifts kept on the layer", layer.gifts.size() == 2)
	var pc := _packet(PacketId.QUEST_CLAIM)
	pc.putByte(1)
	pc.putInt(10)
	pc.putInt(10)
	pc.putInt(20)
	pc.putShort(0)
	pc.putInt(0)
	_send(pc)
	_check("claim removes quest 2", data.getQuest(2) == null and not data.hasRedDot())
	await get_tree().create_timer(1.6).timeout
	_check("row removed", layer._tableViewItems.get_item_count() == 4)
	_check("weekly effect started", layer.get_node_or_null("backGroundGift2") != null or layer.nodeGifts.size() > 0)
	await _shot("quest_weekly_gift")
	await get_tree().create_timer(5.5).timeout
	_check("weekly effect ends after 5 s", layer.nodeGifts.is_empty())

	# claim failure -> popup
	data.setClaimingQuestId(1)
	pc = _packet(PacketId.QUEST_CLAIM)
	pc.putByte(-3)
	for i in 3:
		pc.putInt(0)
	pc.putShort(0)
	pc.putInt(0)
	_send(pc)
	await get_tree().process_frame
	_check("claim failed popup", scene.get_node_or_null("popup_claim_quest_failed") != null)
	(scene.get_node("popup_claim_quest_failed") as Node).queue_free()

	# everything claimed: empty list, renew 20 gems, 2/3 refreshes left
	_send(_questList(QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL, [], [], 20, [10, 10, 20], []))
	await get_tree().create_timer(0.3).timeout
	_check("empty state + renew", layer.ui("imageFinishAll").visible and layer.ui("btnRenew").visible \
		and (layer.ui("labelBtnRenewGem") as Label).text == "20")
	await _shot("quest_empty")
	layer.onBtnCloseClicked()
	await get_tree().create_timer(0.5).timeout
	_check("layer closed", not is_instance_valid(layer) or not layer.is_inside_tree())

	# all done with the VIP box (checkAndVipPanel): the texts move down, their fonts keep the JS sizes
	# (the 2-line reborn note fits 433 by its widest line, not both lines added up)
	var pack := VipData.Info.new()
	pack.setType(VipConstants.TYPE_GOLD)
	VipData.getInstance().setPacks([pack])
	layer = QuestModule.getInstance().showQuestLayer()
	await get_tree().create_timer(0.6).timeout
	_check("VIP box + empty state", layer._pnlVip != null and layer.ui("imageFinishAll").visible)
	_check("reborn note keeps font 20", Utility._settings(layer.ui("labelLevelReward")).font_size == 20)
	_check("finish all keeps font 25", Utility._settings(layer.ui("labelFinishAll")).font_size == 25)
	await _shot("quest_empty_vip")
	layer.onBtnCloseClicked()
	await get_tree().create_timer(0.5).timeout
	VipData.getInstance().setPacks([])
	return _fail
