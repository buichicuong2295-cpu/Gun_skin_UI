## Event28 (train trip) offline: protobuf INFO / ENTER / CHOOSE_GRAND_PRIZE / TURN / RANKING / RESET packets ->
## Event28Data, the Event28 screen (map with 15 stations, train spine, buttons), tutorial, intro + grand prize
## choice, a turn visiting two stations (train run, dropped gifts, result popup), single-station result with its
## rewards bubble, ranking popup, the reset layer once every station is claimed.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event28.gd [shot_dir]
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
	return Event28Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event28." + type, msg))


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


static func _session(token: int, claimed: Array, chosen: bool, lastGroupId: int = -1) -> Dictionary:
	var groups := []
	for i in 15:
		var rewards := [_gift(IID.GOLD, 10000 * (i + 1)), _gift(IID.GEM, i + 1)]
		if i % 3 == 0:
			rewards.append(_gift(IID.EVENT_28_TOKEN, 5))
		groups.append({"sectionId": 1 + i / 5, "groupId": 101 + i, "rewards": rewards,
			"isComplete": claimed.has(i), "isGrandGift": i == 7})
	return {"userToken": token, "tokenPerRound": 10, "tokenQuickPlay": 50, "ticketToReset": 200, "quickPlayCount": 5,
		"rewardGroups": groups, "isSelectGrandGift": chosen, "lastGroupId": lastGroupId}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var manager := Event28Manager.getInstance()
	var data := manager.getData()
	var now := int(TimeUtil.now())
	var me := EventRankingData._myUserId()
	UserData.setBoolFromKey(manager.getTutorialKey(), false)
	if not ScreenMgr.hasScreen(ScreenMgr.SCREEN_ID.EVENT_28):
		ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.EVENT_28, func(): return Event28Layer.new())

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.EVENT_28_INFO, "ResponseEvent28Info", {"timeEnd": now + 30000, "currency": 1000.0,
		"unit": 1, "tokenPerRound": 10, "tokenQuickPlay": 50, "isRanking": false, "hasRankingReward": true,
		"userToken": 100, "quickPlayCount": 5, "grandGiftGroups": [
			{"groupId": 900, "rewards": [_gift(IID.GOLD, 5000000), _gift(IID.GEM, 500)], "isGrandGift": true},
			{"groupId": 901, "rewards": [_gift(IID.MEDAL, 20000), _gift(IID.GEM, 300)], "isGrandGift": true},
			{"groupId": 902, "rewards": [_gift(IID.GEM, 2000)], "isGrandGift": true},
			{"groupId": 903, "rewards": [_gift(IID.GOLD, 2000000), _gift(IID.MEDAL, 5000), _gift(IID.GEM, 100)], "isGrandGift": true}]}))
	_check("info", data.isEnabled() and data.getToken() == 100 and data.getGrandPrizeOptions().size() == 4
		and data.getTokenPerTurn() == 10 and data.hasReddot())
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_28) is Event28Widgets.Icon)

	# ── ENTER -> screen ──
	_check("enter handled", _send(ProtoCmd.EVENT_28_ENTER, "ResponseEvent28Enter", {"returnCode": 1,
		"sessionInfo": _session(100, [], false)}))
	_check("gifts sorted, grand at 7", data.getGifts().size() == 15 and data.getGrandPrizeIndex() == 7)
	var layer: Event28Layer = await _waitForScene()
	_check("screen opened", layer != null)
	if layer == null:
		return 1
	await get_tree().create_timer(0.8).timeout
	_check("15 stations", layer._nodeMap._buildings.size() == 15 and layer._nodeMap._stationYList.size() == 15)
	var tut = layer._tutorialPopup
	_check("first visit: tutorial", tut is Event28Popups.TutorialPopup and tut.visible)
	await _shot("event28_tutorial")
	if tut:
		tut._onBtnCloseClicked()
	_check("intro -> grand prize choice", await _waitFor(func(): return is_instance_valid(layer._giftSelectPopup), 5.0))
	await get_tree().create_timer(0.8).timeout
	var sel := layer._giftSelectPopup
	if sel:
		sel.showHintChooseGift()  # the "choose a gift" inform's callback
		await get_tree().create_timer(0.4).timeout
		_check("no choice: hint hand on the first option", is_instance_valid(sel._nodeHint) and sel._isShowedHint)
	await _shot("event28_choose_gift")
	if sel:
		sel.onSelectOption(sel._optionWidgets[1])
		await get_tree().process_frame
		_check("option picked: hint hand gone", not is_instance_valid(sel._nodeHint))
		_check("option selected", sel._selectedIndex == 1)
	_send(ProtoCmd.EVENT_28_CHOOSE_GRAND_PRIZE, "ResponseEvent28ChooseGrandPrize", {"resultCode": 1, "grandGiftGroupId": 901})
	_check("grand prize chosen", data.isChosenGiftParis() and data.getGrandPrize().getId() == 901
		and data.getGrandPrize().getItems().has(IID.MEDAL))
	await get_tree().create_timer(2.0).timeout
	_check("controls back", layer._layoutControlButton.visible and layer._btnGoToN.visible)
	await _shot("event28_map")
	if TapProbe.enabled():
		await TapProbe.run(self, layer, "event28")
		return _fail

	# ── ranking ──
	var users := []
	for i in 6:
		users.append({"userID": me if i == 1 else 400 + i, "userName": "Conductor %d" % i, "score": (6 - i) * 100,
			"lastUpdated": now - i})
	_send(ProtoCmd.EVENT_28_RANKING_INFO, "ResponseEvent28RankingInfo", {"minUser": 10, "users": users, "rewards": [
		{"rankFrom": 1, "rankTo": 1, "rewards": [_gift(IID.GOLD, 3000000), _gift(IID.GEM, 300), _gift(IID.MEDAL, 30)]},
		{"rankFrom": 2, "rankTo": 3, "rewards": [_gift(IID.GOLD, 2000000), _gift(IID.GEM, 200), _gift(IID.MEDAL, 20)]},
		{"rankFrom": 4, "rankTo": 10, "rewards": [_gift(IID.GOLD, 1000000)]}]})
	_check("my rank", data.getMyRankIndex() == 2)
	layer._onBtnRankingClicked()
	await get_tree().create_timer(0.8).timeout
	var rk := layer._rankingPopup
	_check("ranking popup", rk != null and rk._list.get_item_count() == 3 and rk._myRank.visible and rk._layoutClaim.visible)
	_check("ranking note fits its box", rk != null and Utility._settings(rk._txtNote).font.get_string_size(rk._txtNote.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Utility._settings(rk._txtNote).font_size).x <= rk._txtNote.size.x + 1.0)
	await _shot("event28_ranking")
	if rk:
		rk.hide_popup()
		await get_tree().create_timer(0.6).timeout

	# ── TURN: two stations ──
	layer._onPressRunButton(layer._btnGoTo1)
	_send(ProtoCmd.EVENT_28_TURN, "ResponseEvent28Turn", {"returnCode": 1, "userToken": 90, "tokenPerRound": 10,
		"tokenQuickPlay": 50, "ticketToReset": 200, "rewardGroupIds": [104, 102], "quickPlayCount": 5})
	_check("turn: gifts claimed", data.getGifts()[3].isClaimed() and data.getGifts()[1].isClaimed() and layer._token == 90)
	await get_tree().create_timer(2.5).timeout
	await _shot("event28_train")
	var parent: Node = layer
	_check("turn: result popup", await _waitFor(func(): return parent.get_node_or_null("Event28ResultPopup") != null, 25.0))
	var result = parent.get_node_or_null("Event28ResultPopup")
	_check("result: multi (grid)", result != null and result._grid.visible and not is_instance_valid(result._resultBuilding))
	await get_tree().create_timer(1.0).timeout
	await _shot("event28_result_multi")
	if result:
		result._onBtnClaimClicked()
		var ref: WeakRef = weakref(result)  # (a lambda capture of a freed node is an engine error)
		await _waitFor(func(): return ref.get_ref() == null, 6.0)

	# ── TURN: one station (the grand prize) -> the station bubble ──
	await get_tree().create_timer(0.5).timeout
	layer._onPressRunButton(layer._btnGoTo1)
	_send(ProtoCmd.EVENT_28_TURN, "ResponseEvent28Turn", {"returnCode": 1, "userToken": 80, "tokenPerRound": 10,
		"tokenQuickPlay": 50, "ticketToReset": 200, "rewardGroupIds": [901], "quickPlayCount": 5})  # the grand station took the chosen group id
	_check("single: result popup", await _waitFor(func(): return parent.get_node_or_null("Event28ResultPopup") != null, 25.0))
	result = parent.get_node_or_null("Event28ResultPopup")
	_check("single: station bubble", result != null and is_instance_valid(result._resultBuilding)
		and result._resultBuilding.getItemWidgets().size() == 2)
	await get_tree().create_timer(1.5).timeout
	await _shot("event28_result_single")
	if result:
		result._onBtnClaimClicked()
		var ref: WeakRef = weakref(result)  # (a lambda capture of a freed node is an engine error)
		await _waitFor(func(): return ref.get_ref() == null, 6.0)

	# ── all claimed -> reset layer ──
	var all := []
	for i in 15:
		all.append(i)
	_send(ProtoCmd.EVENT_28_RESET, "ResponseEvent28Reset", {"returnCode": 1, "sessionInfo": _session(80, all, true, 108)})
	var oldId := layer.get_instance_id()  # (not the node: a lambda capture of a freed node is an engine error)
	var isNew := func(): return get_tree().current_scene is Event28Layer and get_tree().current_scene.get_instance_id() != oldId
	await _waitFor(isNew, 3.0)
	layer = get_tree().current_scene as Event28Layer
	await get_tree().create_timer(0.8).timeout
	_check("reset layer", layer != null and is_instance_valid(layer._layoutReset) and layer._layoutReset.visible
		and not layer._layoutHud.visible)
	await _shot("event28_reset")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1


func _waitForScene() -> Event28Layer:
	await _waitFor(func(): return get_tree().current_scene is Event28Layer, 3.0)
	return get_tree().current_scene as Event28Layer
