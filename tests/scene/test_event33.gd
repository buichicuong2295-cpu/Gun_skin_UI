## Event33 offline: protobuf INFO / ENTER / TURN / CHANGE_GIFT packets -> Event33Data, Event33Popup (gift wheel,
## multiplier wheel, modes, grand prize), a normal turn (both wheels land on the results, the reward flies), a mode
## change, a gift swap (change popup, option flies onto the slot), a quick play (frenzy, claim layer), tutorial,
## milestone popup.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event33.gd [shot_dir|-]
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
	return Event33Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event33." + type, msg))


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


static func _content(accumulate: int) -> Dictionary:
	var gifts := []
	for i in 8:
		var item := _gift(IID.GOLD, (i + 1) * 10000) if i % 2 == 0 else _gift(IID.GEM, (i + 1) * 5)
		var options := []
		if i == 6 or i == 1:  # swappable slots
			options = [_gift(IID.GOLD, (i + 1) * 10000), _gift(IID.GEM, (i + 1) * 4), _gift(IID.EVENT_33_SUB_TOKEN, 30)]
			item = options[0]
		gifts.append({"id": i + 1, "item": item, "options": options})
	gifts[7]["item"] = _gift(IID.EVENT_33_SUB_TOKEN, 50)
	var multiples := []
	for i in 6:
		multiples.append({"id": i + 1, "multiple": [1, 2, 3, 5, 8, 10][i]})
	var ms := []
	for i in 6:
		ms.append({"id": i + 1, "requireAccumulate": (i + 1) * 100, "rewards": [_gift(IID.GEM, (i + 1) * 20)]})
	return {"wheelGifts": gifts, "wheelMultiples": multiples, "currentModeId": 1,
		"modeInfos": [{"id": 1, "cost": 1, "rewardMultiple": 1}, {"id": 2, "cost": 5, "rewardMultiple": 5},
			{"id": 3, "cost": 10, "rewardMultiple": 10}],
		"grandPrizeInfo": {"currentAccumulate": accumulate, "milestones": ms}}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var manager := Event33Manager.getInstance()
	var data := manager.getData()
	var now := int(TimeUtil.now())
	UserData.setBoolFromKey(Event33Views.TutorialPopup.CacheKey, true)
	# popups live on the running scene
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.EVENT_33_INFO, "ResponseInfo", {"endTime": now + 86400, "token": 50,
		"unitPrice": 1000.0, "accumulations": [100, 300, 600], "contentInfo": _content(40)}))
	_check("info", data.isEnabled() and data.getToken() == 50 and data.hasReddot() and data.getModeInfos().size() == 3)
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_33) is Event33Views.Icon)
	_check("event data", EventManager.getInstance().getEventDataById(EventConstant.EVENT_ID.EVENT_33) == data)

	# ── ENTER -> popup ──
	_check("enter handled", _send(ProtoCmd.EVENT_33_ENTER, "ResponseEnter", {"token": 50, "contentInfo": _content(40)}))
	var popup := manager.getPopup() as Event33Popup
	_check("popup", popup != null)
	if popup == null:
		return 1
	await get_tree().create_timer(1.0).timeout
	_check("wheels", popup._gifts.size() == 8 and popup._multiples.size() == 6)
	_check("best slots", popup._giftId == 7 and popup._multipleId == 6)
	_check("reward line", popup._txtReward.text != "")
	_check("modes", popup._nodeMode._btns.size() == 3 and popup._nodeMode.getCurrentModeId() == 1)
	await _shot("event33_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event33")
		return _fail
	# a grand prize gift (real tap): its item hint
	var giftCell: Control = popup._grandPrize._nodeGift1.find_child("_imgItem", true, false)
	if giftCell:
		await _tap(giftCell.get_global_rect().get_center())
		await get_tree().create_timer(0.3).timeout
	var hint: ItemHint = popup._hintDelegate.getHint()
	_check("grand prize gift: item hint", hint != null and hint.visible)
	if hint:
		hint.visible = false

	# ── normal turn ──
	_send(ProtoCmd.EVENT_33_TURN, "ResponseTurn", {"resultCode": 1, "token": 49,
		"turnResults": [{"wheelItemId": 3, "wheelMultipleId": 4}], "rewards": [_gift(IID.GOLD, 150000)]})
	_check("turn: token", popup._token == 49)
	await get_tree().create_timer(1.5).timeout
	await _shot("event33_spinning")
	_check("turn: done", await _waitFor(func(): return not popup._onSpinEndCb.is_valid() and not popup._wheelGift._isSpinning, 15.0))
	# the winning slots at 12 o'clock: the wheel rotation (mod 360) = the slot's angle
	var gw := popup._wheelGift
	_check("turn: gift 3 at 12 o'clock", is_equal_approx(fposmod(gw._imgWheel.rotation_degrees, 360.0),
		gw._giftAngle[gw._getIndexByGiftId(3)]))
	var mw := popup._wheelMultiple
	_check("turn: x5 at 12 o'clock", is_equal_approx(fposmod(mw._imgWheel.rotation_degrees, 360.0),
		mw._giftAngle[mw._getIndexByXID(4)]))
	await get_tree().create_timer(0.5).timeout
	await _shot("event33_turn")

	# ── mode change ──
	popup._nodeMode._onBtnNextClicked()
	await get_tree().create_timer(0.6).timeout
	_check("mode 2", data.getCurrentModeId() == 2 and popup.getModeMultiple() == 5)

	# ── change gift ──
	var g7 = popup._getGift(7)
	g7.setBtnChangeGiftVisible(true)
	await get_tree().create_timer(0.3).timeout
	g7._onClickBtnChange()
	await get_tree().create_timer(0.6).timeout
	var crp := popup._changeRewardPopup
	_check("change popup", crp.visible and crp._options.size() == 3)
	await _shot("event33_change")
	crp._onClickOption(crp._options[1]._data)
	crp._onSelectDone()
	_send(ProtoCmd.EVENT_33_CHANGE_GIFT, "ResponseChangeGift", {"resultCode": 1, "wheelItemId": 7, "itemId": IID.GEM})
	await get_tree().create_timer(0.35).timeout  # the chosen option (a copy) flies onto the slot: its item picture shows
	var flying := popup.get_children().filter(func(c): return c is Event33Views.RewardOptionWidget)
	_check("the flying option shows its item", flying.size() == 1 and flying[0]._imgItem.texture != null and flying[0]._imgItem.size.x > 0
		and flying[0]._isSelected and not flying[0]._imgOverlay.visible)
	await _shot("event33_change_fly")
	await get_tree().create_timer(0.85).timeout
	_check("gift swapped", g7.getItemID() == IID.GEM and g7.getItemAmount() == 28)

	# ── quick play ──
	var parent := PopupManager.getParentForPopup()
	_send(ProtoCmd.EVENT_33_TURN, "ResponseTurn", {"resultCode": 1, "token": 0,
		"turnResults": [{"wheelItemId": 1, "wheelMultipleId": 1}, {"wheelItemId": 2, "wheelMultipleId": 2},
			{"wheelItemId": 8, "wheelMultipleId": 3}],
		"rewards": [_gift(IID.GOLD, 900000), _gift(IID.GEM, 30), _gift(IID.EVENT_33_SUB_TOKEN, 150)]})
	await get_tree().create_timer(2.0).timeout
	await _shot("event33_frenzy")
	_check("quick: claim layer", await _waitFor(func():
		for c in parent.get_children():
			if c is ClaimItemLayer:
				return true
		return false, 6.0))
	await get_tree().create_timer(1.5).timeout
	await _shot("event33_quick")
	_check("quick: grand prize", data.getGrandPrizeData().getCurrentAccumulate() == 190)
	for c in parent.get_children():
		if c is ClaimItemLayer:
			c.queue_free()
	await get_tree().create_timer(0.5).timeout

	# ── tutorial / milestones ──
	popup._onBtnHelpClicked()
	await get_tree().create_timer(0.8).timeout
	_check("tutorial", popup.get_node_or_null("tutorialPopup") != null)
	var tut = popup.get_node_or_null("tutorialPopup")
	_check("tutorial: the black layer (180)", tut != null and tut._bgr != null and tut._bgr.is_visible_in_tree() and tut._bgr.modulate.a > 0.6)
	await _shot("event33_tutorial")
	popup.get_node("tutorialPopup").hide_popup()
	await get_tree().create_timer(0.6).timeout
	popup._grandPrize._onShowInfo()
	await get_tree().create_timer(1.2).timeout
	var ms = manager.getMilestonePopup()
	_check("milestone popup", ms != null and ms._milestones.size() == 5)
	await _shot("event33_milestones")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1


func _tap(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.position = get_tree().root.get_final_transform() * p
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
