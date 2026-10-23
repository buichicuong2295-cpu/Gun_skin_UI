## Quest row taps offline: the finished row of a seeded QuestLayer is tapped with real input events (Input.parse_input_event
## touches, emulated mouse from touch, plain mouse) and jitter; one ScrollList.item_clicked and one claim per tap,
## immediate press feedback (pnlRoot scale), a tap during inertia / right after the layer opens, a drag is no tap.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_quest_tap.gd
extends Node

const A := QuestConstants.QUEST_ACTION
const S := QuestConstants.QUEST_STATUS

var _fail := 0
var _clicks: Array = []  # item_clicked items
var _events := {}  # ScrollList gui_input event class -> count (diagnostic)


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _questList(quests: Array) -> PackedByteArray:
	var p := _packet(PacketId.QUEST_LIST)
	p.putByte(QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL)
	p.putShort(quests.size())
	for q in quests:
		p.putInt(q[0])
		p.putByte(q[1])
		p.putInt(q[2])
		p.putInt(q[3])
		p.putInt(q[4])
		p.putInt(q[5])
		p.putByte(q[6].size())
		for r in q[6]:
			p.putInt(r[0])
			p.putInt(r[1])
	p.putByte(0)  # special ids
	p.putInt(20)  # renew ticket
	for v in [3, 10, 20]:  # weekly
		p.putInt(v)
	p.putByte(0)  # gifts
	p.putInt(5)
	p.putInt(ItemConstants.ITEM_ID.GEM)
	p.putByte(1)
	p.putByte(3)
	return p.getData()


func _seed() -> void:
	var GOLD := ItemConstants.ITEM_ID.GOLD
	var quests := []
	for i in 6:
		var finished := i < 3
		quests.append([10 + i, S.FINISHED if finished else S.PROCESSING, A.FREEMODE_PLAY, 0, 10, 10 if finished else 2,
			[[GOLD, 1000 * (i + 1)]]])
	var data := _questList(quests)
	QuestModule.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)


## canvas (design) point -> window point: what the OS gives Input.parse_input_event / Viewport.push_input
func _win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


func _flush() -> void:
	Input.flush_buffered_events()


