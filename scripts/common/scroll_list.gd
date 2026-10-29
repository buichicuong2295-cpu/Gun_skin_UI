class_name ScrollList
extends Control
## ScrollList — Reusable scroll list with bounce-back, inertia and drag (from the Bingo port, D:/project/bingo/client).
## Replaces cc.ScrollView / ccui.ListView / ccui.ScrollView (cc2gd rule 9).
## Supports both vertical (default) and horizontal orientation. Items are
## stacked along the main axis; `item_align` controls cross-axis alignment.
##
## Usage (vertical — default):
##   var sl := ScrollList.new()
##   sl.size = Vector2(400, 600)
##   parent.add_child(sl)
##   sl.add_item(some_control)
##
## Usage (horizontal):
##   var sl := ScrollList.new()
##   sl.axis = ScrollList.Axis.HORIZONTAL
##   sl.size = Vector2(450, 70)
##   sl.item_align = ScrollList.ItemAlign.CENTER
##   parent.add_child(sl)
##   sl.add_item(some_control)

# ──────────────────────── Config ────────────────────────
## Scroll axis. Named `Axis` (not `Orientation`) to avoid shadowing Godot's
## built-in `Orientation` global enum which other Controls (BoxContainer,
## Slider…) export — GDScript's @export parser trips on the collision.
enum Axis { VERTICAL, HORIZONTAL }
## Cross-axis alignment for items. For HORIZONTAL scroll this maps to
## top/center/bottom; for VERTICAL it maps to left/center/right.
enum ItemAlign { LEFT, CENTER, RIGHT }

## Scroll direction. Main axis = scroll direction; cross axis = alignment.
@export var axis: Axis = Axis.VERTICAL
## Cross-axis alignment (see ItemAlign)
@export var item_align: ItemAlign = ItemAlign.LEFT
## Space between items
@export var separation: float = 3.0
## Max overscroll distance in pixels
@export var max_overscroll: float = 120.0
## Overscroll resistance (higher = harder to pull)
@export var overscroll_resistance: float = 3.0
## Bounce back duration in seconds (ccui.ScrollView BOUNCE_BACK_DURATION, attenuated: most of it is the tail)
@export var bounce_duration: float = 1.0
## Minimum release speed (px/s) that starts the inertia
@export var inertia_min_velocity: float = 50.0
## Max main-axis movement (design px) to still count as a tap rather than a drag; the slop is at least
## TAP_SLOP_INCH on the screen (see _tapSlop)
@export var tap_threshold: float = 10.0
## Pixels per wheel tick / arrow-button tick (animated via `scroll_by`)
@export var wheel_step: float = 40.0
## When false, drag/wheel/touch scroll input is ignored (taps still fire
## item_clicked). Useful when content fits the viewport — JS calls
## `setTouchEnabled(false)` in the same scenario.
@export var scroll_enabled: bool = true

# ──────────────────────── Signals ────────────────────────
## Emitted when a press+release happens without enough drag to count as scroll.
## `item` is the ScrollList item under the release position (may be null).
signal item_clicked(item: Control)

## Cocos ccui.ScrollView MOVE_INCH (7 / 160 inch on the main axis): a move past it cancels the child's click
## (interceptTouchEvent, _childFocusCancelOffsetInInch) — the native build's touch slop
const TAP_SLOP_INCH := 7.0 / 160.0
## ccui.ScrollView inertia: the fling moves MOVEMENT_FACTOR * the release speed, in sqrt(sqrt(speed / 5)) s, quintic
## ease-out; past an edge the auto scroll brakes (OUT_OF_BOUNDARY_BRAKING_FACTOR) and bounces back
const INERTIA_MOVEMENT_FACTOR := 0.7
const OUT_OF_BOUNDARY_BRAKING_FACTOR := 0.05
## release speed = the last NUMBER_OF_GATHERED_MOVES moves over their time (none past TOUCH_TOTAL_TIME_THRESHOLD)
const NUMBER_OF_GATHERED_MOVES := 5
const TOUCH_TOTAL_TIME_THRESHOLD := 0.5
## a finger held still this long before the release: no fling (else the speed of the moves before the pause carries on)
const STILL_BEFORE_RELEASE := 0.08

# ──────────────────────── Internal ────────────────────────
var _content: Control = null
var _items: Array[Control] = []

var _scroll_offset: float = 0.0
var _max_scroll: float = 0.0

