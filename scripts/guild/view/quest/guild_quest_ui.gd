## GuildQuestUi — shared helpers of the guild quest / contribute / shop views (no JS counterpart):
## - setContainer (UIUtils.setContainer), alignCenterNodes (UIUtils.alignCenterNodes, Cocos texts take their text
##   width), flexRow (FlexBox row layout), Countdown (ck.CountdownTimer), globalClass (a view of another group by
##   its class name, null while it is not ported).
class_name GuildQuestUi
extends RefCounted

## UIUtils.setContainer(widget, container): the widget takes the container's size and anchor point (pivot);
## the container sits at the widget's origin
static func setContainer(w: Control, container: Control) -> void:
	var sz := container.size
	var pivot := container.pivot_offset
	var root := (w as BaseNode).getRootNode() if w is BaseNode else null
	var offset := container.position
	if root and root != container:
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = -offset
	w.size = sz
	w.custom_minimum_size = sz
	w.pivot_offset = pivot


## a bar's width (node.width = w, left edge kept): a stretched layout node is pinned to its left anchor first
static func setBarWidth(n: Control, w: float) -> void:
	if n.anchor_right != n.anchor_left:
		n.set_anchor(SIDE_RIGHT, n.anchor_left)
	n.size.x = maxf(w, 0)


## the width a Cocos node takes (size * scale); a Cocos text sizes itself to its string
static func cocosWidth(n: Control) -> float:
	return n.size.x * n.scale.x


## a single-line label shrunk / grown to its text (anchor point kept), like a Cocos Text
static func fitLabelToText(label: Label) -> void:
	if not is_instance_valid(label):
		return
	var s := Utility._settings(label)
	var font: Font = s.font if s.font else label.get_theme_font(&"font")
	var w := maxf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x + s.outline_size * 2, 1)
	var oldW := label.offset_right - label.offset_left
	var ratio := label.pivot_offset.x / oldW if oldW > 0 else 0.5
	var ax := label.offset_left + label.pivot_offset.x  # the anchor point, relative to the left anchor
	label.offset_left = ax - ratio * w
	label.offset_right = label.offset_left + w + (label.anchor_left - label.anchor_right) * _parentWidth(label)
	label.pivot_offset.x = ratio * w


static func _parentWidth(n: Control) -> float:
	var p := n.get_parent() as Control
	return p.size.x if p else 0.0


## the node's left edge at x (parent space) through its offsets: right even before the anchors are applied (a node
## built outside the tree)
static func _setLeft(n: Control, x: float) -> void:
	var pw := _parentWidth(n)
	var w := _nodeWidth(n)
	n.offset_left = x - n.anchor_left * pw
	n.offset_right = x + w - n.anchor_right * pw


## UIUtils.alignCenterNodes(nodes, margin): visible nodes side by side, centred in their parent
static func alignCenterNodes(nodes: Array, margin: float = 0, parent: Control = null) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	if nodes.is_empty():
		return
	for n in nodes:
		if n is Label:
			fitLabelToText(n)
	if parent == null:
		parent = nodes[0].get_parent()
	if parent == null:
		return
	var width := margin * (nodes.size() - 1)
	for n in nodes:
		width += _nodeWidth(n) * n.scale.x
	var x := parent.size.x * 0.5 - width * 0.5
	for n in nodes:
		var c := n as Control
		var w := _nodeWidth(c)
		# a scaled node is drawn around its pivot: its visual left = left + pivot * (1 - scale)
		_setLeft(c, x - c.pivot_offset.x * (1 - c.scale.x))
		x += w * c.scale.x + margin


static func _nodeWidth(n: Control) -> float:
	return n.offset_right - n.offset_left if n.anchor_left == n.anchor_right else n.size.x


## FlexBox (direction row, align-items center): children laid out by their size, justify "flex-start" / "center" /
## "flex-end", `gap` between them
static func flexRow(box: Control, nodes: Array, justify: String = "flex-start", gap: float = 0) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	var total := gap * maxi(nodes.size() - 1, 0)
	for n in nodes:
		total += cocosWidth(n)
	var x := 0.0
	match justify:
		"center":
			x = (box.size.x - total) * 0.5
		"flex-end":
			x = box.size.x - total
	for n in nodes:
		var c := n as Control
		c.position = Vector2(x, (box.size.y - c.size.y * c.scale.y) * 0.5) + c.pivot_offset * (c.scale - Vector2.ONE)
		x += cocosWidth(c) + gap


