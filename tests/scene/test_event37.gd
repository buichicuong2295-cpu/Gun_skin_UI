## Event37 (Event28's train trip with a server journey) offline: protobuf INFO / ENTER / CHOOSE_GRAND / TURN /
## RANKING / RESET packets -> Event37Data (token, turn, prices, stages, grand options A..D), the Event37 screen (map
## with 15 stages, train), tutorial, the forced grand prize choice at the start (option A preselected, no close
## button), the next turn price / quick play from the prices, a turn reaching two stages (result popup, refunded
## tokens kept out of the inventory), the grand stage tap -> the closeable change popup (keeping the option sends
## nothing), a failed turn, the journey end -> the free reset layer.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event37.gd [shot_dir]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID
const RC := ProtoEnum.event37.Event37ResultCode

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
	return Event37Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event37." + type, msg))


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


static func _grandOptions() -> Array:
	return [{"option": 1, "rewards": [_gift(IID.GOLD, 5000000), _gift(IID.GEM, 500)]},
		{"option": 2, "rewards": [_gift(IID.MEDAL, 20000), _gift(IID.GEM, 300)]},
		{"option": 3, "rewards": [_gift(IID.GEM, 2000)]},
		{"option": 4, "rewards": [_gift(IID.GOLD, 2000000), _gift(IID.MEDAL, 5000)]}]


