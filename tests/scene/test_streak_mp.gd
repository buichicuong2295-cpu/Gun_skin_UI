## StreakMPPopup offline: STREAK_INFO (8 milestones) -> StreakPopup -> tap the milestone bar = the all-milestones popup
## (claimed / claim button / next by day, progress badge at my streak, gift hint); claim -> STREAK_CLAIM_MILESTONE
## hides it. Then a streak past the last normal milestone (progress inside the final widget) and the final one
## reached (its claim button). Also: StreakFireIcon follows STREAK_UPDATE_DAY, VIP daily gifts light the red dot.
## Run: godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_streak_mp.gd [shot_dir]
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


func _info(cur: int, claimed: int) -> Dictionary:
	var gold := ItemConstants.ITEM_ID.GOLD
	var gem := ItemConstants.ITEM_ID.GEM
	var ms := []
	for d in [[1, gold, 1000], [3, gold, 3000], [5, gem, 2], [7, gold, 7000], [10, gold, 10000], [15, gem, 10],
			[20, gold, 50000], [30, gold, 1000000]]:
		ms.append({"day": d[0], "rewards": [{"itemId": d[1], "amount": d[2]}]})
	return {"currentStreak": cur, "claimedDay": claimed, "topPercent": 8, "useDiamondCnt": 0, "milestones": ms,
		"dailyQuest": {"questType": QuestConstants.QUEST_ACTION.FISH_CATCH, "current": 3, "required": 15,
			"isClaimed": false, "reward": {"itemId": gold, "amount": 1000}, "currentWeekDay": 2,
			"weekDays": [0, 0, 1, 1, 1, 1, 1].map(func(st): return {"status": st, "reward": {"itemId": gold, "amount": 500}})},
		"restoreInfo": {"requiredDiamond": 0, "expiredSeconds": 0, "checkpointStreak": 1, "missedDays": 0}}


func _findMP(scene: Node) -> StreakMPPopup:
	for c in scene.get_children():
		if c is StreakMPPopup and not c.is_queued_for_deletion():
			return c
	return null


func _states(mp: StreakMPPopup) -> Array:
	var out := []
	for w in mp._milestones:
		out.append(w.getState())
	out.append(mp._finalMilestone.getState())
	return out


