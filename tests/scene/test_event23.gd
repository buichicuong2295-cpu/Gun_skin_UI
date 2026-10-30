## Event23 (daily quests) offline: FlatBuffers INFO / CLAIM / UPDATE packets -> Event23Data, Event23Popup (day tabs,
## the actions of the day sorted, the action point bar with the milestone gifts), claim a quest, claim the milestone,
## claim all (reward layer), another day's tab, lobby icon.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event23.gd [shot_dir|-]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID
const ST := Event23Data.QUEST_STATUS
const CT := Event23Data.CLAIM_TYPE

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


static func _flat(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := FlatBuf.encode("event23." + type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return Event23Manager.getInstance().getNetworkHandler().onGameMessage(cmd, _flat(cmd, type, msg))


static func _gift(id: int, amount: float) -> Dictionary:
	return {"itemId": id, "amount": amount}


## 5 actions over 5 days, today = day 3; action 3 day 3 finished, action 5 day 1 finished (yesterday, unclaimed)
static func _info(now: int, ap: int, received: int, done3: bool) -> Dictionary:
	var quests := []
	var actionIds := [3, 5, 8, 14, 16]
	for i in actionIds.size():
		var days := []
		for d in 5:
			var status := ST.Block
			if i == 0 and d == 2:
				status = ST.Done if done3 else ST.Pass
			elif i == 1 and d == 0:
				status = ST.Pass
			elif d < 2 and i > 1:
				status = ST.Done
			days.append({"day": d + 1, "require": (d + 1) * 100 * (i + 1), "gold": 10000 * (d + 1), "actionPoint": 20, "status": status})
		quests.append({"id": actionIds[i], "current": 90 * (i + 1), "quests": days})
	var milestones := []
	for m in 4:
		milestones.append({"id": m + 1, "require": (m + 1) * 40, "gifts": [_gift(IID.GOLD, 50000 * (m + 1)), _gift(IID.GEM, 10 * (m + 1))]})
	return {"dailyQuests": quests, "currentDay": 3, "milestones": milestones, "currentActionPoint": ap,
		"receivedMilestone": received, "timeEnd": now + 86400 * 3}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var manager := Event23Manager.getInstance()
	var data := manager.getData()
	var now := int(TimeUtil.now())
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(PacketId.EVENT23_INFO, "ResponseEvent23Info", _info(now, 50, 0, false)))
	_check("data", data.isEnabled() and data.getDays().size() == 5 and data.getCurrentDayIndex() == 2
		and data.getMilestones().size() == 4 and data.hasReddot())
	_check("milestone states", data.getMilestones()[0].getMilestoneState() == ST.Pass
		and data.getMilestones()[1].getMilestoneState() == ST.Block and data.canClaimChestActionPoint())
	_check("action states", data.getActionById(3).getState(2) == ST.Pass and data.getActionById(5).getState(0) == ST.Pass
		and data.getActionById(8).getState(0) == ST.Done and data.getActionById(8).getState(3) == ST.Block)
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_23) is Event23Widgets.Icon)
	_check("event data", EventManager.getInstance().getEventDataById(EventConstant.EVENT_ID.EVENT_23) == data)

	# ── popup ──
	var popup := manager.showPopup() as Event23Popup
	_check("popup", popup != null)
	if popup == null:
		return 1
	await get_tree().create_timer(1.0).timeout
	_check("day tabs", popup._daySelectors.size() == 5 and popup._daySelectors[2]._imgBgrSelected.visible
		and popup._daySelectors[3]._imgLock.visible and popup._daySelectors[0]._imgRedDot.visible)
	_check("actions sorted", popup._actionWidgets.size() == 5 and popup._actionWidgets[0].getActionId() == 3)
	_check("claim arrow / claim all", popup._imgArrowClaim.visible and popup._btnClaimAll.visible)
	_check("milestone gifts", popup._gift.get_child_count() == 2)
	await _shot("event23_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event23")
		return _fail

	# ── claim a quest (action 3, today) ──
	_send(PacketId.EVENT23_CLAIM, "ResponseEvent23Claim", {"type": CT.Quest, "actionPoint": 70,
		"questClaim": [{"id": 3, "day": 3, "result": ST.Done, "gifts": [_gift(IID.GOLD, 30000)]}]})
	await get_tree().create_timer(0.5).timeout
	_check("quest claimed", data.getActionById(3).getState(2) == ST.Done and data.getCurrentActionPoint() == 70
		and popup._actionWidgets[4].getActionId() == 3)
	await _shot("event23_claim_quest")

	# ── claim the milestone ──
	_send(PacketId.EVENT23_CLAIM, "ResponseEvent23Claim", {"type": CT.Milestone, "actionPoint": 90,
		"questClaim": [{"id": 1, "day": 0, "result": ST.Done, "gifts": [_gift(IID.GOLD, 50000), _gift(IID.GEM, 10)]}]})
	await get_tree().create_timer(0.5).timeout
	_check("milestone claimed", data.getClaimedMilestoneIndex() == 0 and data.getMilestones()[1].getMilestoneState() == ST.Pass)

	# ── another day ──
	popup._daySelectors[0].onPressed()
	await get_tree().create_timer(0.3).timeout
	_check("day 1", popup._selectedDayIndex == 0 and popup._actionWidgets[0].getActionId() == 5)
	await _shot("event23_day1")

	# ── claim all ──
	_send(PacketId.EVENT23_CLAIM, "ResponseEvent23Claim", {"type": CT.All, "actionPoint": 90,
		"questClaim": [{"id": 5, "day": 1, "result": ST.Done, "gifts": [_gift(IID.GOLD, 10000), _gift(IID.GEM, 20)]}]})
	await get_tree().create_timer(0.8).timeout
	var parent := PopupManager.getParentForPopup()
	var layer = null
	for c in parent.get_children():
		if c is InboxRewardLayer:
			layer = c
	_check("claim all: reward layer", layer != null and not popup._btnClaimAll.visible)
	_check("claim all: data", not data.hasFinishedAction() and data.getClaimedMilestoneIndex() == 1)
	await _shot("event23_claim_all")

	# ── update ──
	_check("update handled", _send(PacketId.EVENT23_UPDATE, "ResponseEvent23Update", {"questId": 8, "newValue": 500}))
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