## FlexBox (direction column): children top to bottom by their size, justify "flex-start" / "center" / "flex-end",
## align-items "flex-start" (left) / "center" / "flex-end" (right), `gap` between them
static func flexColumn(box: Control, nodes: Array, justify: String = "flex-start", align: String = "flex-start",
		gap: float = 0) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	var total := gap * maxi(nodes.size() - 1, 0)
	for n in nodes:
		total += n.size.y * n.scale.y
	var y := 0.0
	match justify:
		"center":
			y = (box.size.y - total) * 0.5
		"flex-end":
			y = box.size.y - total
	for n in nodes:
		var c := n as Control
		var w := cocosWidth(c)
		var x := 0.0
		match align:
			"center":
				x = (box.size.x - w) * 0.5
			"flex-end":
				x = box.size.x - w
		c.position = Vector2(x, y) + c.pivot_offset * (c.scale - Vector2.ONE)
		y += c.size.y * c.scale.y + gap


## UIUtils.initPressableWidget for widgets inside a ScrollList: the press passes on to the list (drag), scale 0.9
## while held, the callback on a release inside the widget that did not drag (moved < 10 px)
static func initPressableInList(widget: Control, onPressed: Callable) -> void:
	if not is_instance_valid(widget):
		return
	widget.mouse_filter = Control.MOUSE_FILTER_PASS
	var base := widget.scale
	var start := [Vector2.ZERO]
	widget.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			return
		widget.pivot_offset = widget.size * 0.5
		if e.pressed:
			start[0] = e.global_position
			widget.scale = base * 0.9
			Sound.playSoundEffect(SoundEffects.button_click)
		else:
			widget.scale = base
			if Rect2(Vector2.ZERO, widget.size).has_point(e.position) and e.global_position.distance_to(start[0]) < 10:
				onPressed.call())


## a view of another guild group by its class name (null while it is not ported: no global class yet)
static func globalClass(className: String) -> GDScript:
	for c in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == className:
			return load(String(c.get("path", ""))) as GDScript
	return null


static func runningScene() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null


## ck.CountdownTimer: a label counting down to an expire time (seconds), refreshed every 0.5 s when less than a day
## is left; `onTick(secondsLeft)` / `onExpired()` callbacks (the JS overrides of _setTimeString / onTimeExpired)
class Countdown extends RefCounted:
	var _owner: Node = null
	var txtTimeLeft: Control = null
	var imgTimeLeft: Control = null
	var _expireTime := 0.0
	var timeStringFormat := "%s"
	var formatFunc: Callable = Callable()
	var onTick: Callable = Callable()
	var onExpired: Callable = Callable()
	var _timer: Timer = null

	func _init(owner: Node, txt: Control = null, img: Control = null) -> void:
		_owner = owner
		txtTimeLeft = txt
		imgTimeLeft = img
		_timer = Timer.new()
		_timer.wait_time = 0.5
		_timer.timeout.connect(_updateTime)
		if is_instance_valid(owner):
			owner.add_child(_timer)

	func _getTimeStr(seconds: float) -> String:
		var s: String = formatFunc.call(seconds) if formatFunc.is_valid() else TimeUtil.formatCountdownTime(seconds)
		return timeStringFormat % s if timeStringFormat != "" else s

	func _setTimeString(seconds: float) -> void:
		if is_instance_valid(txtTimeLeft):
			if txtTimeLeft is Label:
				(txtTimeLeft as Label).text = _getTimeStr(seconds)
			elif txtTimeLeft.has_method(&"setString"):
				txtTimeLeft.call(&"setString", _getTimeStr(seconds))
		if onTick.is_valid():
			onTick.call(seconds)

	func _updateTime() -> void:
		var timeLeft := _expireTime - TimeUtil.now()
		if _expireTime < 0 or timeLeft <= 0:
			stopUpdateTime()
			onTimeExpired()
		else:
			_setTimeString(timeLeft)

	func _startUpdateTime() -> void:
		if not is_instance_valid(_timer):
			return
		if _timer.get_parent() == null and is_instance_valid(_owner):
			_owner.add_child(_timer)
		if _timer.is_inside_tree():
			_timer.start()
		else:
			_timer.autostart = true

	func stopUpdateTime() -> void:
		if is_instance_valid(_timer):
			_timer.stop()
			_timer.autostart = false

	func onTimeExpired() -> void:
		stopUpdateTime()
		setTimeLeftVisible(false)
		if onExpired.is_valid():
			onExpired.call()

	func setExpireTime(seconds: float) -> void:
		_expireTime = seconds
		if _expireTime <= 0:
			onTimeExpired()
			return
		var timeLeft := _expireTime - TimeUtil.now()
		if timeLeft <= 0:
			onTimeExpired()
			return
		setTimeLeftVisible(true)
		_setTimeString(timeLeft)
		if timeLeft < 86400:
			_startUpdateTime()

	func setTimeLeftVisible(v: bool) -> void:
		if is_instance_valid(txtTimeLeft):
			txtTimeLeft.visible = v
		if is_instance_valid(imgTimeLeft):
			imgTimeLeft.visible = v

	func isExpired() -> bool:
		return _expireTime <= TimeUtil.now()
