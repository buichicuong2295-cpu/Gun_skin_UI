## Event31 (build the bridge) offline: protobuf INFO / ENTER / RANKING / TURN / SELECT_MAP packets -> Event31Data,
## Event31Popup (5 x 5 island, grand prize, chest, map cost), first-time choose-map popup, ranking popup, a turn that
## builds a full column (hammers, gifts thrown + collected, character jumps to the top, finish reward layer),
## milestone popup, tutorial, cell gift bubble, choose-chest popup.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event31.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID
const TapProbe = preload("res://tests/tools/tap_probe.gd")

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
	return Event31NetworkHandler.getInstance().onGameMessage(cmd, _proto(cmd, "event31." + type, msg))


static func _gift(id: int, amount: float) -> Dictionary:
	return {"itemId": id, "amount": amount}


static func _mapConfig(id: int, cost: int) -> Dictionary:
	return {"mapId": id, "tokenToPlay": cost, "bonusRate": id * 10,
		"cellRewards": [_gift(IID.GOLD, 100 * id), _gift(IID.EVENT_31_SUB_TOKEN, 5), _gift(IID.GEM, 2 * id)],
		"finishRewardGroups": [
			{"giftGroup": 1, "rewards": [_gift(IID.GOLD, 100000 * id)]},
			{"giftGroup": 2, "rewards": [_gift(IID.GEM, 500 * id)]},
			{"giftGroup": 3, "rewards": [_gift(IID.MEDAL, 1000 * id)]}]}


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
	var data := Event31Data.getInstance()
	var module := Event31Module.getInstance()
	var now := int(TimeUtil.now())
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	UserData.setBoolFromKey("Event31_choose_map_" + str(me), false)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.EVENT_31_INFO, "ResponseEvent31Info", {"timeEnd": now + 30000, "currency": 1000.0,
		"unit": 1, "mapConfigs": [_mapConfig(1, 1), _mapConfig(2, 5), _mapConfig(3, 15)], "currentMap": 1,
		"curToken": 100, "isRanking": false, "hasRankingReward": true}))
	_check("info", data.isEnabled() and data.getToken() == 100 and data.getMapsConfig().size() == 3
		and data.getCurrentMapConfig().getCost() == 1)
	_check("lobby lists event 31", EventManager.getInstance().getEvents().any(func(e): return e["id"] == EventConstant.EVENT_ID.EVENT_31))
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_31) is Event31Views.Item)

	# ── ENTER ──
	var milestones := []
	for i in 5:
		milestones.append({"tokenRequired": (i + 1) * 10, "rewards": [_gift(IID.GEM, (i + 1) * 100)]})
	milestones[4]["rewards"] = [_gift(IID.GOLD, 5000000)]
	_check("enter handled", _send(ProtoCmd.EVENT_31_ENTER, "ResponseEvent31Enter", {"milestones": milestones,
		"currentFinishMapGiftGroup": 1, "curToken": 100, "accToken": 3, "mapSize": 5,
		"mapBuilt": {"cells": [{"index": 2, "rewards": [_gift(IID.GOLD, 100)]}]}}))
	await get_tree().create_timer(0.8).timeout
	var popup := module.getPopup() as Event31Popup
	_check("popup shown", popup != null)
	if popup == null:
		return 1
	_check("map 5 x 5, cell 2 built", popup._map._cells.size() == 25 and popup._map._cells[2]._imgBridge.visible
		and not popup._map._cells[3]._imgBridge.visible)
	_check("grand prize", data.getGrandPrize().getMilestones().size() == 5)
	var choose = popup.get_node_or_null("Event31ChooseMapPopup")
	_check("first time: choose map popup", choose is Event31Popups.ChooseMapPopup and choose._maps.size() == 3)
	await _shot("event31_choose_map")
	if choose:  # a tap on the chest picture (right of the row, out of the cost box) selects that map
		var row = choose._maps[1]
		await _tap((row.ui("_imgItem") as Control).get_global_rect().get_center())
		_check("tap anywhere on a map row selects it", choose._selectedMapId == row.getMapID())
	if choose:
		choose._onBtnCloseClicked()
		await get_tree().create_timer(0.6).timeout
	await _shot("event31_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event31")
		return _fail
	await _tap(popup._btnInventory.get_global_rect().get_center())
	await get_tree().create_timer(0.3).timeout
	var inv := PopupManager.getParentForPopup().get_node_or_null("inventory_ui")
	_check("the bag button opens the inventory", inv != null and inv.visible)
	if inv:
		inv.queue_free()

	# ── ranking ──
	var users := []
	for i in 6:
		users.append({"userID": me if i == 1 else 300 + i, "userName": "Player number %d" % i, "score": (6 - i) * 100,
			"lastUpdated": now - i})
	_send(ProtoCmd.EVENT_31_RANKING_INFO, "ResponseEvent31RankingInfo", {"minUser": 10, "users": users, "rewards": [
		{"rankFrom": 1, "rankTo": 1, "rewards": [_gift(IID.GOLD, 3000000), _gift(IID.GEM, 300), _gift(IID.MEDAL, 30),
			_gift(IID.EVENT_31_TOKEN, 10), _gift(IID.GEM, 5)]},
		{"rankFrom": 2, "rankTo": 3, "rewards": [_gift(IID.GOLD, 2000000), _gift(IID.GEM, 200)]},
		{"rankFrom": 4, "rankTo": 10, "rewards": [_gift(IID.GOLD, 1000000)]}]})
	_check("ranking sorted + my rank", data.getUsersRanking()[0].getUserScore() == 600 and data.getMyRankIndex() == 2
		and popup._txtRankIndex.text == "2")
	popup.showRankingPopup()
	await get_tree().create_timer(0.8).timeout
	var rk := module.getRankingPopup() as Event31RankingPopup
	_check("ranking popup", rk != null and rk._list.get_item_count() == 3 and rk._myRank.visible
		and rk._myRank.hasReward() and rk._btnClaimBar.visible)
	_check("ranking note fits its box", rk != null and Utility._settings(rk._txtNote).font.get_string_size(rk._txtNote.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Utility._settings(rk._txtNote).font_size).x <= rk._txtNote.size.x + 1.0)
	await _shot("event31_ranking")
	if rk:
		rk.hide_popup()
		await get_tree().create_timer(0.6).timeout

	# ── TURN: a full column -> bridge done ──
	var cells := []
	for r in 5:
		cells.append({"index": r * 5, "rewards": [_gift(IID.EVENT_31_SUB_TOKEN, 2) if r % 2 == 0 else _gift(IID.GOLD, 100 + r)]})
	popup._onBtnTurnClicked(-1)  # sends the request (no server), locks the buttons
	_check("turn: buttons locked", popup._btnPlayX1.disabled)
	_send(ProtoCmd.EVENT_31_TURN, "ResponseEvent31Turn", {"mapBuilt": {"cells": cells,
		"mapFinishRewards": [_gift(IID.GOLD, 100000)]}})
	_check("turn: token spent", data.getToken() == 95)
	await get_tree().create_timer(1.6).timeout
	await _shot("event31_turn_hammer")
	_check("turn: gifts thrown", await _waitFor(func(): return popup._itemsEffect.size() == 5, 4.0))
	await _shot("event31_turn_gifts")
	var parent := PopupManager.getParentForPopup()
	_check("finish map: reward layer", await _waitFor(func(): return parent.get_node_or_null("Event31RewardLayer") != null, 15.0))
	_check("grand prize earned sub tokens", data.getGrandPrize().getCurrentAccumulate() == 3 + 2 * 3)
	await get_tree().create_timer(0.8).timeout
	await _shot("event31_finish_reward")
	var layer = parent.get_node_or_null("Event31RewardLayer")
	if layer:
		layer.hide_layer()
		await get_tree().create_timer(0.8).timeout
	# 95 tokens / 15 -> map 2 (cost 5) is the best playable one: the choose-map popup, the map resets when it hides
	var chooseAgain = popup.get_node_or_null("Event31ChooseMapPopup")
	_check("finish map: choose map again", chooseAgain != null)
	if chooseAgain:
		chooseAgain._onBtnCloseClicked()
		await get_tree().create_timer(0.6).timeout
	var resetDone := func(): return not popup._btnPlayX1.disabled and not popup._map._cells[0]._imgBridge.visible
	_check("map reset, buttons unlocked", await _waitFor(resetDone, 3.0))

	# ── SELECT_MAP ──
	_send(ProtoCmd.EVENT_31_SELECT_MAP, "ResponseEvent31SelectMap", {"mapId": 2, "mapBuilt": {"cells": [{"index": 12}]}})
	_check("map changed", data.getCurrentMapConfig().getCost() == 5 and popup._map._cells[12]._imgBridge.visible)

	# ── milestone popup / tutorial / gift bubble / choose chest ──
	popup.showMilestonesPopup()
	await get_tree().create_timer(1.0).timeout
	var ms = popup.getMilestonesPopup()
	_check("milestone popup", ms is Event31Views.MilestonePopup and ms._milestones.size() == 4)
	await _shot("event31_milestones")
	if ms:
		ms._onBtnCloseClicked()
		await get_tree().create_timer(0.7).timeout
	popup._onBtnHelpClicked()
	await get_tree().create_timer(1.0).timeout
	_check("tutorial", popup.get_node_or_null("tutorialPopup") is Event31Popups.Tutorial)
	await _shot("event31_tutorial")
	popup.get_node("tutorialPopup")._onBtnCloseClicked()
	await get_tree().create_timer(0.6).timeout
	var cell: Event31Map.Cell = popup._map._cells[7]
	popup.showPopupGift(GameUtils.getWorldPosition(cell), null)
	await get_tree().create_timer(0.5).timeout
	_check("gift bubble", popup._giftDetails.visible and popup._giftDetails.ui("_panelGifts").get_child_count() == 3)
	await _shot("event31_gift_bubble")
	Event31Popups.ChooseChestPopup.showPopup(popup)
	await get_tree().create_timer(0.8).timeout
	var chest = popup.get_node_or_null("Event31ChooseChestPopup")
	_check("choose chest popup", chest != null and chest._chests.size() == 3)
	_check("chest rows 155 apart (the layout's _panelContainer, not the inner chest's)", chest != null and chest._chests.size() == 3
		and absf(EventUiUtils.getPos(chest._chests[0]).y - EventUiUtils.getPos(chest._chests[1]).y - 155.13) < 1.0)
	await _shot("event31_choose_chest")
	popup.queue_free()
	await get_tree().process_frame
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1


## a real mouse tap at a canvas point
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
