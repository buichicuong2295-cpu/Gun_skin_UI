## Event27 / Event32 offline: protobuf INFO / ENTER / TURN packets -> Event27Data, the Event27 screen of the theme
## (bubble grid, character, chests, grand prize, turn buttons), a 3-bubble turn (character walks, gifts fly, reward
## layer), a quick turn (theme animation, reward layer), tutorial, milestone popup.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event27.gd [shot_dir|-] [theme 0|1|2]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID

var _fail := 0
var _shots := ""
var _tag := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + _tag + ".png"))


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return Event27Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event27." + type, msg))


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


static func _content(chestIds: Array, accumulate: int) -> Dictionary:
	var bubbles := []
	for i in 18:
		var golden := i % 5 == 4
		var item := _gift(IID.GOLD, 100000) if i % 2 == 0 else _gift(chestIds[i % chestIds.size()], 1)
		bubbles.append({"id": i, "type": 1 if golden else 0, "item": item})
	var chests := []
	for k in chestIds.size():
		chests.append({"id": chestIds[k], "currentAccumulate": 3 if k == 0 else 1, "requireAccumulate": 5,
			"rewards": [_gift(IID.GOLD if k % 2 == 0 else IID.GEM, 50000 if k % 2 == 0 else 50)]})
	var ms := []
	for i in 6:
		ms.append({"id": i, "requireAccumulate": (i + 1) * 5, "rewards": [_gift(IID.GEM, (i + 1) * 20)]})
	return {"map": {"row": 6, "column": 3, "bubbles": bubbles}, "character": {"currentIndex": 0},
		"grandPrize": {"currentAccumulate": accumulate, "milestones": ms}, "chests": chests}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var theme := int(args[2]) if args.size() > 2 else 1
	_tag = "_t%d" % theme
	var manager := Event27Manager.getInstance()
	var data := manager.getData()
	var now := int(TimeUtil.now())
	if not ScreenMgr.hasScreen(ScreenMgr.SCREEN_ID.EVENT_27):
		ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.EVENT_27, func(): return Event27Layer.new())
	var tokenId: int = IID.EVENT_32_TOKEN if theme == 2 else IID.EVENT_27_TOKEN
	var chestIds := [21901, 21902, 21903, 21904, 21905]

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.EVENT_27_INFO, "ResponseInfo", {"endTime": now + 86400, "token": 50,
		"unitPrice": 1000.0, "theme": theme, "accumulations": [100, 300, 600]}))
	_check("info", data.isEnabled() and data.getTheme() == theme and data.getToken() == 50 and data.hasReddot())
	_check("collector milestone", FreemodeData.getInstance().has_method("getMilestone") == false
		or FreemodeData.getInstance().getMilestone(tokenId) != null)
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_27) is Event27Views.Icon)

	# ── ENTER -> screen ──
	_check("enter handled", _send(ProtoCmd.EVENT_27_ENTER, "ResponseEnter", {"token": 50,
		"content": _content(chestIds, 3), "buttons": [1, 10, -1]}))
	_check("content", data.getMap().getBubbles().size() == 18 and data.getChests().size() == 5
		and data.getGrandPrize().getMilestones().size() == 6 and data.getButtons() == [1, 10, -1])
	await _waitFor(func(): return get_tree().current_scene is Event27Layer, 3.0)
	var layer := get_tree().current_scene as Event27Layer
	_check("screen", layer != null)
	if layer == null:
		return 1
	await get_tree().create_timer(1.0).timeout
	_check("bubbles / chests / buttons", layer._bubbles.size() == 18 and layer._chests.size() == 5 and layer._buttons.size() == 2)
	_check("chests sorted", layer._chests[0].getChestId() == 21904)
	await _shot("event27_screen")
	if TapProbe.enabled():
		await TapProbe.run(self, layer, "event27")
		return _fail

	# ── normal turn: 3 bubbles ──
	# 2 pieces of chest 21901 (3/5) fill it: the chest pays out, then the reward layer
	var results := [{"id": 3, "rewards": [_gift(IID.GOLD, 100000)]}, {"id": 6, "rewards": [_gift(chestIds[0], 1)]},
		{"id": 7, "rewards": [_gift(chestIds[0], 1)]}]
	_send(ProtoCmd.EVENT_27_TURN, "ResponseTurn", {"token": 47, "spentToken": 3, "listResults": results})
	_check("turn: token", layer._token == 47)
	await get_tree().create_timer(1.0).timeout
	await _shot("event27_turn")
	var parent := PopupManager.getParentForPopup()
	_check("turn: reward layer", await _waitFor(func(): return parent.get_node_or_null("Event27RewardLayer") != null, 12.0))
	await get_tree().create_timer(0.8).timeout
	await _shot("event27_reward")
	var rl = parent.get_node_or_null("Event27RewardLayer")
	if rl:
		rl.hide_layer()
		await get_tree().create_timer(1.0).timeout
	_check("turn: buttons back", await _waitFor(func(): return layer._buttons[0]._layoutTurn.mouse_filter == Control.MOUSE_FILTER_STOP, 3.0))

	# ── quick turn ──
	_send(ProtoCmd.EVENT_27_TURN, "ResponseTurn", {"token": 0, "spentToken": 47, "listResults": [],
		"rewards": [_gift(IID.GOLD, 900000), _gift(IID.GEM, 30), _gift(chestIds[0], 5)], "content": _content(chestIds, 9)})
	await get_tree().create_timer(1.2).timeout
	await _shot("event27_quick")
	_check("quick: reward layer", await _waitFor(func(): return parent.get_node_or_null("Event27RewardLayer") != null, 8.0))
	rl = parent.get_node_or_null("Event27RewardLayer")
	_check("quick: chest pieces filtered", rl != null and rl._items.size() == 2)
	if rl:
		rl.hide_layer()
		await get_tree().create_timer(1.0).timeout
	_check("quick: grand prize synced", layer._grandPrize._grandPrizeData.getCurrentAccumulate() == 9)

	# ── tutorial / milestones ──
	layer.showTutorial()
	await get_tree().create_timer(0.8).timeout
	_check("tutorial", layer._layoutHud.get_node_or_null("tutorialPopup") != null)
	await _shot("event27_tutorial")
	layer._layoutHud.get_node("tutorialPopup")._onBtnCloseClicked()
	await get_tree().create_timer(0.6).timeout
	if theme != 0:  # (happy shark has no milestone popup layout)
		layer.showMilestonesPopup()
		await get_tree().create_timer(1.2).timeout
		var ms = layer.getMilestonesPopup()
		_check("milestone popup", ms != null and ms._milestones.size() == 5)
		await _shot("event27_milestones")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