## the streak popup, then the milestone bar's tap
func _openMP(scene: Control) -> Array:
	var view := StreakManager.getInstance().showView(scene) as StreakPopup
	await get_tree().create_timer(0.8).timeout
	view.milestoneLayout._pressedCallback.call()
	await get_tree().create_timer(1.2).timeout
	return [view, _findMP(scene)]


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	LobbyModule.getInstance().getMyUserInfo()["userId"] = 999006
	UserData.setNumberFromKey(StreakData.CACHE_LAST_STREAK, 6, true)
	UserData.setNumberFromKey(StreakData.CACHE_LAST_SHOWN_STREAK, 6, true)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var m := StreakManager.getInstance()
	var d := m.getData()
	_check("STREAK_INFO handled", _send(ProtoCmd.STREAK_INFO, "ResponseStreakInfo", _info(6, 1)))
	var mpData := m.getDataForMP()
	_check("data for MP: 8 milestones by day, accumulate = streak", mpData.getMilestones().size() == 8 \
		and mpData.getNormalMilestones().size() == 7 and mpData.getFinalMilestone().getAccumulate() == 30 \
		and mpData.getCurrentAccumulate() == 6)
	d.setCurrentStreak(6)
	_check("setCurrentStreak follows into the MP data", mpData.getCurrentAccumulate() == 6)
	var r := await _openMP(scene)
	var view: StreakPopup = r[0]
	var mp: StreakMPPopup = r[1]
	_check("bar tap opens StreakMPPopup", mp != null and view._streakMPPopup == mp)
	var barRoot: Control = view.milestoneLayout.n("_root")
	_check("the tap area is the milestone layout's own _root", barRoot.get_parent() == view.milestoneLayout.root 		and barRoot.mouse_filter == Control.MOUSE_FILTER_STOP)
	if mp == null:
		return _fail + 1
	var C := StreakMilestoneWidget.STATUS_CLAIMED
	var D := StreakMilestoneWidget.STATUS_COMPLETED
	var N := StreakMilestoneWidget.STATUS_NEXT
	_check("states: 1 claimed, 3 / 5 to claim, 7.. next", _states(mp) == [C, D, D, N, N, N, N, N])
	var w3 = mp._milestones[1]
	_check("claim button / claimed mark", w3.ui("_btnClaim").visible and not w3.ui("_nodeClaimed").visible \
		and mp._milestones[0].ui("_nodeClaimed").visible and not mp._milestones[3].ui("_btnClaim").visible)
	_check("day + amount texts", (w3.ui("_txtToken") as Label).text == "3" and (mp._txtCurrentToken as Label).text == "6" \
		and (w3.ui("_txtItemAmount") as Label).text != "")
	_check("amount frame at least 91 wide", (w3.ui("_imgAmount") as Control).size.x >= 91)
	_check("the list scrolls (content taller than the view)", mp._innerHeight > mp._scrollView.size.y)
	await _shot("streak_mp")
	# gift hint
	mp._milestones[2]._onItemTouched()
	await get_tree().create_timer(0.4).timeout
	var hint := mp._hintDelegate.getHint()
	_check("gift hint shown", hint != null and hint.visible)
	await _shot("streak_mp_hint")
	# claim (no server: the reply is fed in) -> the MP popup closes, the bar updates
	mp._milestones[1]._claim()
	_send(ProtoCmd.STREAK_CLAIM_MILESTONE, "ResponseStreakClaimMilestone", {"resultCode": 1, "claimedDay": 5,
		"topPercent": 8, "rewards": [{"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 3000}, {"itemId": ItemConstants.ITEM_ID.GEM, "amount": 2}]})
	await get_tree().create_timer(1.0).timeout
	_check("claim hides the MP popup", view._streakMPPopup == null and _findMP(scene) == null and d.getClaimedDay() == 5)
	for c in scene.get_children():
		if c is StreakRewardPopup or c is ClaimItemLayer:
			c.queue_free()
	await get_tree().create_timer(0.3).timeout
	# again: 1..5 claimed
	view.milestoneLayout._pressedCallback.call()
	await get_tree().create_timer(1.2).timeout
	mp = _findMP(scene)
	_check("reopened: 1..5 claimed", mp != null and _states(mp) == [C, C, C, N, N, N, N, N])
	if mp:
		mp._onBtnCloseClicked()
	view._onBtnCloseClicked()
	await get_tree().create_timer(0.8).timeout
	# past the last normal milestone (20): the progress goes into the final widget
	m.clearOnLogin()
	_send(ProtoCmd.STREAK_INFO, "ResponseStreakInfo", _info(26, 20))
	r = await _openMP(scene)
	view = r[0]
	mp = r[1]
	_check("streak 26: 1..20 claimed, final next, progress in the final widget", mp != null \
		and _states(mp) == [C, C, C, C, C, C, C, N] and (mp._finalMilestone.ui("_imgProgress") as Control).visible \
		and not mp._imgCurrentToken.visible)
	await get_tree().create_timer(0.5).timeout
	await _shot("streak_mp_final_progress")
	if mp:
		mp._onBtnCloseClicked()
	view._onBtnCloseClicked()
	await get_tree().create_timer(0.8).timeout
	# the final one reached
	m.clearOnLogin()
	_send(ProtoCmd.STREAK_INFO, "ResponseStreakInfo", _info(30, 20))
	r = await _openMP(scene)
	view = r[0]
	mp = r[1]
	_check("streak 30: the final milestone to claim", mp != null and _states(mp)[7] == D \
		and mp._finalMilestone.ui("_btnClaim").visible)
	await get_tree().create_timer(0.5).timeout
	await _shot("streak_mp_final_claim")
	if mp:
		mp._onBtnCloseClicked()
	view._onBtnCloseClicked()
	await get_tree().create_timer(0.8).timeout
	# StreakFireIcon follows STREAK_UPDATE_DAY
	var icon := StreakFireIcon.create()
	scene.add_child(icon)
	icon.setNumber(3)
	m.dispatchEventCurrentStreakChanged(31)
	_check("fire icon follows STREAK_UPDATE_DAY", icon.getNumber() == "31")
	icon.queue_free()
	# VIP daily gifts to claim -> red dot
	_send(ProtoCmd.STREAK_INFO, "ResponseStreakInfo", _info(30, 30))
	m.setIsLostStreak(false)
	var vip := VipData.getInstance()
	var noDot := not m.hasRedDot()
	vip.setPacks([VipData.Info.new()])
	vip.setCanClaimDailyGifts(true)
	_check("red dot: VIP daily gifts to claim", noDot and m.hasRedDot())
	vip.setCanClaimDailyGifts(false)
	vip.setPacks([])
	return _fail
