## Event15 (piggy bank) offline: binary INFO / ACCUM / REWARD_INFO / REWARD_CLAIM / CLAIM_MILESTONE / RESET packets ->
## Event15Data, the popup (piggy fill, bonus %, gift carousel, tokens, bank milestones, pack carousel), a swipe on the
## gifts, the break (hammer reward layer, the bank count runs up, milestone claim), tutorial, lobby icon.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event15.gd [shot_dir|-]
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


## header (controller, cmd short, error) + big endian body
static func _packet(cmd: int, build: Callable) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(cmd)
	b.put_8(0)
	build.call(b)
	return b.data_array


func _send(cmd: int, build: Callable) -> bool:
	return Event15Manager.getInstance().getNetwork().onGameMessage(cmd, _packet(cmd, build))


static func _info(b: StreamPeerBuffer, now: int, current: int, fishyBank: int, states: Array) -> void:
	b.put_32(now + 86400 * 2)  # endTime
	b.put_32(current)  # accumulate
	b.put_32(1000)
	b.put_32(1)  # open bank
	b.put_32(5)
	var packs := [[1, 20000.0, 20000, 60000, 300], [2, 50000.0, 50000, 160000, 320], [3, 100000.0, 100000, 350000, 350]]
	b.put_8(packs.size())
	for p in packs:
		b.put_8(p[0])
		b.put_double(p[1])
		b.put_32(p[2])
		b.put_32(p[3])
		b.put_32(p[4])
		var gifts := [IID.GOLD, IID.GEM, IID.EVENT15_TOKEN]
		b.put_8(gifts.size())
		for g in gifts:
			b.put_32(g)
	b.put_8(2)  # selected pack
	b.put_32(IID.GOLD)  # selected gift
	b.put_8(4)  # milestones
	for i in 4:
		b.put_8(i + 1)
		b.put_8(states[i])
		b.put_8((i + 1) * 3)
		b.put_8(1)
		b.put_32(IID.GEM)
		b.put_32((i + 1) * 50)
	b.put_8(fishyBank)
	b.put_8(2)  # items value
	b.put_32(IID.GEM)
	b.put_32(1000)
	b.put_32(IID.EVENT15_TOKEN)
	b.put_32(500)
	b.put_8(0)  # theme
	b.put_8(0)  # channels
	b.put_double(20000.0)  # min price


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var data := Event15Data.getInstance()
	var manager := Event15Manager.getInstance()
	var now := int(TimeUtil.now())
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(PacketId.EVENT15_INFO, func(b): _info(b, now, 600, 2, [0, 0, 0, 0])))
	_check("data", data.isEnabled() and data.getPacks().size() == 3 and data.getSelectedRewardPack().id == 2
		and data.getSelectedGift().id == IID.GOLD and is_equal_approx(data.getPercentageAccumulate(), 0.6))
	_check("gift value", data.getAmountGiftReward(2, IID.GOLD) == 116000 and data.getAmountGiftReward(2, IID.GEM) == 116)
	_check("bonus", data.getBonusPercent() == 232)
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_15) is Event15Views.Icon)
	var icon := EventItem.create(EventConstant.EVENT_ID.EVENT_15) as Event15Views.Icon
	scene.add_child(icon)
	icon.position = Vector2(500, 900)
	await get_tree().process_frame
	_check("icon fill", is_equal_approx(icon._progressBar.value, 60.0) and icon._txtFull.text == "60%")

	# ── popup ──
	manager.showPopup()
	var popup := manager.getPopup() as Event15Popup
	_check("popup", popup != null)
	if popup == null:
		return 1
	await get_tree().create_timer(1.2).timeout
	_check("packs", popup._nodePay._btns.size() == 3 and popup._nodePay.getCurrentModeId() == 2)
	_check("gifts", popup._nodeChosingReward._gifts.size() == 3 and popup._nodeChosingReward.getCurrentGift().id == IID.GOLD)
	_check("milestones", popup._grandPrize._milestones.size() == 4)
	_check("tokens", popup._tokens.size() >= 1)
	await _shot("event15_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event15")
		return _fail

	# ── swipe the gifts ──
	popup._nodeChosingReward.moveLeftOnce(0.1)
	await get_tree().create_timer(0.4).timeout
	_check("swipe", data.getSelectedGift().id != IID.GOLD)
	# back and forth: the amount stays centred under each gift (the selected one is bigger, font 50)
	for move in ["right", "right", "left", "right"]:
		if move == "left":
			popup._nodeChosingReward.moveLeftOnce(0.1)
		else:
			popup._nodeChosingReward.moveRightOnce(0.1)
		await get_tree().create_timer(0.4).timeout
	var centred := true
	for r in popup._nodeChosingReward._gifts:
		var txtX: float = (r._txtAmount.get_global_transform() * (r._txtAmount.size * 0.5)).x
		var boxX: float = (r._imgContainer.get_global_transform() * (r._imgContainer.size * 0.5)).x
		if absf(txtX - boxX) > 2.0:
			centred = false
	_check("amounts centred after swiping back and forth", centred)
	var iconsCentred := true
	for r in popup._nodeChosingReward._gifts:
		var iconX: float = (r._imgIcon.get_global_transform() * (r._imgIcon.size * 0.5)).x
		var boxX: float = (r._imgContainer.get_global_transform() * (r._imgContainer.size * 0.5)).x
		if absf(iconX - boxX) > 2.0:
			iconsCentred = false
	_check("icons centred after swiping back and forth", iconsCentred)
	await _shot("event15_swipe_back")

	# ── accumulate ──
	_send(PacketId.EVENT15_ACCUM, func(b): b.put_32(1000))
	await get_tree().create_timer(0.3).timeout
	_check("accumulate full", data.isFullAccumulate() and popup._imgFx.visible)
	await _shot("event15_full")

	# ── break: reward info -> claim (the popup is open) -> reward layer ──
	_check("reward info handled", _send(PacketId.EVENT15_REWARD_INFO, func(b): b.put_8(1)))
	_check("has reward", data.hasReward() and data.getOpenBankData().current == 2)
	_send(PacketId.EVENT15_REWARD_CLAIM, func(b):
		b.put_8(2)
		b.put_32(IID.GOLD); b.put_32(350000)
		b.put_32(IID.EVENT15_PIGGY_TOKEN); b.put_32(5)
		b.put_32(2); b.put_32(3))
	var parent := PopupManager.getParentForPopup()
	var layer = parent.get_node_or_null("Event15RewardLayer")
	_check("reward layer", layer != null and layer._items.size() == 2)
	_check("bank milestones", data.getMilestones().fishyBank == 3 and data.canClaimMilestone())
	await get_tree().create_timer(2.2).timeout
	await _shot("event15_break")
	if layer:
		layer._onBtnClaimClicked()
		await get_tree().create_timer(2.5).timeout
	_check("break done", parent.get_node_or_null("Event15RewardLayer") == null)

	# ── milestone claim ──
	_send(PacketId.EVENT15_CLAIM_MILESTONE, func(b): b.put_8(1); b.put_8(1); b.put_8(1))
	await get_tree().create_timer(1.5).timeout
	_check("milestone claimed", data.getMilestone(1).state == Event15Data.MILESTONE_STATE.CLAIMED
		and popup._grandPrize.getMilestone(1)._imgDone.visible)
	await _shot("event15_milestone")

	# ── reset ──
	_send(PacketId.EVENT15_RESET_MILESTONE, func(b): b.put_32(0))
	_check("reset", data.getMilestones().fishyBank == 0 and data.getMilestone(1).state == Event15Data.MILESTONE_STATE.BLOCK)

	# ── tutorial ──
	popup._onBtnInfoClicked()
	await get_tree().create_timer(1.6).timeout
	_check("tutorial", popup.get_node_or_null("tutorial") != null)
	await _shot("event15_tutorial")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
