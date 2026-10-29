## Streak offline: STREAK_INFO (protobuf) -> data, red dot; StreakPopup (mascot, milestones on the bar, quest);
## STREAK_QUEST_UPDATE completes the quest -> streak up; claim quest / milestone; missed days -> restore box.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_streak.gd [shot_dir]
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


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return StreakManager.getInstance().getNetworkHandler().onGameMessage(cmd, _proto(cmd, "streak." + type, msg))


func _info(cur: int, claimed: int, questCur: int, missed: int) -> Dictionary:
	var gold := ItemConstants.ITEM_ID.GOLD
	return {"currentStreak": cur, "claimedDay": claimed, "topPercent": 8, "useDiamondCnt": 0,
		"milestones": [{"day": 10, "rewards": [{"itemId": gold, "amount": 1000}]},
			{"day": 1, "rewards": [{"itemId": gold, "amount": 100}]},
			{"day": 3, "rewards": [{"itemId": gold, "amount": 300}]},
			{"day": 5, "rewards": [{"itemId": ItemConstants.ITEM_ID.GEM, "amount": 2}]},
			{"day": 20, "rewards": [{"itemId": gold, "amount": 5000}]}],
		"dailyQuest": {"questType": QuestConstants.QUEST_ACTION.FISH_CATCH, "current": questCur, "required": 15,
			"isClaimed": false, "reward": {"itemId": gold, "amount": 1000}, "currentWeekDay": 2,
			"weekDays": [0, 0, 1, 1, 1, 1, 1].map(func(st): return {"status": st, "reward": {"itemId": gold, "amount": 500}})},
		"restoreInfo": {"requiredDiamond": 10, "expiredSeconds": int(TimeUtil.now()) + 3600, "checkpointStreak": 1,
			"missedDays": missed}}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	LobbyModule.getInstance().getMyUserInfo()["userId"] = 999005
	LobbyModule.getInstance().getMyUserInfo()["ticket"] = 100.0
	UserData.setNumberFromKey(StreakData.CACHE_LAST_STREAK, 4, true)
	UserData.setNumberFromKey(StreakData.CACHE_LAST_SHOWN_STREAK, 4, true)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var m := StreakManager.getInstance()
	var d := m.getData()
	_check("STREAK_INFO handled", _send(ProtoCmd.STREAK_INFO, "ResponseStreakInfo", _info(4, 1, 12, 0)))
	_check("data: milestones sorted, quest", d.getCurrentStreak() == 4 and d.getMilestones()[0].getDay() == 1 \
		and d.getDailyQuest().getCurrentValue() == 12 and not d.getDailyQuest().canClaim())
	_check("red dot: milestone 3 reached, not claimed", m.hasRedDot() and not m.isLostStreak())
	var view := m.showView(scene) as StreakPopup
	await get_tree().create_timer(1.0).timeout
	_check("popup shown, registered", view != null and m.getView() == view)
	var ml := view.milestoneLayout
	_check("5 milestones, statuses", ml._widgets.size() == 5 and ml._widgets[0].getStatus() == StreakMilestoneWidget.STATUS_CLAIMED \
		and ml._widgets[1].getStatus() == StreakMilestoneWidget.STATUS_COMPLETED and ml._widgets[2].getStatus() == StreakMilestoneWidget.STATUS_NEXT)
	_check("streak number + quest doing", (view.character.n("_txtStreakNumber") as Label).text == "4" \
		and view.questWidget._state == view.QuestWidget.STATE_DOING and (view.questWidget.n("_txtProgressValue") as Label).text == "12/15")
	await _shot("streak")
	# quest done -> streak 5
	_send(ProtoCmd.STREAK_QUEST_UPDATE, "ResponseStreakQuestUpdate", {"progress": 15, "currentStreak": 5, "topPercent": 8})
	await get_tree().create_timer(2.5).timeout
	_check("streak up, claim shown", d.getCurrentStreak() == 5 and view.questWidget._state == view.QuestWidget.STATE_COMPLETE \
		and (view.character.n("_txtStreakNumber") as Label).text == "5" and m.hasPendingStreakUp())
	_check("milestone 5 completed now", ml._widgets[2].getStatus() == StreakMilestoneWidget.STATUS_COMPLETED)
	await _shot("streak_up")
	# claim quest
	_send(ProtoCmd.STREAK_CLAIM_QUEST, "ResponseStreakClaimQuest", {"resultCode": 1, "reward": {"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 1000}})
	await get_tree().create_timer(0.5).timeout
	_check("quest claimed", d.getDailyQuest().isClaimed() and view.questWidget._state == view.QuestWidget.STATE_CLAIMED \
		and not m.hasPendingStreakUp())
	# the daily reward popup: reward + week, the bar over T2-T3 grows to today (T4)
	var drp: StreakDailyRewardPopup = null
	for c in scene.get_children():
		if c is StreakDailyRewardPopup:
			drp = c
	_check("daily reward popup with the reward", drp != null and drp.ui("_layoutReward").visible 		and drp.calendar.getWeekDayWidgets().size() == 7)
	if drp:
		var bar: Control = drp.calendar._imgBgPrgress
		_check("bar over the 2 days before today", bar.visible and is_equal_approx(bar.offset_right, drp.calendar._getRightXForDay(1)))
		await get_tree().create_timer(1.8).timeout
		_check("bar grown to today, check shown", is_equal_approx(bar.offset_right, drp.calendar._getRightXForDay(2)) 			and drp.calendar.getWeekDayWidgets()[2]._imgCheck.visible and d.isDailyRewardAnimPlayed())
		await _shot("streak_daily_reward")
		drp._close()
		await get_tree().create_timer(0.6).timeout
		# again (info, from the quest widget): final state at once, no reward
		drp = m.showDailyRewardPopup()
		await get_tree().process_frame
		_check("daily reward again: final state, no reward", not drp.ui("_layoutReward").visible 			and is_equal_approx(drp.calendar._imgBgPrgress.offset_right, drp.calendar._getRightXForDay(2)))
		await get_tree().create_timer(0.6).timeout
		await _shot("streak_daily_reward_info")
		drp._close()
		await get_tree().create_timer(0.6).timeout
	# claim milestones up to 5
	_send(ProtoCmd.STREAK_CLAIM_MILESTONE, "ResponseStreakClaimMilestone", {"resultCode": 1, "claimedDay": 5, "topPercent": 8,
		"rewards": [{"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 300}, {"itemId": ItemConstants.ITEM_ID.GEM, "amount": 2}]})
	await get_tree().create_timer(0.5).timeout
	_check("milestones claimed, no red dot", ml._widgets[1].getStatus() == StreakMilestoneWidget.STATUS_CLAIMED \
		and ml._widgets[2].getStatus() == StreakMilestoneWidget.STATUS_CLAIMED and not m.hasRedDot())
	var rp: StreakRewardPopup = null
	for c in scene.get_children():
		if c is StreakRewardPopup:
			rp = c
	_check("reward popup: 2 items, top text", rp != null and rp.getRewardWidgets().size() == 2 and rp.ui("_txtTop").visible)
	await _shot("streak_milestone_reward")
	if rp:
		rp._close()
		await get_tree().create_timer(0.7).timeout
		# the flying icons draw above the streak popup (they flew under it)
		var fx := scene.get_node_or_null("StreakCollectFx") as Control
		_check("collect icons above the popups", fx != null and fx.z_index > view.z_index 			and not fx.find_children("collect_item", "Sprite2D", true, false).is_empty())
		await _shot("streak_milestone_collect")
		await get_tree().create_timer(1.4).timeout
	for c in scene.get_children():
		if c is ClaimItemLayer or c is StreakRewardPopup:
			c.queue_free()
	# VIP daily gifts (VIP_CLAIM_DAILY_GIFT): the icons fly from the gift box above the streak popup
	await get_tree().create_timer(0.6).timeout
	VipData.getInstance().setCanClaimDailyGifts(true)
	view.onCollectVipDailyGifts([ItemGiftData.create(ItemConstants.ITEM_ID.GOLD, 5000),
		ItemGiftData.create(ItemConstants.ITEM_ID.GEM, 20)])
	VipData.getInstance().setCanClaimDailyGifts(false)
	await get_tree().create_timer(0.5).timeout
	# (a second holder gets an auto name next to the milestone one still alive)
	var vipFx: Array = PopupManager.getParentForPopup().get_children().filter(func(c): return c is Control \
		and not c.find_children("collect_item", "Sprite2D", true, false).is_empty())
	_check("VIP gift icons above the streak popup", vipFx.size() == 1 and vipFx[0].z_index > view.z_index)
	await _shot("streak_vip_collect")
	await get_tree().create_timer(2.0).timeout
	view._onBtnCloseClicked()
	await get_tree().create_timer(0.6).timeout
	# missed 2 days -> restore box
	_send(ProtoCmd.STREAK_INFO, "ResponseStreakInfo", _info(5, 5, 0, 2))
	_check("freeze", m.isStreakFreeze() and m.hasRedDot())
	view = m.showView(scene) as StreakPopup
	await get_tree().create_timer(1.0).timeout
	_check("restore box", view.restoreLayout.root.visible and not view.questWidget.root.visible \
		and (view.restoreLayout.n("_txtDiamondAmount") as Label).text == "10")
	await _shot("streak_restore")
	_send(ProtoCmd.STREAK_RESTORE, "ResponseRestoreStreak", {"isRestore": true, "currentStreak": 5, "ticket": 90,
		"restoreInfo": {"requiredDiamond": 0, "expiredSeconds": 0, "checkpointStreak": 1, "missedDays": 0}})
	await get_tree().create_timer(0.8).timeout
	_check("restored", not m.isStreakFreeze() and not view.restoreLayout.root.visible and view.questWidget.root.visible \
		and LobbyModule.getInstance().getMyUserInfo()["ticket"] == 90.0)
	return _fail
