## TapProbe — taps every visible touchable control of a screen with the real mouse (press + release at its centre)
## and reports the ones that did nothing. A test calls it on its main view when the env TAP_PROBE=1 and returns after
## (the taps change the state the next steps expect):
##     const TapProbe = preload("res://tests/tools/tap_probe.gd")
##     if TapProbe.enabled():
##         await TapProbe.run(self, popup, "event31")
##         return _fail
## A tap "did something" when it requested a packet (Net.packet_requested), added / removed nodes, or changed what is
## visible / the texts on screen. Popups it opened (new children of the root / current scene) are freed after each tap.
## Close / back buttons go last; payment / link buttons are skipped (they may open the browser).
## A tap that takes the view away (close, a shop / another screen) ends the run with "TAP <label> LEFT <path>": run the
## test again with env TAP_PROBE_DONE=<path>,<path>... (the controls already tapped) to go on with the next ones.
## Output: "TAP <label> <path> <ok|NONE|COVERED by X|...>" per control, "TAPS <label> ..." summary.

extends RefCounted

const LAST := ["close", "exit", "back", "quit"]
const SKIP := ["pay", "atm", "iap", "purchase", "fanpage", "share", "link"]
const WAIT := 0.6


static func enabled() -> bool:
	return OS.get_environment("TAP_PROBE") == "1"


static func _isLast(c: Control) -> bool:
	var nm := String(c.name).to_lower()
	return LAST.any(func(k): return nm.contains(k))


static func _isSkipped(c: Control) -> bool:
	var nm := String(c.name).to_lower()
	return SKIP.any(func(k): return nm.contains(k))


static func _touchable(c: Control, view: Rect2) -> bool:
	if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return false
	if not (c is BaseButton or c.gui_input.get_connections().size() > 0):
		return false
	if c is BaseButton and (c as BaseButton).disabled:
		return false
	var r := c.get_global_rect()
	if r.size.x < 8 or r.size.y < 8 or not view.has_point(r.get_center()):
		return false
	# its centre clipped away by a list / clipping parent (a row scrolled out of the list)
	var p := c.get_parent()
	while p:
		if p is Control and (p as Control).clip_contents and not (p as Control).get_global_rect().has_point(r.get_center()):
			return false
		p = p.get_parent()
	# full-screen blockers / swallow layers
	return r.get_area() < view.get_area() * 0.6


static func collect(root: Node, view: Rect2) -> Array[Control]:
	var out: Array[Control] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		if n is Control and _touchable(n, view):
			out.append(n)
		for ch in n.get_children(true):  # ScrollList keeps its content as an internal child
			stack.append(ch)
	var first := out.filter(func(c): return not _isLast(c))
	var last := out.filter(func(c): return _isLast(c))
	var res: Array[Control] = []
	res.assign(first + last)
	return res