var _drag_active: bool = false
var _drag_start_pos: float = 0.0
var _drag_start_scroll: float = 0.0
var _drag_last_pos: float = 0.0
var _drag_last_time: float = 0.0
var _drag_last_move_time: float = 0.0  # last move that changed the position
var _move_deltas: Array[float] = []  # last moves (scroll offset units) + their time (s): the release speed
var _move_dts: Array[float] = []
var _velocity: float = 0.0
## a press that a child took (a Button in a row): becomes a drag of the list once it moves past the tap slop
var _pending_press := false
var _moved := false  # the pointer went past the tap slop since the press: the children's taps are cancelled
var _pending_by_touch := false
var _press_pos: Vector2 = Vector2.ZERO  # local
## the press / last pointer in viewport space: a move is measured with the CURRENT transform (ccui handleMoveLogic
## converts both touch locations with convertToNodeSpace), so a list that moves under a still finger (a popup's
## zoom-in) doesn't take it as a drag / fling
var _press_vp: Vector2 = Vector2.ZERO
var _drag_last_vp: Vector2 = Vector2.ZERO
var _drag_by_touch := false  # drag driven by InputEventScreenTouch / Drag (no emulated mouse)

var _bouncing: bool = false
var _inertia_active: bool = false  # an auto scroll (fling or bounce back) runs
var _auto_start: float = 0.0
var _auto_delta: float = 0.0
var _auto_total: float = 0.0
var _auto_time: float = 0.0
var _auto_braking := false
var _auto_brake_start: float = 0.0
var _auto_was_out := false
var _wheel_target: float = 0.0
var _anim_tween: Tween = null
var _relayout_queued: bool = false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP

	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_content)

	# Re-run layout if our viewport size changes (e.g. PaymentLayer's offer
	# panel toggle resizes the list). Without this `_max_scroll` is stale for
	# the old size and the last item gets clipped.
	resized.connect(_relayout)
	set_process(false)  # only while a drag / inertia runs (_startDrag, _endDrag)


func _process(delta: float) -> void:
	# Safety: if drag is active but mouse button no longer pressed (release
	# happened outside our rect), end the drag. Without this the list keeps
	# following the cursor after the user let go.
	if _drag_active and not _drag_by_touch and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_endDrag(Vector2.INF)
	if _inertia_active:
		_processInertia(delta)
	if not _drag_active and not _inertia_active:
		set_process(false)


func _gui_input(event: InputEvent) -> void:
	_handleMouseButton(event)
	_handleMouseMotion(event)
	_handleTouch(event)
	_handleTouchDrag(event)


func _input(event: InputEvent) -> void:
	# Global listener so release/motion outside our rect still updates the drag.
	if not _isOwnPointer(event):
		return
	if not _drag_active:
		_inputPending(event)
		return
	# viewport coordinates here -> local, like _gui_input
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_endDrag(local)
	elif event is InputEventScreenTouch:
		if not event.pressed:
			_endDrag(local)
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		_updateDrag(local)


## ccui.ScrollView intercepts its children's touches: a press on a row's Button goes to the Button (its click / press
## zoom), and once it moves past the tap slop along our axis the list drags and the Button's press is cancelled. _input
## runs before the GUI: a press our _gui_input gets too (a row's background) clears _pending_press in _handlePress.
func _inputPending(event: InputEvent) -> void:
	if not scroll_enabled or not is_visible_in_tree():
		_pending_press = false
		return
	var isPress: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if isPress:
		_pending_press = event.pressed and Rect2(Vector2.ZERO, size).has_point(local)
		if _pending_press:
			_moved = false
			_passThrough(event.position)
			_press_pos = local
			_press_vp = event.position
			_pending_by_touch = event is InputEventScreenTouch
		return
	if not _pending_press or not (event is InputEventMouseMotion or event is InputEventScreenDrag):
		return
	if _pressMoved(local) <= _tapSlop():
		return
	_pending_press = false
	# the press went to one of our Buttons (held down now): a press on something over the list (a popup) left them up.
	# Viewport.gui_get_hovered_control() can't tell: it isn't updated by a press, only by a move without a button held
	var held := _heldButtons()
	if held.is_empty():
		return
	for b in held:
		_cancelPress(b)
	_startDrag(_toLocal(_press_vp))
	_drag_by_touch = _pending_by_touch
	_updateDrag(local)