## a finger touch (index 0): Godot emulates the mouse from it (emulate_mouse_from_touch, on by default)
func _touch(p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = pressed
	e.position = _win(p)
	Input.parse_input_event(e)
	_flush()


func _touchDrag(from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = _win(to)
	e.relative = _win(to) - _win(from)
	e.velocity = e.relative * 60.0
	Input.parse_input_event(e)
	_flush()


## a plain mouse (desktop)
func _mouse(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = _win(p)
	e.global_position = e.position
	Input.parse_input_event(e)
	_flush()


func _mouseMove(from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = _win(to)
	e.global_position = e.position
	e.relative = _win(to) - _win(from)
	Input.parse_input_event(e)
	_flush()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## press at p, move `jitter` px along the list axis in small steps (a frame each), release there
func _tap(p: Vector2, jitter: float, useTouch: bool) -> void:
	if useTouch:
		_touch(p, true)
	else:
		_mouse(p, true)
	await get_tree().process_frame
	var cur := p
	var steps := maxi(1, ceili(absf(jitter) / 3.0)) if jitter != 0.0 else 0
	for i in steps:
		var nxt := p + Vector2(0, jitter * (i + 1) / steps)
		if useTouch:
			_touchDrag(cur, nxt)
		else:
			_mouseMove(cur, nxt)
		cur = nxt
		await get_tree().process_frame
	if useTouch:
		_touch(cur, false)
	else:
		_mouse(cur, false)
	await get_tree().process_frame


func _row(layer: QuestLayer, id: int) -> Control:
	var w := layer.getItem(id)
	return w.get_parent() as Control if w else null


func _rowCenter(layer: QuestLayer, id: int) -> Vector2:
	var cell := _row(layer, id)
	return cell.get_global_rect().get_center()


## send count: one claim = blockQuestClaimRequest raised with the row's id (the network itself is offline)
func _resetClaim() -> void:
	QuestModule.getInstance().blockQuestClaimRequest = false
	QuestModule.getInstance().removeTimeout(PacketId.QUEST_CLAIM)
	QuestModuleData.getInstance().setClaimingQuestId(-1)
	_clicks.clear()


func _claimed() -> int:
	return QuestModuleData.getInstance().getClaimingQuestId() if QuestModule.getInstance().blockQuestClaimRequest else -1


func _tapCase(layer: QuestLayer, label: String, id: int, jitter: float, useTouch: bool, expectClick: bool) -> void:
	_resetClaim()
	await _tap(_rowCenter(layer, id), jitter, useTouch)
	var row := _row(layer, id)
	var ok: bool
	if expectClick:
		ok = _clicks.size() == 1 and _clicks[0] == row and _claimed() == id
	else:
		ok = _clicks.is_empty() and _claimed() == -1
	_check("%s: %s (clicks %d, claimed %d)" % [label, "one claim" if expectClick else "no claim", _clicks.size(), _claimed()], ok)
	await _frames(20)  # press feedback back to 1, inertia (if any) settled
	layer._tableViewItems.scroll_to_top()


func run() -> int:
	print("emulate_mouse_from_touch=", Input.is_emulating_mouse_from_touch(), " emulate_touch_from_mouse=",
		Input.is_emulating_touch_from_mouse(), " final_transform=", get_tree().root.get_final_transform())
	QuestModuleData.getInstance().reset()
	_seed()
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var layer: QuestLayer = QuestModule.getInstance().showQuestLayer()
	var list: ScrollList = layer._tableViewItems
	list.item_clicked.connect(func(item): _clicks.append(item))
	list.gui_input.connect(func(e: InputEvent):
		_events[e.get_class()] = _events.get(e.get_class(), 0) + 1)

	# a tap right after the layer opens (during the zoom-in show animation)
	await _frames(3)
	_check("6 rows", list.get_item_count() == 6)
	if list.get_item_count() != 6:
		return _fail
	print("  list global rect ", list.get_global_rect(), " row 10 ", _row(layer, 10).get_global_rect())
	_resetClaim()
	await _tap(_rowCenter(layer, 10), 0, true)
	_check("tap right after the layer opens: one claim (clicks %d, claimed %d)" % [_clicks.size(), _claimed()],
		_clicks.size() == 1 and _claimed() == 10)
	print("  events on the list: ", _events)
	await get_tree().create_timer(0.6).timeout
	# a still finger during the zoom-in (the list's scale changes under it) is no move: no fling
	_check("tap during the open animation does not scroll the list (offset %.1f)" % list._scroll_offset,
		absf(list._scroll_offset) < 1.0)
	list.scroll_to(0.0, 0.0)  # stops an inertia / bounce too
	await _frames(2)

	# immediate feedback: pnlRoot scaled down on the press (JS AnimationUtils.addPressAnimation, TOUCH_BEGAN)
	_resetClaim()
	var w := layer.getItem(11)
	var pnl: Control = w.ui("pnlRoot")
	var p := _rowCenter(layer, 11)
	_touch(p, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("press feedback on the press (pnlRoot scale %.3f, pivot %s)" % [pnl.scale.x, pnl.pivot_offset],
		pnl.scale.x < 0.99 and pnl.pivot_offset.distance_to(pnl.size * 0.5) < 1.0)
	_touch(p, false)
	await get_tree().process_frame
	_check("release claims at once", _claimed() == 11 and _clicks.size() == 1)
	await get_tree().create_timer(0.3).timeout
	_check("press feedback back to 1 (%.3f)" % pnl.scale.x, absf(pnl.scale.x - 1.0) < 0.01)

	# touch (+ emulated mouse) taps with jitter; JS: ccui.ScrollView._childFocusCancelOffset = 5 cancels the click
	# (native cocos2d-x MOVE_INCH = 7/160 inch on the main axis; ScrollList: at least tap_threshold = 10 design px)
	var slop: float = list._tapSlop() * absf(list.get_global_transform_with_canvas().get_scale().y)
	print("  tap slop %.2f design px (dpi %d, screen scale %.3f)" % [slop, DisplayServer.screen_get_dpi(),
		get_tree().root.get_final_transform().get_scale().x])
	_check("tap slop: 10 design px at least, 7/160 inch at least", slop >= 10.0 - 0.01
		and slop >= ScrollList.TAP_SLOP_INCH * DisplayServer.screen_get_dpi() / get_tree().root.get_final_transform().get_scale().x - 0.01)
	for useTouch in [true, false]:
		var dev := "touch" if useTouch else "mouse"
		for j in [0.0, 3.0, 8.0, 12.0, 18.0]:
			await _tapCase(layer, "%s tap, %d px jitter" % [dev, j], 12, j, useTouch, j <= slop)
			await _tapCase(layer, "%s tap, %d px jitter up" % [dev, j], 12, -j, useTouch, j <= slop)
		var far := maxf(40.0, slop * 2.0)  # a tiny headless window has a big slop in design px
		await _tapCase(layer, "%s %d px drag" % [dev, far], 12, far, useTouch, false)
		await _tapCase(layer, "%s %d px drag up" % [dev, far], 12, -far, useTouch, false)
	print("  events on the list: ", _events)

	# a tap while the inertia runs: the first tap stops the list and claims (JS: the press stops the auto scroll and
	# the row still gets its click)
	list.scroll_to_top()
	await _frames(2)
	var start := _rowCenter(layer, 13)  # the 4th row, inside the list
	_touch(start, true)
	await get_tree().process_frame
	var cur := start
	for i in 6:
		var nxt := cur + Vector2(0, -25)
		_touchDrag(cur, nxt)
		cur = nxt
		await get_tree().create_timer(1.0 / 60.0).timeout  # a finger moves at 60 Hz
	_touch(cur, false)
	await get_tree().process_frame
	_check("fling starts the inertia (velocity %.0f, offset %.1f / %.1f, bouncing %s)" % [list._velocity, list._scroll_offset, list._max_scroll, list._bouncing], list._inertia_active)
	await get_tree().create_timer(0.1).timeout
	_resetClaim()
	var target := 12
	for id in [10, 11, 12, 13, 14, 15]:  # a row fully inside the list now
		var r := _row(layer, id).get_global_rect()
		if list.get_global_rect().encloses(r):
			target = id
			break
	var tp := _rowCenter(layer, target)
	_touch(tp, true)
	await get_tree().process_frame
	var offAtPress := list._scroll_offset
	_check("the press stops the inertia", not list._inertia_active)
	_touch(tp, false)
	await get_tree().process_frame
	_check("tap during inertia: one click on the row under the finger (clicks %d, row %s)" % [_clicks.size(),
		_clicks[0].get_child(0).getId() if _clicks.size() > 0 else -1],
		_clicks.size() == 1 and (_clicks[0] as Control).get_global_rect().has_point(tp))
	if offAtPress >= 0.0 and offAtPress <= list._max_scroll:
		_check("list stays where the press stopped it", absf(list._scroll_offset - offAtPress) < 1.0)
	else:  # stopped overscrolled: it bounces back on the release (ccui _startBounceBackIfNeeded)
		await get_tree().create_timer(0.6).timeout
		_check("list stopped overscrolled bounces back (%.1f / %.1f)" % [list._scroll_offset, list._max_scroll],
			list._scroll_offset >= -0.5 and list._scroll_offset <= list._max_scroll + 0.5)
	await _frames(20)

	# touch without the mouse emulation (input_devices/pointing/emulate_mouse_from_touch off): the touch path alone
	Input.set_emulate_mouse_from_touch(false)
	_events.clear()
	for j in [0.0, 8.0, 18.0]:
		await _tapCase(layer, "touch only, %d px jitter" % j, 12, j, true, j <= slop)
	_check("touch only: no mouse event reached the list", not _events.has("InputEventMouseButton"))
	# a drag held across frames is not ended by the mouse safety of _process (no mouse button down)
	_resetClaim()
	var hp := _rowCenter(layer, 12)
	var held := Vector2(0, -minf(maxf(30.0, slop * 1.5), 150.0))
	_touch(hp, true)
	await _frames(5)
	_touchDrag(hp, hp + held)
	await _frames(5)
	_check("touch only: the held drag follows the finger (drag %s, offset %.1f)" % [list._drag_active, list._scroll_offset],
		list._drag_active and list._scroll_offset > 20.0)
	_touch(hp + held, false)
	await get_tree().process_frame
	_check("touch only: the release ends the drag, no claim", not list._drag_active and _clicks.is_empty())
	Input.set_emulate_mouse_from_touch(true)
	await _frames(30)
	list.scroll_to_top()

	# a tap outside the panel still closes the layer (touch on the black layer)
	await get_tree().create_timer(0.5).timeout
	_resetClaim()
	_touch(Vector2(20, 20), true)
	await get_tree().process_frame
	print("  under (20, 20): ", get_viewport().gui_get_hovered_control().get_path(), " bgr ", layer._bgr.get_path(), " showing ", layer._isShowing, " ", layer._closeEnabled)
	_touch(Vector2(20, 20), false)
	await get_tree().create_timer(0.6).timeout
	_check("tap outside closes the layer", not is_instance_valid(layer) or not layer.is_inside_tree())
	_resetClaim()
	return _fail
