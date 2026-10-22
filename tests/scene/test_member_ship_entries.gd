## Membership entry points offline (MEMBER_SHIP_RANK_INFO card 2, active): shop token rate + BUFF_EVENT_TOKEN, quest
## layer membership box (all done state), streak popup hint / restore count (StreakKeep days) + its tap area,
## profile with a card (ProfileLayerWithMemberShip, the 6 card layouts, membership info -> membership popup),
## map saga: buy membership -> not available popup, VIP condition -> membership popup / not available popup.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_member_ship_entries.gd [shot_dir]
extends Node

const CB := ProtoEnum.membership.CardBenefit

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


static func _proto(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([1, cmd >> 8, cmd & 255, 0])
	var n := PackedByteArray()
	n.resize(4)
	n.encode_s32(0, body.size())
	return b + n + body


func _info(level: int, active: bool) -> PackedByteArray:
	var now := Time.get_unix_time_from_system()
	var cards := []
	for lv in range(1, 7):
		cards.append({"memberId": lv, "rank": lv, "point": lv * 100, "benefits": [{"id": CB.Cost, "value": 1},
			{"id": CB.RefreshQuest, "value": lv}, {"id": CB.BuffEventToken, "value": 5 * lv},
			{"id": CB.BuffGoldLogin, "value": 10 * lv}, {"id": CB.StreakKeep, "value": lv + 1}]})
	return _proto(ProtoCmd.MEMBER_SHIP_RANK_INFO, Proto.encode("membership.ResponseMembershipRankInfo", {
		"currentMemberId": level, "currentRank": level, "expireTime": now + (30 * 86400 if active else -3600), "cost": 20000,
		"ratingTime": now + 10 * 86400, "currentPoint": 300, "relegationPoint": 500, "promotionPoint": 1000,
		"promotionPointInt": 1000, "expirePoint": 50, "memberships": cards}))


func _clear(scene: Node) -> void:
	for c in scene.get_children():
		c.queue_free()
	await get_tree().process_frame


func _text(n) -> String:
	if n is Label:
		return (n as Label).text
	if n != null and n.has_method(&"getString"):
		return n.getString()
	return ""


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 999077
	lm.getMyUserInfo()["avatar"] = "custom_2_3"
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var m := MemberShipModule.getInstance()
	var data := MemberShipData.getInstance()
	m.onDisconnect()
	# shop: no card info -> the rate alone
	_check("token rate without card info", is_equal_approx(ShopModuleData.getInstance().getTokenRate(12345), 1.0))
	_check("info handled", m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_INFO, _info(2, true)))
	_check("card 2 active", m.isActive() and data.getCurrentMemberId() == 2)
	_check("token rate + 10 % event token buff", is_equal_approx(ShopModuleData.getInstance().getTokenRate(12345), 1.1))

	# quest layer, all done: the membership box
	var ql := QuestModule.getInstance().showQuestLayer()
	await get_tree().create_timer(0.6).timeout
	ql.setEmpty(true)
	await get_tree().process_frame
	var box := ql._pnlMemberShip
	_check("quest membership box shown when all done", box != null and box.visible and box.get_parent() == ql.ui("imagePannel"))
	_check("quest box: +2 refreshes", box != null and (box.ui("_txtNote") as Label).text.contains("2"))
	await _shot("entries_quest_member_box")
	ql.setEmpty(false)
	_check("quest box hidden with quests", box != null and not box.visible)
	ql.setEmpty(true)
	ql.onBtnCloseClicked()
	await get_tree().create_timer(0.5).timeout
	await _clear(scene)

	# streak popup: hint with the card name / +20 %, restore count x/3
	var sm := StreakManager.getInstance()
	var gold := ItemConstants.ITEM_ID.GOLD
	var streakInfo := {"currentStreak": 4, "claimedDay": 1, "topPercent": 8, "useDiamondCnt": 1,
		"milestones": [1, 3, 5, 10, 20].map(func(d): return {"day": d, "rewards": [{"itemId": gold, "amount": 100 * d}]}),
		"dailyQuest": {"questType": QuestConstants.QUEST_ACTION.FISH_CATCH, "current": 2, "required": 15,
			"isClaimed": false, "reward": {"itemId": gold, "amount": 1000}, "currentWeekDay": 2,
			"weekDays": [0, 0, 1, 1, 1, 1, 1].map(func(st): return {"status": st, "reward": {"itemId": gold, "amount": 500}})},
		"restoreInfo": {"requiredDiamond": 10, "expiredSeconds": int(TimeUtil.now()) + 3600, "checkpointStreak": 1,
			"missedDays": 0}}
	sm.getNetworkHandler().onGameMessage(ProtoCmd.STREAK_INFO, _proto(ProtoCmd.STREAK_INFO,
		Proto.encode("streak.ResponseStreakInfo", streakInfo)))
	var view := sm.showView(scene) as StreakPopup
	await get_tree().create_timer(1.0).timeout
	if view:
		var ml := view.milestoneLayout
		var hint := _text(ml.n("_txtMembershipHint"))
		_check("streak hint: card name + 20 %", hint.contains(Localization.text("txt_member_ship_card_2")) and hint.contains("+20%"))
		_check("streak restore count 1/3", _text(ml.n("_txtRestoreCount")).contains("1/3"))
		var area := ml._btnMembershipHint
		_check("streak hint tap area over the hint", area != null and area.size.x > 20 and area.visible)
		await _shot("entries_streak")
		area.gui_input.emit(_click(false))
		await get_tree().process_frame
		_check("hint tap -> membership popup", scene.get_node_or_null("MemberShipPopup") != null)
		await _shot("entries_streak_member_popup")
	else:
		_check("streak popup shown", false)
	await _clear(scene)

	# profile with a card: every card layout
	for lv in range(1, 7):
		data.setCurrentMemberId(lv)
		var layer := ProfileLayer.showLayer()
		await get_tree().create_timer(0.6).timeout
		_check("profile card %d: membership layout" % lv, layer is ProfileLayerWithMemberShip and layer._cardId == lv)
		_check("profile card %d: ranking tab active, others transparent" % lv, layer and layer._index == ProfileLayer.INDEX.RANKING \
			and (layer._btns[ProfileLayer.INDEX.RANKING] as CanvasItem).self_modulate.a == 1.0 \
			and (layer._btns[ProfileLayer.INDEX.REBORN] as CanvasItem).self_modulate.a == 0.0)
		if lv == 2 or lv == 5:
			await _shot("entries_profile_card_%d" % lv)
			layer._onBtnFeatureClicked(ProfileLayer.INDEX.REBORN)
			await get_tree().create_timer(0.4).timeout
			await _shot("entries_profile_card_%d_reborn" % lv)
		if lv == 6:
			layer._onLayoutMembershipInfoPressed()
			await get_tree().create_timer(0.5).timeout
			_check("membership info -> membership popup", scene.get_node_or_null("MemberShipPopup") != null)
		ProfileLayer.hideLayer()
		await _clear(scene)
		await get_tree().create_timer(0.1).timeout
	data.setCurrentMemberId(2)
	# no card: the plain profile
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_INFO, _info(2, false))
	var plain := ProfileLayer.showLayer()
	await get_tree().create_timer(0.3).timeout
	_check("no card: plain profile", plain != null and not (plain is ProfileLayerWithMemberShip))
	await _clear(scene)

	# map saga
	var base := MapSagaBase.new()
	base.showPopupBuyMemberShip()
	await get_tree().process_frame
	_check("map saga buy membership -> not available popup", scene.get_node_or_null("MemberShipNotAvailablePopup") != null)
	await _shot("entries_map_saga_not_available")
	await _clear(scene)
	var cond := MapSagaCondition.new()
	cond.setCondition(MapSagaConstants.CONDITION.VIP_GOLD_AT_LEAST)
	var ms := MapSagaQuestMilestone.create()
	ms._data = cond
	ms.redirectToFeature()
	await get_tree().process_frame
	_check("VIP condition, no card -> not available popup", scene.get_node_or_null("MemberShipNotAvailablePopup") != null)
	await _clear(scene)
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_INFO, _info(2, true))
	ms.redirectToFeature()
	await get_tree().process_frame
	_check("VIP condition, card -> membership popup", scene.get_node_or_null("MemberShipPopup") != null)
	ms.free()
	await _clear(scene)
	return _fail


static func _click(pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	return e
