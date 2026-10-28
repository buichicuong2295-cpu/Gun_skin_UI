## TouchRouter (root node, see DebugOverlay._addTouchRouter) — the 2nd, 3rd... finger presses the UI like the first one (Cocos dispatches every touch to
## the widgets). Godot emulates the mouse from the first finger only (input_devices/pointing/emulate_mouse_from_touch):
## the other fingers come as InputEventScreenTouch, which BaseButton ignores and which the gui_input handlers here
## (they read InputEventMouseButton) skip. So holding the room to fire with one finger, a tap on the quest icon with
## another did nothing. Here such a touch finds the Control under it as the GUI picks the mouse's (tree order, top
## first, clip_contents, mouse_filter) and gets a left InputEventMouseButton in its local space (gui_input /
## _gui_input; a BaseButton: button_down / pressed / toggled / button_up), the release goes to the Control the press
## went to. The emulated mouse of the first finger is left alone (a fake mouse event would go to the Control the
## held finger focuses). A touch over no Control passes on (unhandled).
## DebugOverlay adds it as the root's first child: _input runs from the last node to the first, so the scene and
## DebugOverlay (touch count, 3-finger toggle) see the touch before it is taken here.
extends Node

var _focus: Dictionary[int, Control] = {}  # touch index -> the Control its press went to


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch) or not Input.is_emulating_mouse_from_touch():
		return
	var st := event as InputEventScreenTouch
	if st.index == 0:
		return
	if st.pressed:
		var target := findControlAt(st.position)
		if target == null:
			return
		var receiver := _receiverOf(target)
		if receiver == null:
			return
		_focus[st.index] = receiver
		_send(receiver, st.position, true)
		get_viewport().set_input_as_handled()
	elif _focus.has(st.index):
		var receiver: Control = _focus[st.index]
		_focus.erase(st.index)
		if is_instance_valid(receiver):
			_send(receiver, st.position, false)
		get_viewport().set_input_as_handled()


## the top Control under pos (viewport coordinates) that takes the mouse, null if none
func findControlAt(pos: Vector2) -> Control:
	var roots: Array = []
	_collectRoots(get_tree().root, roots)
	# a higher canvas layer first, then the later in the tree
	roots.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] > b[1])
	for r in roots:
		var c := _findIn(r[2], pos)
		if c:
			return c
	return null


## [canvas layer, tree order, Control] of each Control whose parent is not a Control (or top_level)
func _collectRoots(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is Window:
			continue
		if child is Control:
			var c := child as Control
			if c.is_visible_in_tree():
				var layer := c.get_canvas_layer_node()
				out.append([layer.layer if layer else 0, out.size(), c])
			_collectTopLevel(c, out)
		elif (child is CanvasItem and not (child as CanvasItem).visible) \
				or (child is CanvasLayer and not (child as CanvasLayer).visible):
			continue
		else:
			_collectRoots(child, out)


## the Controls under a Control that are their own roots: top_level ones and those below a non-Control child
func _collectTopLevel(control: Control, out: Array) -> void:
	for child in control.get_children():
		if child is Control:
			if (child as Control).top_level and (child as Control).is_visible_in_tree():
				var layer := (child as Control).get_canvas_layer_node()
				out.append([layer.layer if layer else 0, out.size(), child])
			_collectTopLevel(child, out)
		elif not (child is Window):
			_collectRoots(child, out)


func _findIn(c: Control, pos: Vector2) -> Control:
	if not c.visible:
		return null
	var local := c.get_global_transform_with_canvas().affine_inverse() * pos
	var inside := Rect2(Vector2.ZERO, c.size).has_point(local)
	if c.clip_contents and not inside:
		return null
	for i in range(c.get_child_count() - 1, -1, -1):
		var child := c.get_child(i) as Control
		if child == null or child.top_level:
			continue
		var found := _findIn(child, pos)
		if found:
			return found
	if inside and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return c
	return null


## the Control that handles the press: the target or, through MOUSE_FILTER_PASS, the first parent with a handler
func _receiverOf(target: Control) -> Control:
	var c := target
	while c:
		if c is BaseButton or c.gui_input.get_connections().size() > 0 or _hasScriptGuiInput(c):
			return c
		if c.mouse_filter == Control.MOUSE_FILTER_STOP:
			return null
		c = c.get_parent() as Control
	return null


static func _hasScriptGuiInput(c: Control) -> bool:
	var s := c.get_script() as Script
	while s:
		for m in s.get_script_method_list():
			if m["name"] == "_gui_input":
				return true
		s = s.get_base_script()
	return false


func _send(c: Control, pos: Vector2, pressed: bool) -> void:
	var local := c.get_global_transform_with_canvas().affine_inverse() * pos
	if c is BaseButton:
		_pressButton(c as BaseButton, pressed, Rect2(Vector2.ZERO, c.size).has_point(local))
		return
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = local
	e.global_position = pos
	if _hasScriptGuiInput(c):
		c.call("_gui_input", e)
	c.gui_input.emit(e)


## BaseButton's own handling of a left click (ACTION_MODE_BUTTON_RELEASE: fires on a release inside)
static func _pressButton(b: BaseButton, pressed: bool, inside: bool) -> void:
	if b.disabled:
		return
	var onPress := b.action_mode == BaseButton.ACTION_MODE_BUTTON_PRESS
	if pressed:
		b.button_down.emit()
		if onPress:
			_fire(b)
		return
	b.button_up.emit()
	if inside and not onPress:
		_fire(b)


static func _fire(b: BaseButton) -> void:
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed  # emits toggled
	b.pressed.emit()
