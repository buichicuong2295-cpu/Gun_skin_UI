## Event35 offline: protobuf INFO / CONTENT_INFO / CLAIM / UPDATE packets -> Event35Data, the tower popup (milestones,
## pedestals, jackpot, progress), a claim of 2 milestones (NPC jumps, chests open, the buff flies to milestone 3,
## reward popup), the content after the claim (NPC behind its chest, buff badge), the not-enough-torch prompt,
## torches from the room (UPDATE), tutorial, lobby icon.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event35.gd [shot_dir|-]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID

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
	return Event35Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event35." + type, msg))


static func _gift(id: int, amount: float) -> Dictionary:
	return {"itemId": id, "amount": amount}


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


## claimed: {milestoneId: PedestalType}
static func _content(token: int, claimed: Dictionary = {}) -> Dictionary:
	var ms := [
		{"id": 1, "accumulateToken": 2, "pedestalInfos": [{"type": 1, "gifts": [_gift(IID.GOLD, 50000)]}]},
		{"id": 2, "accumulateToken": 4, "pedestalInfos": [
			{"type": 1, "gifts": [_gift(IID.GOLD, 80000), _gift(IID.GEM, 5)]},
			{"type": 2, "gifts": [_gift(IID.GOLD, 200000)]},
			{"type": 3, "gifts": [_gift(IID.GOLD, 60000)], "buffGranted": 50}]},
		{"id": 3, "accumulateToken": 6, "pedestalInfos": [
			{"type": 1, "gifts": [_gift(IID.GOLD, 100000)]}, {"type": 2, "gifts": [_gift(IID.GEM, 30)]}]},
		{"id": 4, "accumulateToken": 10, "pedestalInfos": [
			{"type": 1, "gifts": [_gift(IID.GOLD, 150000)]}, {"type": 2, "gifts": [_gift(IID.GEM, 50)]},
			{"type": 3, "gifts": [_gift(IID.GOLD, 120000)], "buffGranted": 100}]},
		{"id": 20, "accumulateToken": 20, "pedestalInfos": [{"type": 1, "gifts": [_gift(IID.GOLD, 5000000), _gift(IID.GEM, 200)]}]},
	]
	for m in ms:
		if claimed.has(m["id"]):
			m["claimedType"] = claimed[m["id"]]
	return {"token": token, "milestones": ms, "tokenFree": {"daily": 3, "max": 10, "bullet": 600, "accBullet": 300}}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var manager := Event35Manager.getInstance()
	var data := manager.getData()
	var now := int(TimeUtil.now())
	manager.saveLastSeenToken(5)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO / CONTENT ──
	_check("info handled", _send(ProtoCmd.EVENT_35_INFO, "ResponseInfo", {"endTime": now + 86400, "token": 5, "unitPrice": 500.0}))
	_check("content handled", _send(ProtoCmd.EVENT_35_CONTENT_INFO, "ResponseContentInfo", {"info": _content(5)}))
	_check("data", data.isEnabled() and data.getMilestones().size() == 5 and data.getCurrentMilestoneId() == 1
		and data.hasReddot() and data.getMilestoneById(2).isBuff() and data.getFinalMilestone().isFinal())
	_check("free token progress", is_equal_approx(data.getFreeTokenProgress(), 0.5))
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_35) is Event35Widgets.Icon)
	_check("event data", EventManager.getInstance().getEventDataById(EventConstant.EVENT_ID.EVENT_35) == data)

	# ── popup ──
	manager.showPopup()
	var popup := manager.getPopup() as Event35Popup
	_check("popup", popup != null)
	if popup == null:
		return 1
	await get_tree().create_timer(1.0).timeout
	_check("milestones", popup._milestones.size() == 4 and popup._milestones[1].getPedestal(2).visible
		and not popup._milestones[0].getPedestal(1).visible)
	_check("ready glow on M1", popup._milestones[0]._readyGlowOn and not popup._milestones[2]._readyGlowOn)
	_check("buff tip on M2", is_instance_valid(popup._buffTip) and popup._buffTipMilestoneId == 2)
	await _shot("event35_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event35")
		return _fail

	# ── claim: M1 (guaranteed) + M2 (lands on the buff pedestal) ──
	popup._onBtnPlayClicked()
	_check("claim sent", manager.getNetwork().hasPendingRequest())
	_send(ProtoCmd.EVENT_35_CLAIM, "ResponseClaim", {"claimed": [
		{"id": 1, "pedestal": 1, "rewards": [_gift(IID.GOLD, 50000)]},
		{"id": 2, "pedestal": 3, "rewards": [_gift(IID.GOLD, 60000)], "buffGranted": 50}]})
	_check("resolving", popup.isResolvingFlow() and popup._isMultiStepResolve)
	_check("buff granted", data.getActiveBuff() != null and data.getActiveBuff().getTargetMilestoneId() == 3)
	await get_tree().create_timer(0.9).timeout
	await _shot("event35_jump")
	var parent := PopupManager.getParentForPopup()
	var findReward := func():
		for c in parent.get_children():
			if c is Event35Popups.RewardPopup:
				return c
		return null
	_check("reward popup", await _waitFor(func(): return findReward.call() != null, 12.0))
	var rp = findReward.call()
	await get_tree().create_timer(2.2).timeout  # the "show" timeline (1 s), then the items pop in
	_check("reward item shown", rp != null and rp._grid.getCells().size() == 1 and rp._grid.getCells()[0].scale.x > 0.5)
	await _shot("event35_reward")
	_check("rewards merged", rp != null and rp._items.size() == 1 and rp._items[0].getAmount() == 110000)
	_check("M3 boosted", popup._milestones[2]._pedestals[0].getRewardBoostPercent() == 50)
	if rp:
		rp.hide_layer()
	await get_tree().create_timer(0.8).timeout
	_check("flow done", not popup.isResolvingFlow())

	# ── fresh content after the claim ──
	_send(ProtoCmd.EVENT_35_CONTENT_INFO, "ResponseContentInfo", {"info": _content(5, {1: 1, 2: 3})})
	await get_tree().create_timer(0.6).timeout
	var m2 = popup._milestones[1]
	_check("NPC behind M2 buff chest", popup._imgNPC.get_parent() == m2.getPedestal(2))
	_check("flag on M2", m2._imgFlag.visible and not popup._milestones[0]._imgFlag.visible)
	_check("M3 buff badge", popup._milestones[2]._imgBuff.visible and popup._milestones[2]._txtBuff.text == "x1.5")
	_check("current M3", data.getCurrentMilestoneId() == 3 and not data.getMilestoneById(3).canJump())
	await _shot("event35_after")

	# ── not enough torches ──
	popup._onBtnPlayClicked()
	await get_tree().create_timer(0.5).timeout
	var inform = null
	for c in parent.get_children():
		if c is Event35Popups.InformPopup:
			inform = c
	_check("not enough prompt", inform != null and inform._layoutLeft.visible and inform._layoutRight.visible)
	await _shot("event35_not_enough")
	if inform:
		inform.hide_popup()
		await get_tree().create_timer(0.5).timeout

	# ── torches from the room ──
	_send(ProtoCmd.EVENT_35_UPDATE, "ResponseUpdateToken", {"token": 8, "tokenFree": {"daily": 6, "max": 10, "bullet": 600, "accBullet": 0}})
	_check("update: token", data.getToken() == 8 and manager.getTokenFromFreemode() == 3 and data.getCurrentTokenFree() == 6)
	popup._playTokenEarnedAnim()
	await get_tree().create_timer(1.0).timeout
	_check("update: pending cleared, M3 ready", manager.getTokenFromFreemode() == 0 and data.getMilestoneById(3).canJump())

	# ── tutorial ──
	popup._onBtnHelpClicked()
	await get_tree().create_timer(2.6).timeout
	_check("tutorial", popup._layout.has_node("tutorialPopup"))
	await _shot("event35_tutorial")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