## 15 stages (the last one is the grand stage G5), received = the stage numbers already claimed
static func _journey(token: int, turn: int, received: Array, grandOption: int = 1, lastStage: int = -1) -> Dictionary:
	var stages := []
	var opts := _grandOptions()
	for i in 15:
		var isGrand := i == 14
		var rewards: Array = opts[grandOption - 1]["rewards"] if isGrand else [_gift(IID.GOLD, 10000 * (i + 1)), _gift(IID.GEM, i + 1)]
		if i % 3 == 0 and not isGrand:
			rewards = rewards + [_gift(IID.EVENT_37_TOKEN, 5)]
		stages.append({"stage": i + 1, "landmarkId": i + 1, "group": Event37Data.GRAND_GROUP if isGrand else i / 4 + 1,
			"rewards": rewards, "isReceived": received.has(i + 1)})
	var prices := []
	for i in 10:
		prices.append(10 + i)  # L1 10 .. L10 19
	return {"token": token, "turn": turn, "prices": prices, "stages": stages, "grandOptions": opts,
		"grandOption": grandOption, "lastStage": lastStage}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var manager := Event37Manager.getInstance()
	var data := manager.getData()
	var now := int(TimeUtil.now())
	var me := EventRankingData._myUserId()
	UserData.setBoolFromKey(manager.getTutorialKey(), false)
	if not ScreenMgr.hasScreen(ScreenMgr.SCREEN_ID.EVENT_37):
		ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.EVENT_37, func(): return Event37Layer.new())

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.EVENT_37_INFO, "ResponseInfo", {"timeEnd": now + 30000, "currency": 1000.0,
		"unit": 1, "token": 100, "tokenPerRound": 10, "isRanking": false, "hasRankingReward": true}))
	_check("info", data.isEnabled() and data.isAvailable() and data.getToken() == 100 and data.getTokenPerTurn() == 10
		and data.hasReddot())
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_37) is Event37Widgets.Icon)
	_check("token -> event data / name", EventManager.getInstance().getEventDataByTokenId(IID.EVENT_37_TOKEN) == data)

	# ── ENTER -> screen ──
	_check("enter handled", _send(ProtoCmd.EVENT_37_ENTER, "ResponseEnter", {"resultCode": RC.EVENT37_RESULT_SUCCESS,
		"journey": _journey(100, 0, [])}))
	_check("journey: 15 stages, grand at 14, 4 options, next price L1", data.getGifts().size() == 15
		and data.getGrandPrizeIndex() == 14 and data.getGrandPrizeOptions().size() == 4 and data.getTokenPerTurn() == 10
		and not data.isJourneyStarted() and data.canChangeGrandPrize())
	var qp := data.getQuickPlayInfo()
	_check("quick play from the prices: 100 tokens = L1..L7 (91)", qp["count"] == 7 and qp["cost"] == 91.0)
	var layer: Event37Layer = await _waitForScene()
	_check("screen opened", layer != null)
	if layer == null:
		return 1
	await get_tree().create_timer(0.8).timeout
	_check("15 stages", layer._nodeMap._buildings.size() == 15)
	var grand := layer._nodeMap.getGrandBuilding()
	_check("grand stage = the last, with the change button", grand != null and grand.getIndex() == 14
		and grand.getBtnChangeGrand() != null)
	var tut = layer._tutorialPopup
	_check("first visit: tutorial", tut is Event37Popups.TutorialPopup and tut.visible)
	await _shot("event37_tutorial")
	if tut:
		tut._onBtnCloseClicked()
	_check("start of the journey: intro -> grand prize choice", await _waitFor(func(): return is_instance_valid(layer._giftSelectPopup), 5.0))
	await get_tree().create_timer(0.8).timeout
	var sel := layer._giftSelectPopup
	_check("forced choice: option A preselected, no close", sel != null and sel._selectedIndex == 0 and not sel._isCloseable
		and (sel._btnClose == null or not sel._btnClose.visible))
	await _shot("event37_choose_gift")
	if sel:
		sel.onSelectOption(sel._optionWidgets[1])
		sel.onConfirm()
	_send(ProtoCmd.EVENT_37_CHOOSE_GRAND, "ResponseChooseGrand", {"resultCode": RC.EVENT37_RESULT_SUCCESS, "option": 2})
	_check("option B applied to the grand stage", data.getGrandOption() == 2 and data.getGrandPrize().getItems().has(IID.MEDAL))
	await get_tree().create_timer(2.0).timeout
	_check("controls back + change button", layer._layoutControlButton.visible and layer._btnGoToN.visible
		and grand.getBtnChangeGrand().visible)
	_check("go buttons: L1 10, quick 7 stages 91", layer._cost == 10 and layer._costQuick == 91)
	var reset: Control = layer.ui("_nodeReset").get_node_or_null("_layoutReset")
	_check("reset layer hidden on the map", reset == null or not reset.is_visible_in_tree())
	await _shot("event37_map")
	if TapProbe.enabled():
		await TapProbe.run(self, layer, "event37")
		return _fail
	# the grand stage "change gift" button (real tap): the option popup (the building passes itself to the callback)
	await _tap(grand.getBtnChangeGrand().get_global_rect().get_center())
	await get_tree().create_timer(0.6).timeout
	_check("change gift button: option popup", is_instance_valid(layer._giftSelectPopup))
	if is_instance_valid(layer._giftSelectPopup):
		layer._giftSelectPopup.queue_free()
		layer._onGiftSelectPopupClosed()
		await get_tree().create_timer(0.3).timeout

	# ── ranking ──
	var users := []
	for i in 6:
		users.append({"userID": me if i == 1 else 400 + i, "userName": "Traveller %d" % i, "score": (6 - i) * 100,
			"lastUpdated": now - i})
	_send(ProtoCmd.EVENT_37_RANKING_INFO, "ResponseRankingInfo", {"minUser": 10, "users": users, "rewards": [
		{"rankFrom": 1, "rankTo": 1, "rewards": [_gift(IID.GOLD, 3000000)]},
		{"rankFrom": 2, "rankTo": 3, "rewards": [_gift(IID.GOLD, 2000000), _gift(IID.GEM, 200)]}]})
	_check("my rank", data.getMyRankIndex() == 2)
	layer._onBtnRankingClicked()
	await get_tree().create_timer(0.8).timeout
	var rk := layer._rankingPopup
	_check("ranking popup", rk != null and rk._myRank.visible)
	_check("ranking note fits its box", rk != null and Utility._settings(rk._txtNote).font.get_string_size(rk._txtNote.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Utility._settings(rk._txtNote).font_size).x <= rk._txtNote.size.x + 1.0)
	await _shot("event37_ranking")
	if rk:
		rk.hide_popup()
		await get_tree().create_timer(0.6).timeout

	# ── TURN: two turns (quick) reaching stages 2 and 4, a refunded token among the rewards ──
	var tokensBefore := ItemsManager.getInstance().getItemAmount(IID.EVENT_37_TOKEN)
	layer._onPressRunButton(layer._btnGoToN)
	_send(ProtoCmd.EVENT_37_TURN, "ResponseTurn", {"resultCode": RC.EVENT37_RESULT_SUCCESS, "results": [
		{"turn": 1, "stage": 2, "group": 1, "rewards": [_gift(IID.GOLD, 20000), _gift(IID.GEM, 2)]},
		{"turn": 2, "stage": 4, "group": 1, "rewards": [_gift(IID.GOLD, 40000), _gift(IID.GEM, 4), _gift(IID.EVENT_37_TOKEN, 5)]}],
		"journey": _journey(84, 2, [2, 4], 2, 4)})
	_check("turn: spent L1 + L2 = 21, journey turn 2, next price L3", layer._token == 79 and data.getTurn() == 2
		and data.getTokenPerTurn() == 12 and data.getGifts()[1].isClaimed() and data.getGifts()[3].isClaimed()
		and layer._isPlayingTurn)
	var parent: Node = layer
	_check("turn: result popup", await _waitFor(func(): return parent.get_node_or_null("Event37ResultPopup") != null, 25.0))
	var result = parent.get_node_or_null("Event37ResultPopup")
	await get_tree().create_timer(1.0).timeout
	await _shot("event37_result")
	if result:
		result._onBtnClaimClicked()
		var ref: WeakRef = weakref(result)
		await _waitFor(func(): return ref.get_ref() == null, 6.0)
	_check("claim done: turn over, token from the journey", not layer._isPlayingTurn and layer._token == 84)
	_check("refunded token not added to the inventory", ItemsManager.getInstance().getItemAmount(IID.EVENT_37_TOKEN) == tokensBefore)

	# ── the grand stage: tap -> the change popup (closeable, current option selected), keeping it sends nothing ──
	await get_tree().create_timer(0.8).timeout
	layer._onGrandBuildingPressed()
	await get_tree().create_timer(0.6).timeout
	sel = layer._giftSelectPopup
	_check("change popup: closeable, option B selected", sel != null and sel._isCloseable and sel._selectedIndex == 1
		and sel._btnClose != null and sel._btnClose.visible)
	await _shot("event37_change_gift")
	if sel:
		sel.onConfirm()  # option B again
	await get_tree().create_timer(0.8).timeout
	_check("same option: popup closed, controls back", not is_instance_valid(layer._giftSelectPopup)
		and layer._layoutControlButton.visible)

	# ── a failed turn ──
	_send(ProtoCmd.EVENT_37_TURN, "ResponseTurn", {"resultCode": RC.EVENT37_RESULT_FAIL_OUT_TOKEN,
		"journey": _journey(84, 2, [2, 4], 2, 4)})
	await get_tree().create_timer(0.4).timeout
	_check("failed turn: UI refreshed", layer._layoutControlButton.visible and layer._token == 84)
	var gone := get_tree().root.find_children("*", "PopupInformWithEmo", true, false)
	for p in gone:
		p.queue_free()

	# ── the journey end -> the free reset layer ──
	_send(ProtoCmd.EVENT_37_RESET, "ResponseReset", {"resultCode": RC.EVENT37_RESULT_SUCCESS,
		"journey": _journey(40, 10, [2, 4, 6, 15], 2, 15)})
	var oldId := layer.get_instance_id()
	var isNew := func(): return get_tree().current_scene is Event37Layer and get_tree().current_scene.get_instance_id() != oldId
	await _waitFor(isNew, 3.0)
	layer = get_tree().current_scene as Event37Layer
	await get_tree().create_timer(0.8).timeout
	_check("journey ended (turn 10 / 10): free reset layer", data.isJourneyEnded() and layer != null
		and is_instance_valid(layer._layoutReset) and layer._layoutReset.visible and not layer._layoutHud.visible
		and not (layer._layoutReset.ui("_layoutCost") as Control).visible)
	_check("reddot at the end (reset is free)", data.getTokenPerTurn() == 0 and data.hasReddot())
	await _shot("event37_reset")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1


func _waitForScene() -> Event37Layer:
	await _waitFor(func(): return get_tree().current_scene is Event37Layer, 3.0)
	return get_tree().current_scene as Event37Layer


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
