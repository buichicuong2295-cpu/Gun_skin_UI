## Event24 (pass) offline: FlatBuffers INFO / CLAIM_QUEST / CLAIM_MS / UPDATE / PASS_ACTIVE packets -> Event24Data,
## Event24Popup (action rows, level progress, milestone track), claim one action (gold / action points fly),
## claim all (reward layer), claim a milestone (reward popup with the locked pass gifts), buy pass popup, pass unlock.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event24.gd [shot_dir]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID
const ST := Event24Data.STATUS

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
	var body := FlatBuf.encode("event24." + type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return Event24Manager.getInstance().getNetworkHandler().onGameMessage(cmd, _flat(cmd, type, msg))


static func _gift(id: int, amount: float) -> Dictionary:
	return {"itemId": id, "amount": amount}


static func _info(now: int, ap: int, freeId: int, passId: int, unlocked: bool, doneQuest1: bool) -> Dictionary:
	var quests := []
	var actionIds := [3, 5, 8, 14, 16]
	for i in actionIds.size():
		var steps := []
		for k in 3:
			var status := ST.Progress
			if i == 0 and k == 0:
				status = ST.Done if doneQuest1 else ST.Pass
			elif i == 1 and k == 0:
				status = ST.Pass
			steps.append({"require": (k + 1) * 100 * (i + 1), "gold": 10000 * (k + 1), "actionPoint": 20 * (k + 1), "status": status})
		quests.append({"id": actionIds[i], "current": 60 * (i + 1), "milestones": steps})
	var milestones := []
	for m in 12:
		milestones.append({"id": m + 1, "require": (m + 1) * 50,
			"freeGifts": [_gift(IID.GOLD if m % 2 == 0 else IID.GEM, 20000 if m % 2 == 0 else 20)],
			"passGifts": [_gift(IID.MEDAL if m % 3 else IID.GEM, 500 if m % 3 else 100)]})
	return {"quests": quests, "milestones": milestones, "currentActionPoint": ap, "receivedMilestoneFree": freeId,
		"receivedMilestonePass": passId, "isUnlockedPass": unlocked, "priceUnlockPass": 100000.0, "timeEnd": now + 86400}


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var manager := Event24Manager.getInstance()
	var data := manager.getData()
	var now := int(TimeUtil.now())
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(PacketId.EVENT24_INFO, "ResponseEvent24Info", _info(now, 120, 1, 0, false, false)))
	_check("info", data.isEnabled() and data.getActions().size() == 5 and data.getMilestones().size() == 12
		and data.getCurrentActionPoint() == 120 and data.getUnlockPrice() == 100000)
	_check("milestone states", data.getMilestones()[0].getFreeGiftState() == ST.Done
		and data.getMilestones()[1].getFreeGiftState() == ST.Pass and data.getMilestones()[2].getFreeGiftState() == ST.Progress
		and data.getMilestones()[0].getGiftState(Event24Data.MILESTONE_TYPE.Pass) == ST.Lock)
	_check("reddot", data.hasReddot())
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_24) is Event24Widgets.Icon)

	# ── popup ──
	var popup := manager.showPopup() as Event24Popup
	await get_tree().create_timer(1.0).timeout
	_check("popup", popup != null and popup._actionWidgets.size() == 5 and popup._milestoneWidgets.size() == 12)
	if popup == null:
		return 1
	_check("finished actions first", popup._actions[0].getState() == ST.Pass and popup._actions[1].getState() == ST.Pass)
	_check("claim all visible, level 3", popup._btnClaimAll.visible and (popup.ui("_txtLevel") as Label).text == "3")
	await _shot("event24_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event24")
		return _fail

	# ── claim one action ──
	var first: Event24Data.Action = popup._actions[0]
	var firstId := first.getActionId()
	manager.getNetworkHandler()._waitingQuestId = firstId
	_send(PacketId.EVENT24_CLAIM_QUEST, "ResponseEvent24ClaimQuest", {"questMS": [{"require": 100, "gold": 10000,
		"actionPoint": 20, "status": ST.Done}], "actionPoint": 140})
	_check("action claimed", data.getActionById(firstId).getQuestToShow().getQuestStatus() != ST.Pass
		and data.getCurrentActionPoint() == 140)
	await get_tree().create_timer(0.4).timeout
	await _shot("event24_claim_action")
	await get_tree().create_timer(1.5).timeout

	# ── claim all ──
	manager.getNetworkHandler()._waitingQuestId = -1
	_send(PacketId.EVENT24_CLAIM_QUEST, "ResponseEvent24ClaimQuest", {"questMS": [{"require": 200, "gold": 10000,
		"actionPoint": 20, "status": ST.Done}], "actionPoint": 160})
	_check("claim all: no finished action left", not data.hasFinishedAction())
	var layer = popup.get_node_or_null("Event24ActionRewardPopup")
	_check("claim all: reward layer", layer != null)
	await get_tree().create_timer(1.0).timeout
	await _shot("event24_claim_all")
	if layer:
		layer.hide_layer()
		await get_tree().create_timer(0.8).timeout

	# ── claim a milestone (pass locked -> pay gifts shown) ──
	_send(PacketId.EVENT24_CLAIM_MS, "ResponseEvent24ClaimMS", {"msType": Event24Data.MILESTONE_TYPE.Free,
		"msReceivedId": 3, "rewards": [_gift(IID.GOLD, 20000)]})
	_check("milestone claimed", data.getMilestones()[2].getFreeGiftState() == ST.Done)
	await get_tree().create_timer(1.0).timeout
	var rp: Event24Popups.RewardPopup = null
	for c in popup.get_children():
		if c is Event24Popups.RewardPopup:
			rp = c
	_check("reward popup with pass gifts", rp != null and rp._receivedGiftWidgets.size() == 1 and rp._payGiftWidgets.size() >= 2)
	await _shot("event24_reward")
	if rp:
		rp._claim()
		await get_tree().create_timer(1.6).timeout

	# ── buy pass popup ──
	popup.showBuyPopup()
	await get_tree().create_timer(0.8).timeout
	_check("buy pass popup", popup.get_node_or_null("Event24BuyPassPopup") != null)
	await _shot("event24_buy_pass")
	var bp = popup.get_node_or_null("Event24BuyPassPopup")
	if bp:
		bp._onBtnCloseClicked()
		await get_tree().create_timer(0.6).timeout

	# ── pass activated ──
	_send(PacketId.EVENT24_PASS_ACTIVE, "ResponseEvent24NotifyPassActive", {"isUnlockedPass": true})
	_check("pass unlocked", data.getIsUnlockedPass()
		and data.getMilestones()[0].getGiftState(Event24Data.MILESTONE_TYPE.Pass) == ST.Pass)
	await get_tree().create_timer(0.8).timeout
	await _shot("event24_unlock")
	var up: Node = null
	for c in PopupManager.getParentForPopup().get_children():
		if c is Event24Popups.UnlockPassPopup:
			up = c
	_check("unlock popup", up != null)
	if up:
		up._onBtnCloseClicked()
		await get_tree().create_timer(1.5).timeout

	# ── progress update ──
	_send(PacketId.EVENT24_UPDATE, "ResponseEvent24Update", {"questId": 5, "newValue": 999})
	await get_tree().create_timer(0.3).timeout
	popup.queue_free()
	await get_tree().process_frame
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