## what is on screen: the visible canvas items and the texts / textures they show
static func _signature(tree: SceneTree) -> int:
	var h := 0
	var stack: Array[Node] = [tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem:
			if not (n as CanvasItem).visible:
				continue
			h = hash([h, n.get_instance_id()])
			if n is Label:
				h = hash([h, (n as Label).text])
			elif n is RichTextLabel:
				h = hash([h, (n as RichTextLabel).text])
			elif n is TextureRect:
				h = hash([h, (n as TextureRect).texture])
			elif n is Sprite2D:
				h = hash([h, (n as Sprite2D).texture])
		for ch in n.get_children():
			stack.append(ch)
	return h


static func _mouse(tree: SceneTree, p: Vector2, pressed: int) -> void:
	var at := tree.root.get_final_transform() * p
	var e: InputEvent
	if pressed < 0:
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		e = m
	else:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = pressed == 1
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed == 1 else 0
		b.position = at
		b.global_position = at
		e = b
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await tree.process_frame


## where popups go: the root, the current scene (PopupManager) and the view itself (its sub popups)
static func _tops(tree: SceneTree, view) -> Array:
	var out := tree.root.get_children()
	if tree.current_scene and tree.current_scene != tree.root:
		out += tree.current_scene.get_children()
	if is_instance_valid(view):
		out += view.get_children()
	return out


## a tutorial the view opens by itself (first time, maybe a moment later) covers it: closed before each tap
static func _closeTutorials(tree: SceneTree, root: Node, label: String) -> void:
	var closed := false
	for t in root.find_children("tutorial*", "", true, false):
		if t is CanvasItem and (t as CanvasItem).visible and not t.is_queued_for_deletion():
			print("TAP ", label, " (closed the auto tutorial ", root.get_path_to(t), ")")
			t.queue_free()
			closed = true
	if closed:
		await tree.process_frame


## taps the controls of `root`; returns the number that did nothing (reported, not counted as failures by callers)
static func run(host: Node, root: Node, label: String) -> int:
	var tree := host.get_tree()
	var view := host.get_viewport().get_visible_rect()
	var net := tree.root.get_node("/root/Net")
	var sent: Array = []
	var onSent := func(id: int): sent.append(id)
	net.packet_requested.connect(onSent)
	await _closeTutorials(tree, root, label)
	var controls := collect(root, view)
	var done := OS.get_environment("TAP_PROBE_DONE").split(",", false)
	var stable: Array = _tops(tree, root)
	var nNone := 0
	var nCovered := 0
	var nTapped := 0
	print("TAPS ", label, " start: ", controls.size(), " controls")
	for c in controls:
		if not is_instance_valid(root) or not root.is_inside_tree():
			print("TAP ", label, " (stopped: the view left the tree)")
			break
		if not is_instance_valid(c) or not _touchable(c, view):
			continue
		var path := str(root.get_path_to(c))
		if done.has(path):
			continue
		if _isSkipped(c):
			print("TAP ", label, " ", path, " skipped")
			continue
		await _closeTutorials(tree, root, label)
		var at := c.get_global_rect().get_center()
		await _mouse(tree, at, -1)
		var hov := host.get_viewport().gui_get_hovered_control()
		if hov != c and not (hov != null and c.is_ancestor_of(hov)):
			nCovered += 1
			print("TAP ", label, " ", path, " COVERED by ", root.get_path_to(hov) if hov and root.is_ancestor_of(hov) else (hov.get_path() if hov else "nothing"))
			continue
		sent.clear()
		var nodes := tree.get_node_count()
		var sig := _signature(tree)
		await _mouse(tree, at, 1)
		await tree.create_timer(0.2).timeout
		# a hold reaction (a hint shown while pressed, gone on release)
		var onHold := tree.get_node_count() != nodes
		await _mouse(tree, at, 0)
		await tree.create_timer(WAIT).timeout
		nTapped += 1
		var what: Array = []
		if not sent.is_empty():
			what.append("packet " + ",".join(sent.map(func(id): return PacketId.getMessageName(id))))
		var added := _tops(tree, root).filter(func(n): return not stable.has(n))
		if not added.is_empty():
			what.append("opened " + ",".join(added.map(func(n): return str(n.name))))
		if onHold:
			what.append("on hold")
		if tree.get_node_count() != nodes:
			what.append("nodes %+d" % (tree.get_node_count() - nodes))
		if what.is_empty() and _signature(tree) != sig:
			what.append("view changed")
		if not is_instance_valid(root) or not root.is_inside_tree():
			print("TAP ", label, " ", path, " ok: ", "; ".join(what))
			print("TAP ", label, " LEFT ", path)
			break
		if what.is_empty():
			nNone += 1
			print("TAP ", label, " ", path, " NONE")
		else:
			print("TAP ", label, " ", path, " ok: ", "; ".join(what))
		for n in added:
			if is_instance_valid(n) and n != root and not n.is_ancestor_of(root):
				n.queue_free()
		if not added.is_empty():
			await tree.process_frame
	net.packet_requested.disconnect(onSent)
	print("TAPS ", label, " done: ", nTapped, " tapped, ", nNone, " no reaction, ", nCovered, " covered")
	return nNone + nCovered