## ccui.ScrollView takes the moves of any touch-enabled child: a Control that stops the press under the pointer (a row's
## background, a pressable image) lets it on to us too (PASS), set just before the GUI gets the press. Buttons keep
## their own press (_heldButtons), an inner list its own drag.
func _passThrough(vp: Vector2) -> void:
	var stack: Array[Node] = [_content]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		if n is ScrollList and n != self:
			continue
		var own := n is BaseButton or n is Range or n is LineEdit or n is TextEdit  # their own press
		if n is Control and n != _content and not own and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			var c := n as Control
			if Rect2(Vector2.ZERO, c.size).has_point(c.get_global_transform_with_canvas().affine_inverse() * vp):
				c.mouse_filter = Control.MOUSE_FILTER_PASS
		stack.append_array(n.get_children())


## a tap on `node` (GameUtils.initPressableWidget) is cancelled: a list it is in was dragged since the press
static func dragCancels(node: Node) -> bool:
	var n := node.get_parent()
	while n:
		if n is ScrollList and (n as ScrollList)._moved:
			return true
		n = n.get_parent()
	return false


## our Buttons held down (BaseButton.is_pressed = press_attempt for a non-toggle Button); none when an inner list
## drags itself
func _heldButtons() -> Array[BaseButton]:
	var out: Array[BaseButton] = []
	var stack: Array[Node] = [_content]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ScrollList and n != self and (n as ScrollList)._drag_active:
			return []
		if n is BaseButton and not (n as BaseButton).toggle_mode and (n as BaseButton).is_pressed():
			out.append(n)
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		stack.append_array(n.get_children())
	return out


## the Button loses the press: no click on the release, press zoom back (BaseButton.set_disabled clears press_attempt /
## pressing_inside without a signal)
func _cancelPress(b: BaseButton) -> void:
	if b.disabled:
		return
	b.disabled = true
	b.disabled = false
	b.button_up.emit()


# ──────────────────────── Public API ────────────────────────

func add_item(item: Control) -> void:
	_items.append(item)
	_content.add_child(item)
	_setItemMousePass(item)
	_queueRelayout()


func remove_item(item: Control) -> void:
	var idx := _items.find(item)
	if idx >= 0:
		_items.remove_at(idx)
		if is_instance_valid(item):
			item.queue_free()
		# Defer relayout to after queue_free processes
		_queueRelayout()


func clear_items() -> void:
	for item in _items:
		if is_instance_valid(item):
			# Remove from tree synchronously BEFORE queue_free so the next
			# `add_item` doesn't collide with the about-to-be-freed item's
			# name (Godot auto-renames new "itemX" → "itemX@2" while the old
			# instance is still parented, which breaks `get_node_or_null`
			# / `name`-based lookups in callers).
			if item.get_parent() != null:
				item.get_parent().remove_child(item)
			item.queue_free()
	_items.clear()
	_scroll_offset = 0.0
	_applyScroll()


func get_items() -> Array[Control]:
	return _items


func get_item_count() -> int:
	return _items.size()


## Expose the inner scroll content Control. Use sparingly — caller is
## responsible for positioning overlays and not interfering with the layout
## that `_relayout()` performs on items. Useful for progress bars / callouts
## that scroll together with items but aren't list entries themselves.
func get_content() -> Control:
	return _content


func scroll_to_top() -> void:
	_scroll_offset = 0.0
	_applyScroll()


func scroll_to_bottom() -> void:
	_scroll_offset = _max_scroll
	_applyScroll()


## Smoothly scroll by `delta` along the main axis. Used by external arrow
## buttons; clamps to [0, _max_scroll]. During a scroll the step adds to its target (quick taps add up, not
## a step from the mid-way offset).
func scroll_by(delta: float, duration: float = 0.25) -> void:
	var animating := _anim_tween != null and _anim_tween.is_valid()
	scroll_to((_wheel_target if animating else _scroll_offset) + delta, duration)


## Smoothly scroll to absolute offset along the main axis.
func scroll_to(offset: float, duration: float = 0.25) -> void:
	_stopInertia()
	_stopBounce()
	_stopAnim()
	var target := clampf(offset, 0.0, _max_scroll)
	_wheel_target = target
	if duration <= 0.0:
		_scroll_offset = target
		_applyScroll()
		return
	_anim_tween = create_tween()
	_anim_tween.tween_method(_setAnimScroll, _scroll_offset, target, duration)
	_anim_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## True when content overflows the viewport along the main axis.
func has_overflow() -> bool:
	return _max_scroll > 0.0


## a drag, a fling or a bounce back runs
func is_scrolling() -> bool:
	return _drag_active or _inertia_active


# ──────────────────────── Axis Helpers ────────────────────────

func _mainAxis() -> int:
	return 0 if axis == Axis.HORIZONTAL else 1


