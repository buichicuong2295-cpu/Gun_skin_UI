## Quick arrow taps on the "scroll to choose" selectors (NodePayBehavior: Event30 phở mode picker, Event22 / 33 / 36,
## offers, NocIndex, Endless Boss / Prophecy pay buttons; ScrollList.scroll_by): Cocos moveBy actions started while
## another runs add up, so N taps = N steps. The port tweened to position + dx read mid-slide and stopped between two
## buttons. Taps are real mouse clicks on the arrows (a disabled arrow eats them), several within one slide.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_fast_arrow_taps.gd [shot_dir]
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
	return Event30Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event30." + type, msg))


static func _content() -> Dictionary:
	var modes := []
	for i in range(1, 5):
		modes.append({"id": i, "cost": i * 50, "gifts": []})
	return {"map": {"nRow": 3, "nColumn": 3}, "grandPrize": {"currentAccumulate": 3, "milestones": [
		{"id": 1, "accumulate": 10, "rewards": [{"itemId": ItemConstants.ITEM_ID.GEM, "amount": 100}]}]},
		"modes": modes}


## a mouse click at the button's centre on screen (press, a frame, release): a disabled button ignores it
func _tap(btn: Control) -> void:
	var at := btn.get_global_transform_with_canvas() * (btn.size * 0.5)  # the popup sits on a CanvasLayer
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)  # viewport coords (the test window is scaled down)
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## the selector rests on button `index`: the index, the slide offset, the arrows, the faded buttons and the mode
func _checkRest(tag: String, nm: Event30NodeMode, index: int, faded: Array = []) -> void:
	var want := nm._layout.size.x * 0.5 - EventUiUtils.getPos(nm._btns[index]).x
	var x := EventUiUtils.getPos(nm._node).x
	_check("%s: index %d (want %d)" % [tag, nm._index, index], nm._index == index)
	_check("%s: node x %.2f on button %d (%.2f)" % [tag, x, index, want], absf(x - want) < 0.01)
	_check("%s: arrows prev %s next %s" % [tag, not nm._btnPrev.disabled, not nm._btnNext.disabled],
		nm._btnPrev.disabled == (index == 0) and nm._btnNext.disabled == (index == nm._btns.size() - 1))
	# the faded-out buttons (the ones slid past) end at 0; the others stay opaque, clipped by _layout like JS
	var alphaOk := is_equal_approx((nm._btns[index] as CanvasItem).modulate.a, 1.0)
	for i in faded:
		alphaOk = alphaOk and is_equal_approx((nm._btns[i] as CanvasItem).modulate.a, 0.0)
	_check("%s: button %d shown, %s faded out" % [tag, index, faded], alphaOk)
	var modeId: int = nm._btns[index].getModeId()
	var data := Event30Manager.getInstance().getData()
	_check("%s: mode %d selected (data %d, cost %s)" % [tag, nm.getCurrentModeId(), data.getCurrentMode(),
		data.getMode(modeId).getCost()], nm.getCurrentModeId() == modeId and data.getCurrentMode() == modeId)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── the old tween (to position + dx read at the tap) vs moveBy, two taps 0.1 s apart ──
	var old := Control.new()
	var new := Control.new()
	scene.add_child(old)
	scene.add_child(new)
	for k in 2:
		old.create_tween().tween_property(old, "position:x", old.position.x - 180, 0.3) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		ActionUtils.tweenMoveBy(new.create_tween(), new, Vector2(-180, 0), 0.3) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.5).timeout
	print("INFO old tween after 2 quick taps: x %.1f (2 steps = -360)" % old.position.x)
	_check("old tween stops between two steps (the bug)", absf(old.position.x + 360) > 1)
	_check("tweenMoveBy adds the 2 steps: x %.2f" % new.position.x, absf(new.position.x + 360) < 0.01)
	old.queue_free()
	new.queue_free()

	# ── ScrollList.scroll_by: 3 quick steps of 100 = 300 ──
	var list := ScrollList.new()
	list.axis = ScrollList.Axis.HORIZONTAL
	list.size = Vector2(400, 100)
	scene.add_child(list)
	for i in 10:
		var c := ColorRect.new()
		c.custom_minimum_size = Vector2(100, 100)
		c.size = c.custom_minimum_size
		list.add_item(c)
	await _frames(2)
	for k in 3:
		list.scroll_by(100)
		await _frames(3)
	await get_tree().create_timer(0.5).timeout
	_check("scroll_by x3 quick: offset %.2f (300)" % list._scroll_offset, absf(list._scroll_offset - 300) < 0.01)
	list.queue_free()

	# ── VipSelectGiftType (VIP daily gift, looping): next x2 quick, then prev next prev quick ──
	var panel := Control.new()
	panel.size = Vector2(220, 120)
	panel.clip_contents = true
	scene.add_child(panel)
	var nodeGifts := Control.new()
	panel.add_child(nodeGifts)
	var vPrev := Button.new()
	var vNext := Button.new()
	var box := VipSelectGiftType.create()
	box.setElement(panel, nodeGifts, vPrev, vNext, null, null)
	box._ignoreCallbackSwitchGift = true  # no VIP_SELECT_GIFT_TYPE offline
	box.setData([VipData.Gifts.create(VipConstants.GIFT_GOLD, [ItemGiftData.create(ItemConstants.ITEM_ID.GOLD, 1000)]),
		VipData.Gifts.create(VipConstants.GIFT_DIAMOND, [ItemGiftData.create(ItemConstants.ITEM_ID.GEM, 10)]),
		VipData.Gifts.create(VipConstants.GIFT_ITEM, [ItemGiftData.create(ItemConstants.ITEM_ID.GEM, 20)])])
	await _frames(2)
	for seq in [[vNext, vNext], [vPrev, vNext, vPrev]]:
		for b in seq:
			(b as Button).pressed.emit()
			await _frames(2)
		await get_tree().create_timer(0.6).timeout
		var want := panel.size.x * 0.5 - (box._giftNodes[box._index] as Control).position.x
		_check("vip gift type %d taps: x %.2f on gift %d (%.2f)" % [seq.size(), nodeGifts.position.x, box._index, want],
			absf(nodeGifts.position.x - want) < 0.01)
	panel.queue_free()

	# ── Event30 phở popup: the mode picker (4 modes) ──
	var now := int(TimeUtil.now())
	var mgr := Event30Manager.getInstance()
	_send(ProtoCmd.EVENT_30_INFO, "ResponseInfo", {"endTime": now + 30000, "token": 1000, "unitPrice": 1000.0,
		"isRanking": false, "hasRankingReward": false, "info": _content()})
	_check("enter handled", _send(ProtoCmd.EVENT_30_ENTER, "ResponseEnter", {"token": 1000, "currentModeId": 1,
		"info": _content()}))
	await _frames(2)
	var popup := mgr.getPopup() as Event30Popup
	_check("popup shown", popup != null)
	if popup == null:
		return 1
	await get_tree().create_timer(0.8).timeout
	var nm := popup._nodeMode
	# the popup zooms in: tap once the arrow stays put (a slow frame kept it moving after 0.8 s)
	var last := Vector2.INF
	for k in 120:
		var at := nm._btnNext.get_global_transform_with_canvas().origin
		if at.is_equal_approx(last):
			break
		last = at
		await _frames(3)
	_check("4 modes", nm._btns.size() == 4)
	_checkRest("start", nm, 0)
	await _shot("fast_taps_0_start")

	# next x3 within one slide (0.3 s): 3 steps to the last mode, the next arrow off
	for k in 3:
		await _tap(nm._btnNext)
	_check("index runs ahead of the slide (3)", nm._index == 3)
	await get_tree().create_timer(0.1).timeout
	await _shot("fast_taps_1_mid_slide")
	await get_tree().create_timer(0.6).timeout
	_checkRest("next x3", nm, 3, [0, 1, 2])
	await _shot("fast_taps_2_next_x3")

	# next at the end: the arrow is disabled, nothing moves
	await _tap(nm._btnNext)
	await _tap(nm._btnNext)
	await get_tree().create_timer(0.5).timeout
	_checkRest("next at the end", nm, 3, [0, 1, 2])

	# alternating prev / next / prev / prev quickly: 3 -> 2 -> 3 -> 2 -> 1
	for b in [nm._btnPrev, nm._btnNext, nm._btnPrev, nm._btnPrev]:
		await _tap(b)
	await get_tree().create_timer(0.7).timeout
	_checkRest("prev next prev prev", nm, 1, [0, 2, 3])
	await _shot("fast_taps_3_alternate")

	# prev x5 quick from 1: one step, the prev arrow off at 0, the other taps eaten
	for k in 5:
		await _tap(nm._btnPrev)
	await get_tree().create_timer(0.7).timeout
	_checkRest("prev x5 at the start", nm, 0, [1, 2, 3])

	# next, then the data resyncs mid-slide (_syncData -> _clearBtns): no leftover move on the new layout
	await _tap(nm._btnNext)
	await _tap(nm._btnNext)
	nm._syncData()
	await get_tree().create_timer(0.7).timeout
	var cur := nm._index
	_checkRest("resync mid-slide", nm, cur)
	await _shot("fast_taps_4_end")

	# PIS-2590: the cost under "Nấu thường" (chef hat + number) is part of the cook button (_imgNormalPlay: the mode
	# buttons are not touchable, JS setTouchEnabled(false)); the popup's _layout is its own, not the picker's clip panel
	await get_tree().create_timer(0.7).timeout
	_check("popup _layout is the popup's", popup._layout.get_parent() == popup.getRootNode())
	var cook := popup._imgNormalPlay
	var hat: Control = popup.ui("_imgTokenNormal")
	var costText: Control = nm._btns[nm._index]._txtMode
	for c: Control in [hat, costText]:
		var at := c.get_global_transform_with_canvas() * (c.size * 0.5)
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		get_viewport().push_input(m, true)
		await _frames(2)
		var h := get_viewport().gui_get_hovered_control()
		_check("cost %s: the touch goes to the cook button (%s)" % [c.name, h.name if h else "none"], h == cook)
	var base := cook.scale
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = costText.get_global_transform_with_canvas() * (costText.size * 0.5)
	press.global_position = press.position
	get_viewport().push_input(press, true)
	await _frames(2)
	_check("cost pressed: the cook button shrinks", cook.scale.x < base.x)
	await _shot("PIS-2590_cost_pressed")
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	get_viewport().push_input(release, true)
	await _frames(2)
	_check("cost tapped: a turn is sent", not mgr.getNetwork().canSendCmd(ProtoCmd.EVENT_30_TURN))

	popup.queue_free()
	await get_tree().process_frame
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
