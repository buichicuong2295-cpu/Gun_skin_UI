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
## Bounce back duration in seconds
@export var bounce_duration: float = 0.3
## Minimum velocity to trigger inertia (px/s)
@export var inertia_min_velocity: float = 50.0
## Inertia friction (deceleration per second, multiplied by velocity)
@export var inertia_friction: float = 5.0
## Max main-axis movement (px) to still count as a tap rather than a drag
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
var _velocity: float = 0.0
var _press_global_pos: Vector2 = Vector2.ZERO

var _bouncing: bool = false
var _inertia_active: bool = false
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
	if _drag_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_endDrag(_drag_last_pos)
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
	if not _drag_active:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_endDrag(_getMain(mb.global_position))
	elif event is InputEventMouseMotion:
		_updateDrag(_getMain(event.global_position))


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
## buttons; clamps to [0, _max_scroll].
func scroll_by(delta: float, duration: float = 0.25) -> void:
	scroll_to(_scroll_offset + delta, duration)


## Smoothly scroll to absolute offset along the main axis.
func scroll_to(offset: float, duration: float = 0.25) -> void:
	_stopInertia()
	_stopBounce()
	_stopAnim()
	var target := clampf(offset, 0.0, _max_scroll)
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
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
		if not scroll_enabled:
			return
		_stopInertia()
		_scroll_offset = clampf(_scroll_offset + wheel_step, 0.0, _max_scroll)
		_applyScroll()
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
		if not scroll_enabled:
			return
		_stopInertia()
		_scroll_offset = clampf(_scroll_offset - wheel_step, 0.0, _max_scroll)
		_applyScroll()
		accept_event()
	# Drag start/end
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press_global_pos = mb.global_position
			_startDrag(_getMain(mb.global_position))
		else:
			var dp: float = absf(_getMain(mb.global_position) - _getMain(_press_global_pos))
			_endDrag(_getMain(mb.global_position))
			if dp <= tap_threshold:
				_emitItemClicked(mb.global_position)


func _handleMouseMotion(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion) or not _drag_active:
		return
	_updateDrag(_getMain(event.global_position))


func _handleTouch(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch):
		return
	var st := event as InputEventScreenTouch
	if st.pressed:
		_press_global_pos = st.position
		_startDrag(_getMain(st.position))
	else:
		var dp: float = absf(_getMain(st.position) - _getMain(_press_global_pos))
		_endDrag(_getMain(st.position))
		if dp <= tap_threshold:
			_emitItemClicked(st.position)


func _handleTouchDrag(event: InputEvent) -> void:
	if not (event is InputEventScreenDrag):
		return
	if not _drag_active:
		return
	_updateDrag(_getMain(event.position))


# ──────────────────────── Drag Logic ────────────────────────

func _startDrag(pos: float) -> void:
	# When scroll is disabled, skip drag setup so taps still fire item_clicked
	# (release path in _handleMouseButton/_handleTouch checks dp regardless of
	# _drag_active) but no panning occurs.
	if not scroll_enabled:
		return
	_stopInertia()
	_stopBounce()
	_stopAnim()
	_drag_active = true
	_drag_start_pos = pos
	_drag_start_scroll = _scroll_offset
	_drag_last_pos = pos
	_drag_last_time = Time.get_ticks_msec() / 1000.0
	_velocity = 0.0
	set_process(true)


func _updateDrag(pos: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var dt := now - _drag_last_time
	if dt > 0:
		_velocity = (_drag_last_pos - pos) / dt
	_drag_last_pos = pos
	_drag_last_time = now

	var raw_offset := _drag_start_scroll + (_drag_start_pos - pos)
	_scroll_offset = _applyOverscroll(raw_offset)
	_applyScroll()


func _endDrag(_pos: float) -> void:
	if not _drag_active:
		return
	_drag_active = false

	# Check if overscrolled → bounce back
	if _scroll_offset < 0.0 or _scroll_offset > _max_scroll:
		_startBounce()
		return

	# Inertia
	if absf(_velocity) > inertia_min_velocity:
		_inertia_active = true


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
	_inertia_active = false
	var target := clampf(_scroll_offset, 0.0, _max_scroll)
	var tween := create_tween()
	tween.tween_method(_setBounceScroll, _scroll_offset, target, bounce_duration)
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(func(): _bouncing = false)


func _setBounceScroll(value: float) -> void:
	_scroll_offset = value
	_applyScroll()


func _stopBounce() -> void:
	if _bouncing:
		_bouncing = false


# ──────────────────────── Animated scroll (arrow buttons) ────────────────────────

func _setAnimScroll(value: float) -> void:
	_scroll_offset = value
	_applyScroll()


func _stopAnim() -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = null


# ──────────────────────── Inertia ────────────────────────

func _processInertia(delta: float) -> void:
	_scroll_offset += _velocity * delta
	_velocity *= exp(-inertia_friction * delta)

	# Hit bounds → bounce
	if _scroll_offset < 0.0 or _scroll_offset > _max_scroll:
		_scroll_offset = clampf(_scroll_offset, -max_overscroll * 0.3, _max_scroll + max_overscroll * 0.3)
		_stopInertia()
		_startBounce()
		return

	if absf(_velocity) < 10.0:
		_stopInertia()

	_applyScroll()


func _stopInertia() -> void:
	_inertia_active = false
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
	_scroll_offset = clampf(_scroll_offset, 0.0, _max_scroll)
	_applyScroll()


func _applyScroll() -> void:
	if _content == null:
		return
	var pos := _content.position
	pos[_mainAxis()] = -_scroll_offset
	_content.position = pos


## Find item whose rect contains `global_pos` and emit `item_clicked`.
func _emitItemClicked(global_pos: Vector2) -> void:
	for item in _items:
		if not is_instance_valid(item) or not item.visible:
			continue
		var rect := Rect2(item.global_position, item.size)
		if rect.has_point(global_pos):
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
func _setItemMousePass(item: Control) -> void:
	var stack: Array[Node] = [item]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and not (n is BaseButton):
			(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		stack.append_array(n.get_children())