func _crossAxis() -> int:
	return 1 - _mainAxis()


func _getMain(v: Vector2) -> float:
	return v[_mainAxis()]


# ──────────────────────── Input Handlers ────────────────────────

func _handleMouseButton(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	# Wheel scroll — always on cross axis neutral, scrolls main axis.
	if (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP) and mb.pressed:
		if not scroll_enabled:
			return
		# smooth: the ticks add up to one eased scroll (a jump per tick looked choppy)
		var animating := _anim_tween != null and _anim_tween.is_valid()
		var base: float = _wheel_target if animating else _scroll_offset
		var step := wheel_step * maxf(1.0, mb.factor) * (1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0)
		scroll_to(base + step, 0.15)
		accept_event()
	# Drag start/end
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		_handlePress(mb.pressed, mb.position, false)


func _handleMouseMotion(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion) or not _drag_active:
		return
	_updateDrag(event.position)


func _handleTouch(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch) or not _isOwnPointer(event):
		return
	_handlePress(event.pressed, event.position, true)


func _handleTouchDrag(event: InputEvent) -> void:
	if not (event is InputEventScreenDrag) or not _isOwnPointer(event):
		return
	if not _drag_active:
		return
	_updateDrag(event.position)


## One pointer per tap: with emulate_mouse_from_touch (Godot's default) a finger sends InputEventScreenTouch / Drag AND
## the emulated mouse events, so the touch ones are skipped (else a tap starts the drag twice, mixes two coordinate
## spaces and its click is lost); without the emulation only the first finger (index 0) drives the list.
func _isOwnPointer(event: InputEvent) -> bool:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return not Input.is_emulating_mouse_from_touch() and event.index == 0
	return event is InputEventMouse


## press / release at `local` (our coordinates): drag start / end, a tap (slop, see _tapSlop) clicks the item
func _handlePress(pressed: bool, local: Vector2, byTouch: bool) -> void:
	if pressed:
		_pending_press = false  # we got the press ourselves
		_moved = false
		_press_pos = local
		_press_vp = _toVp(local)
		_startDrag(local)
		_drag_by_touch = byTouch
	else:
		var dp: float = _pressMoved(local)
		_endDrag(local)
		if dp <= _tapSlop():
			_emitItemClicked(local)


## tap slop in our units: tap_threshold design px, at least TAP_SLOP_INCH on the screen (Cocos MOVE_INCH: ~11 design
## px on a 420 dpi 1080 px wide phone, under 10 on a desktop window)
func _tapSlop() -> float:
	var vp := get_viewport()
	var screenScale: float = absf(vp.get_final_transform().get_scale().x) if vp else 1.0
	var slop: float = tap_threshold
	var dpi := DisplayServer.screen_get_dpi()
	if dpi > 0 and screenScale > 0.0:
		slop = maxf(slop, TAP_SLOP_INCH * dpi / screenScale)
	var canvasScale: float = absf(get_global_transform_with_canvas().get_scale()[_mainAxis()])
	return slop / canvasScale if canvasScale > 0.0 else slop


func _toVp(local: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * local


func _toLocal(vp: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * vp


## main-axis distance from the press, both points in the current transform
func _pressMoved(local: Vector2) -> float:
	return absf(_getMain(local) - _getMain(_toLocal(_press_vp)))


# ──────────────────────── Drag Logic ────────────────────────

## `local`: the pointer in our coordinates. _drag_start_pos / _drag_last_pos are the pointer's main-axis position
## summed from the moves (each measured in the transform of its time)
func _startDrag(local: Vector2) -> void:
	# When scroll is disabled, skip drag setup so taps still fire item_clicked
	# (release path in _handleMouseButton/_handleTouch checks dp regardless of
	# _drag_active) but no panning occurs.
	if not scroll_enabled:
		return
	_stopInertia()
	_stopBounce()
	_stopAnim()
	_drag_active = true
	_drag_start_pos = _getMain(local)
	_drag_start_scroll = _scroll_offset
	_drag_last_pos = _drag_start_pos
	_drag_last_vp = _toVp(local)
	_drag_last_time = _now()
	_drag_last_move_time = _drag_last_time
	_move_deltas.clear()
	_move_dts.clear()
	_velocity = 0.0
	set_process(true)


static func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0


## ccui.ScrollView._gatherTouchMove: the last NUMBER_OF_GATHERED_MOVES moves and the time each took
func _gatherMove(pos: float) -> void:
	var now := _now()
	while _move_deltas.size() >= NUMBER_OF_GATHERED_MOVES:
		_move_deltas.remove_at(0)
		_move_dts.remove_at(0)
	_move_deltas.append(_drag_last_pos - pos)
	_move_dts.append(now - _drag_last_time)
	if pos != _drag_last_pos:
		_drag_last_move_time = now
	_drag_last_pos = pos
	_drag_last_time = now


## ccui.ScrollView._calculateTouchMoveVelocity (+ no fling after the finger stayed still)
func _releaseVelocity() -> float:
	if _now() - _drag_last_move_time > STILL_BEFORE_RELEASE:
		return 0.0
	var total := 0.0
	for t in _move_dts:
		total += t
	if total <= 0.0 or total >= TOUCH_TOTAL_TIME_THRESHOLD:
		return 0.0
	var moved := 0.0
	for d in _move_deltas:
		moved += d
	return moved / total


## the pointer's main-axis move since the last one, both points in the current transform
func _moveSinceLast(local: Vector2) -> float:
	return _getMain(local) - _getMain(_toLocal(_drag_last_vp))


func _updateDrag(local: Vector2) -> void:
	if not _moved and _pressMoved(local) > _tapSlop():
		_moved = true
		# a drag the list got directly (a PASS row button: shop packs) cancels the buttons held too, as the pending path
		# does, else the release over the moved row clicked it (a scroll bought the pack)
		for b in _heldButtons():
			_cancelPress(b)
	var pos := _drag_last_pos + _moveSinceLast(local)
	_drag_last_vp = _toVp(local)
	_gatherMove(pos)
	var raw_offset := _drag_start_scroll + (_drag_start_pos - pos)
	_scroll_offset = _applyOverscroll(raw_offset)
	_applyScroll()


## `local` = Vector2.INF: no release position (the mouse button went up outside)
func _endDrag(local: Vector2) -> void:
	if not _drag_active:
		return
	if local != Vector2.INF and absf(_moveSinceLast(local)) > 0.001:
		_updateDrag(local)
	_drag_active = false
	_wheel_target = _scroll_offset
	_velocity = _releaseVelocity()

	# Check if overscrolled → bounce back
	if _scroll_offset < 0.0 or _scroll_offset > _max_scroll:
		_startBounce()
		return

	# Inertia
	if absf(_velocity) > inertia_min_velocity:
		_startAutoScroll(_velocity * INERTIA_MOVEMENT_FACTOR, sqrt(sqrt(absf(_velocity) / 5.0)))
		_inertia_active = true
		set_process(true)


# ──────────────────────── Overscroll ────────────────────────

func _applyOverscroll(raw: float) -> float:
	if raw < 0.0:
		# Overscroll top: apply resistance
		return -max_overscroll * (1.0 - exp(raw / (max_overscroll * overscroll_resistance)))
	elif raw > _max_scroll:
		var over := raw - _max_scroll
		return _max_scroll + max_overscroll * (1.0 - exp(-over / (max_overscroll * overscroll_resistance)))
	return raw


# ──────────────────────── Bounce ────────────────────────

func _startBounce() -> void:
	_bouncing = true
	_startAutoScroll(clampf(_scroll_offset, 0.0, _max_scroll) - _scroll_offset, bounce_duration)
	_inertia_active = true
	set_process(true)


## a press stops the bounce back (Cocos handlePressLogic stops the auto scroll)
func _stopBounce() -> void:
	if _bouncing:
		_bouncing = false
		_inertia_active = false


# ──────────────────────── Animated scroll (arrow buttons) ────────────────────────

func _setAnimScroll(value: float) -> void:
	_scroll_offset = value
	_applyScroll()


func _stopAnim() -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = null


# ──────────────────────── Inertia ────────────────────────

func _outOfBoundary(offset: float) -> float:
	if offset < 0.0:
		return -offset
	if offset > _max_scroll:
		return _max_scroll - offset
	return 0.0


## ccui.ScrollView._startAutoScroll (attenuated): moves `delta` in `total` s
func _startAutoScroll(delta: float, total: float) -> void:
	_auto_start = _scroll_offset
	_auto_delta = delta
	_auto_total = maxf(total, 0.01)
	_auto_time = 0.0
	_auto_braking = false
	_auto_brake_start = 0.0
	_auto_was_out = false
	var outNow := _outOfBoundary(_scroll_offset)
	if outNow != 0.0:
		_auto_was_out = true
		# the destination is out on the same side too: brake from the start
		if outNow * _outOfBoundary(_scroll_offset + delta) > 0.0:
			_auto_braking = true
			_auto_brake_start = _scroll_offset


## ccui.ScrollView._processAutoScrolling (bounce enabled)
func _processInertia(delta: float) -> void:
	if not _auto_braking:
		if _outOfBoundary(_scroll_offset) != 0.0:
			if not _auto_was_out:  # it just went out of the boundary
				_auto_was_out = true
				_auto_braking = true
				_auto_brake_start = _scroll_offset
		else:
			_auto_was_out = false
	var factor := OUT_OF_BOUNDARY_BRAKING_FACTOR if _auto_braking else 1.0
	_auto_time += delta / factor
	var t := minf(1.0, _auto_time / _auto_total)
	t -= 1.0
	t = t * t * t * t * t + 1.0
	var offset := _auto_start + _auto_delta * t
	if _auto_braking:
		offset = _auto_brake_start + (offset - _auto_brake_start) * factor
	_scroll_offset = offset
	_applyScroll()
	if absf(t - 1.0) <= 0.0001:
		_inertia_active = false
		if _bouncing:
			_bouncing = false
		elif _outOfBoundary(_scroll_offset) != 0.0:
			_startBounce()  # the fling ended past an edge


func _stopInertia() -> void:
	_inertia_active = false
	_bouncing = false
	_velocity = 0.0


# ──────────────────────── Layout ────────────────────────

## one deferred relayout for all the items added / removed this frame (one per add_item made filling a list of n rows
## cost n relayouts of n rows)
func _queueRelayout() -> void:
	if _relayout_queued:
		return
	_relayout_queued = true
	_deferredRelayout.call_deferred()


func _deferredRelayout() -> void:
	_relayout_queued = false
	_relayout()


func _relayout() -> void:
	var main_axis: int = _mainAxis()
	var cross_axis: int = _crossAxis()

	# Cross-axis available length: use our own size, fallback to parent.
	var cross_length: float = size[cross_axis]
	if cross_length <= 0 and get_parent() is Control:
		cross_length = (get_parent() as Control).size[cross_axis]

	var main_offset: float = 0.0
	for item in _items:
		if is_instance_valid(item) and item.visible:
			var item_cross: float = item.size[cross_axis]
			var cross_offset: float = 0.0
			match item_align:
				ItemAlign.CENTER:
					cross_offset = (cross_length - item_cross) * 0.5
				ItemAlign.RIGHT:
					cross_offset = cross_length - item_cross
			var pos := Vector2.ZERO
			pos[main_axis] = main_offset
			pos[cross_axis] = cross_offset
			item.position = pos
			main_offset += item.size[main_axis] + separation

	var content_main: float = main_offset - separation if main_offset > 0 else 0.0
	var content_size := Vector2.ZERO
	content_size[main_axis] = content_main
	content_size[cross_axis] = cross_length
	_content.size = content_size

	_max_scroll = maxf(0.0, content_main - size[main_axis])
	if not is_scrolling():
		_scroll_offset = clampf(_scroll_offset, 0.0, _max_scroll)
	_applyScroll()


func _applyScroll() -> void:
	if _content == null:
		return
	var pos := _content.position
	pos[_mainAxis()] = -_scroll_offset
	_content.position = pos


## Find item whose rect contains `local_pos` (our coordinates) and emit `item_clicked`.
func _emitItemClicked(local_pos: Vector2) -> void:
	var p := local_pos - _content.position
	for item in _items:
		if not is_instance_valid(item) or not item.visible:
			continue
		var rect := Rect2(item.position, item.size)
		if rect.has_point(p):
			item_clicked.emit(item)
			return


## Walk the item tree and set non-Button Controls to PASS so:
##   1. Drag events bubble up to ScrollList's _gui_input (enables scrolling
##      even when the pointer lands on item content).
##   2. Custom `gui_input` handlers on Controls still fire — PASS lets the
##      Control receive events and also propagate to parent.
## Buttons keep their own filter so `pressed` signals work natively; drag
## events still bubble because Buttons don't stop them by default in PASS
## mode (handled internally by BaseButton).
## IGNORE Controls stay IGNORE (a Cocos node that is not touch enabled): the press goes through them to the node
## below and bubbles to the list anyway, while a PASS overlay drawn over a button (the Event16 row's eternal frame
## over its exchange button) took the press and the button never got it.
func _setItemMousePass(item: Control) -> void:
	var stack: Array[Node] = [item]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and not (n is BaseButton) and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		stack.append_array(n.get_children())
