## EndlessBossUi — the client helpers the EndlessBoss views use that have no GD port yet (no JS counterpart as such):
## ActionUtils.showTooltip / hideTooltip / scaleIn / scaleOut, AnimationUtils.updateTextAmount / moveUpDownForever,
## ck.CountdownTimer (inner class Countdown), ck.TabSelectorItem (inner class TabItem), own-node lookup for layouts
## with nested ccs instances.
class_name EndlessBossUi
extends RefCounted


## BaseNode._collect walks the nested ccs instances and the deeper node wins a shared name: the layout's own wins
## (a JS ccs class only sees its own nodes)
static func preferOwnNodes(w: BaseNode) -> void:
	var root := w.getRootNode()
	if not root:
		return
	# the layout's own nodes are owned by its root; a nested instance's nodes are owned by that instance
	# (runtime replacements, HtmlText of a converted label, have no owner: theirs is their parent's)
	var owned := {}
	var mine := {root: true}
	var stack: Array = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for c in cur.get_children():
			if c.owner == root or (c.owner == null and mine.has(cur)):
				mine[c] = true
				var nm := String(c.name)
				if not owned.has(nm):
					owned[nm] = c
			stack.append(c)
	for nm in owned:
		if w._nodes.has(nm):
			w._nodes[nm] = owned[nm]


static func _killTween(node: Node, key: StringName) -> void:
	if node.has_meta(key):
		var t: Tween = node.get_meta(key)
		if t and t.is_valid():
			t.kill()
		node.remove_meta(key)


## ActionUtils.scaleIn: 0 -> scale + d -> scale
static func scaleIn(node: CanvasItem, duration: float = 0.2, delay: float = 0, dscale: float = 0.2, callback: Callable = Callable()) -> void:
	if not is_instance_valid(node):
		return
	var s: float = node.scale.x
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5 if (node as Control).pivot_offset == Vector2.ZERO else (node as Control).pivot_offset
	_killTween(node, &"_ebScaleTween")
	node.scale = Vector2.ZERO
	var t := node.create_tween()
	node.set_meta(&"_ebScaleTween", t)
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE * (s + dscale), duration * 0.8)
	t.tween_property(node, "scale", Vector2.ONE * s, duration * 0.2)
	if callback.is_valid():
		t.tween_callback(callback)


## ActionUtils.scaleOut: scale -> scale + d -> 0
static func scaleOut(node: CanvasItem, duration: float = 0.2, delay: float = 0, dscale: float = 0.2, callback: Callable = Callable()) -> void:
	if not is_instance_valid(node):
		return
	var s: float = node.scale.x
	_killTween(node, &"_ebScaleTween")
	var t := node.create_tween()
	node.set_meta(&"_ebScaleTween", t)
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE * (s + dscale), duration * 0.2)
	t.tween_property(node, "scale", Vector2.ZERO, duration * 0.8)
	if callback.is_valid():
		t.tween_callback(callback)


## ActionUtils.showTooltip
static func showTooltip(tooltip: CanvasItem) -> void:
	if tooltip.get_meta(&"_isShowing", false):
		return
	tooltip.visible = true
	tooltip.scale = Vector2.ONE
	tooltip.set_meta(&"_isShowing", true)
	tooltip.set_meta(&"_isHiding", false)
	scaleIn(tooltip, 0.2, 0, 0.2, func(): tooltip.set_meta(&"_isShowing", false))


## ActionUtils.hideTooltip
static func hideTooltip(tooltip: CanvasItem) -> void:
	if tooltip.get_meta(&"_isHiding", false):
		return
	tooltip.scale = Vector2.ONE
	tooltip.set_meta(&"_isHiding", true)
	tooltip.set_meta(&"_isShowing", false)
	scaleOut(tooltip, 0.2, 0, 0.2, func():
		tooltip.set_meta(&"_isHiding", false)
		tooltip.visible = false)


## AnimationUtils.updateTextAmount: the number runs from -> to at 60 steps / s
static func updateTextAmount(text: Control, from: float, to: float, duration: float = 0.5, callback: Callable = Callable(),
		formatFunc: Callable = Callable()) -> void:
	if not is_instance_valid(text):
		if callback.is_valid():
			callback.call()
		return
	_killTween(text, &"_ebAmountTween")
	var t := text.create_tween()
	text.set_meta(&"_ebAmountTween", t)
	t.tween_method(func(v: float):
		var value := roundf(v)
		var s: String = formatFunc.call(value) if formatFunc.is_valid() else ""
		if s == "":
			s = StrUtils.formatNumber(value, 13)
		_setText(text, s), from, to, duration)
	if callback.is_valid():
		t.tween_callback(callback)


static func _setText(n: Node, s: String) -> void:
	if n.has_method(&"setString"):
		n.call(&"setString", s)
	elif n is Label:
		(n as Label).text = s
	elif n is RichTextLabel:
		(n as RichTextLabel).text = s


## AnimationUtils.fadeIn(node, duration, callback, delay)
static func fadeIn(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0) -> void:
	_fadeTo(node, 1.0, duration, callback, delay)


## AnimationUtils.fadeOut(node, duration, callback, delay)
static func fadeOut(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0) -> void:
	_fadeTo(node, 0.0, duration, callback, delay)


static func _fadeTo(node: CanvasItem, alpha: float, duration: float, callback: Callable, delay: float) -> void:
	if not is_instance_valid(node):
		if callback.is_valid():
			callback.call()
		return
	_killTween(node, &"_ebFadeTween")
	var t := node.create_tween()
	node.set_meta(&"_ebFadeTween", t)
	if delay > 0:
		t.tween_interval(delay)
	t.tween_property(node, "modulate:a", alpha, duration)
	if callback.is_valid():
		t.tween_callback(callback)


## AnimationUtils.visibleThenFadeIn
static func visibleThenFadeIn(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0) -> void:
	if is_instance_valid(node):
		node.visible = true
	fadeIn(node, duration, callback, delay)


## AnimationUtils.fadeOutThenHide
static func fadeOutThenHide(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0) -> void:
	fadeOut(node, duration, func():
		if is_instance_valid(node):
			node.visible = false
		if callback.is_valid():
			callback.call(), delay)


## AnimationUtils.zoomAndFadeOut: fade out while scaling to 6 (quintic in)
static func zoomAndFadeOut(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0) -> void:
	if not is_instance_valid(node):
		if callback.is_valid():
			callback.call()
		return
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5
	var t := node.create_tween()
	if delay > 0:
		t.tween_interval(delay)
	t.tween_property(node, "modulate:a", 0.0, duration)
	t.parallel().tween_property(node, "scale", Vector2.ONE * 6, duration).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	if callback.is_valid():
		t.tween_callback(callback)


## AnimationUtils.touchMe(node, scale): a pulse every 1.6 s (stopAllActions: stopTouchMe)
static func touchMe(node: Control, s: float = 1.0) -> void:
	if not is_instance_valid(node):
		return
	stopTouchMe(node)
	node.pivot_offset = node.size * 0.5
	var t := node.create_tween().set_loops()
	node.set_meta(&"_ebTouchMeTween", t)
	t.tween_property(node, "scale", Vector2.ONE * (s + 0.1), 0.1)
	t.tween_property(node, "scale", Vector2.ONE * (s + 0.05), 0.1)
	t.tween_property(node, "scale", Vector2.ONE * (s + 0.15), 0.1)
	t.tween_property(node, "scale", Vector2.ONE * s, 0.3)
	t.tween_interval(1)


## the touchMe pulse stopped (the scale it was at stays, as stopAllActions)
static func stopTouchMe(node: Node) -> void:
	if is_instance_valid(node):
		_killTween(node, &"_ebTouchMeTween")


## meow.cc.setAllChildGrayScaleEnabled(node, enabled): the gray shader on the node and all its descendants
static func setAllChildGrayScaleEnabled(node: CanvasItem, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	GameUtils.setGrayScaleEnabled(node, enabled)
	var stack: Array = node.get_children()
	while not stack.is_empty():
		var c = stack.pop_back()
		if c is CanvasItem:
			(c as CanvasItem).use_parent_material = enabled
		stack.append_array(c.get_children())


## AnimationUtils.moveUpDownForever (Cocos up = -y)
static func moveUpDownForever(node: CanvasItem, duration: float, deltaY: float) -> void:
	if not is_instance_valid(node):
		return
	_killTween(node, &"_ebUpDownTween")
	var t := node.create_tween().set_loops()
	node.set_meta(&"_ebUpDownTween", t)
	if node is Control:
		# a Control moves by its offsets (anchor-relative): its position is not laid out before it enters the tree,
		# a position:y caught then pins it to the top-left of its parent
		var c := node as Control
		var top0 := c.offset_top
		var bottom0 := c.offset_bottom
		var shift := func(dy: float) -> void:
			c.offset_top = top0 + dy
			c.offset_bottom = bottom0 + dy
		t.tween_method(shift, 0.0, -deltaY, duration * 0.5).set_ease(Tween.EASE_OUT)
		t.tween_method(shift, -deltaY, 0.0, duration * 0.5).set_ease(Tween.EASE_IN)
		return
	var y0: float = node.position.y
	t.tween_property(node, "position:y", y0 - deltaY, duration * 0.5).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "position:y", y0, duration * 0.5).set_ease(Tween.EASE_IN)


static func stopMoveUpDown(node: CanvasItem) -> void:
	if is_instance_valid(node):
		_killTween(node, &"_ebUpDownTween")


## ck.CountdownTimer: a label counting down to an expire time (client seconds), refreshed every 0.5 s
class Countdown extends RefCounted:
	var _owner: Node = null
	var txtTimeLeft: Control = null
	var imgTimeLeft: Control = null
	var _expireTime := 0.0
	var timeStringFormat := "%s"
	var expiredCallback: Callable = Callable()
	var formatFunc: Callable = Callable()
	var _timer: Timer = null

	func _init(owner: Node, txt: Control = null, img: Control = null) -> void:
		_owner = owner
		txtTimeLeft = txt
		imgTimeLeft = img

	func _getTimeStr(seconds: float) -> String:
		var s: String = formatFunc.call(seconds) if formatFunc.is_valid() else TimeUtil.formatCountdownTime(seconds)
		return timeStringFormat % s if timeStringFormat != "" else s

	func _setTimeString(seconds: float) -> void:
		if is_instance_valid(txtTimeLeft):
			EndlessBossUi._setText(txtTimeLeft, _getTimeStr(seconds))

	func _updateTime() -> void:
		var timeLeft := _expireTime - TimeUtil.now()
		if _expireTime < 0 or timeLeft <= 0:
			stopUpdateTime()
			onTimeExpired()
		else:
			_setTimeString(timeLeft)

	func _startUpdateTime() -> void:
		if not is_instance_valid(_owner):
			return
		if not is_instance_valid(_timer):
			_timer = Timer.new()
			_timer.wait_time = 0.5
			_timer.timeout.connect(_updateTime)
			_owner.add_child(_timer)
		if _timer.is_inside_tree():
			_timer.start()
		else:
			_timer.autostart = true  # starts when it enters the tree

	func stopUpdateTime() -> void:
		if is_instance_valid(_timer):
			_timer.stop()

	func onTimeExpired() -> void:
		stopUpdateTime()
		setTimeLeftVisible(false)
		if expiredCallback.is_valid():
			expiredCallback.call()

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

	func setRemainTime(seconds: float) -> void:
		setExpireTime(seconds + TimeUtil.now())

	func setTimeLeftVisible(v: bool) -> void:
		if is_instance_valid(txtTimeLeft):
			txtTimeLeft.visible = v
		if is_instance_valid(imgTimeLeft):
			imgTimeLeft.visible = v

	func isExpired() -> bool:
		return _expireTime <= TimeUtil.now()


## UIUtils.createTextWithIconFromText: the label replaced by a TextWithIcon (same size / colour, at its anchor point)
static func textWithIconFromLabel(label: Label, icon: String) -> TextWithIcon:
	var ls := Utility._settings(label)
	var t := TextWithIcon.create(label.text, ls.font if ls.font else Utility.getDefaultFont(), ls.font_size, icon)
	t.setColor(ls.font_color)
	var parent := label.get_parent()
	if parent:
		parent.add_child(t)
		t.position = label.position + label.pivot_offset
		label.queue_free()
	return t


## TextWithIcon.fitIconHeight: icon = 80 % of the text height
static func fitIconHeight(t: TextWithIcon) -> void:
	if t._icon.size.y > 0:
		t.setIconScale(t._text.get_minimum_size().y * 0.8 / t._icon.size.y)


## the width a Cocos node takes (size * scale)
static func cocosWidth(n: Control) -> float:
	return n.size.x * n.scale.x


## UIUtils.alignCenterNodes(nodes, margin, parent): visible nodes side by side, centred in the parent
static func alignCenterNodes(nodes: Array, margin: float = 0, parent: Control = null) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	if nodes.is_empty():
		return
	if parent == null:
		parent = nodes[0].get_parent()
	if parent == null:
		return
	var width := margin * (nodes.size() - 1)
	for n in nodes:
		width += cocosWidth(n)
	var x := parent.size.x * 0.5 - width * 0.5
	for n in nodes:
		var w := cocosWidth(n)
		var ax: float = n.pivot_offset.x / n.size.x if n.size.x > 0 else 0.5
		EventUiUtils.setX(n, x + w * ax)
		x += w + margin


## ActionUtils.showThenHideTooltip
static func showThenHideTooltip(tooltip: CanvasItem, duration: float = 3) -> void:
	tooltip.visible = true
	tooltip.scale = Vector2.ONE
	_killTween(tooltip, &"_ebTipTween")
	scaleIn(tooltip)
	var t := tooltip.create_tween()
	tooltip.set_meta(&"_ebTipTween", t)
	t.tween_interval(duration)
	t.tween_callback(func(): scaleOut(tooltip, 0.2, 0, 0.2, func(): tooltip.visible = false))


## the name of an item (ItemUtils.getName)
static func itemName(itemID: int) -> String:
	var c := ItemsManager.getInstance().getItemConfig(itemID)
	return c.getName() if c else ""


## game.userData.getGem()
static func myGem() -> float:
	return float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0))  # UserInfo.getGem = ticket


## UIUtils.setContainer(widget, container): the widget takes the container's size and anchor point; the container
## sits at the widget's origin
static func setContainer(w: Control, container: Control) -> void:
	var sz := container.size
	var pivot := container.pivot_offset
	container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	container.position = Vector2.ZERO
	container.size = sz
	# a placed widget (adopted, zero size) sits at its anchor point: keep that point
	var wasPoint := w.size == Vector2.ZERO and w.is_inside_tree() == false and w.get_parent() != null
	w.size = sz
	w.custom_minimum_size = sz
	w.pivot_offset = pivot
	if wasPoint:
		w.position -= pivot
	var root := (w as BaseNode).getRootNode() if w is BaseNode else null
	if root and root != container:
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = Vector2.ZERO
		root.size = sz


## AnimationUtils.scaleIdle(originScale, repeat, duration, ds): pulse forever
static func scaleIdle(node: CanvasItem, originScale: float, duration: float = 1, ds: float = 3) -> Tween:
	_killTween(node, &"_ebIdleTween")
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5
	var t := node.create_tween().set_loops()
	node.set_meta(&"_ebIdleTween", t)
	t.tween_property(node, "scale", Vector2.ONE * (originScale + ds), duration * 0.5)
	t.tween_property(node, "scale", Vector2.ONE * originScale, duration * 0.5)
	return t


## ccui.Text.enableShadow(color, size): offset in Cocos units (y up)
static func setShadow(label: Label, color: Color, offsetCocos: Vector2) -> void:
	var ls := Utility._settings(label)
	ls.shadow_color = color
	ls.shadow_offset = Vector2(offsetCocos.x, -offsetCocos.y)
	ls.shadow_size = 0


## AnimationUtils.popIn: scale 0 -> 1 (back out) + fade in, after delay
static func popIn(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0) -> void:
	if not is_instance_valid(node):
		if callback.is_valid():
			callback.call()
		return
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5 if (node as Control).pivot_offset == Vector2.ZERO else (node as Control).pivot_offset
	node.scale = Vector2.ZERO
	node.modulate.a = 0
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(node, "modulate:a", 1.0, duration)
	if callback.is_valid():
		t.tween_callback(callback)


## setAnchorPoint(0.5, 0.5) + setNormalizedPosition(0.5, 0.5): the node centred in host
static func centerIn(node: Control, host: Control) -> void:
	if is_instance_valid(node) and is_instance_valid(host):
		node.position = (host.size - node.size * node.scale) * 0.5


## ck.TableView with columns (content centred, cells left aligned, item margin, paddings) on a ScrollList: one row
## Control per `maxColumn` cells. The converted ScrollContainer keeps its node (native scroll off), the list goes in
## it. createCell() -> Control (made once per index), updateCell(cell, idx).
class Grid extends RefCounted:
	var list: ScrollList = null
	var _host: Control = null
	var _cellSize := Vector2.ZERO
	var _maxColumn := 1
	var _margin := 0.0
	var _paddingBottom := 0.0
	var _createCell: Callable = Callable()
	var _updateCell: Callable = Callable()
	var _cells: Array = []

	func _init(host: Control, cellSize: Vector2, createCell: Callable, updateCell: Callable) -> void:
		_host = host
		_cellSize = cellSize
		_createCell = createCell
		_updateCell = updateCell
		if host is ScrollContainer:
			(host as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			(host as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		list = ScrollList.new()
		list.separation = 0
		list.item_align = ScrollList.ItemAlign.CENTER
		list.mouse_filter = Control.MOUSE_FILTER_PASS
		(host.get_parent() if host is ScrollContainer else host).add_child(list)
		syncFrame()

	## the list on the host's rect
	func syncFrame() -> void:
		if _host is ScrollContainer:
			list.position = _host.position
		list.size = _host.size

	## ck.TableView.setMaxColumn + the margin filling the width (the JS computes it the same way)
	func setMaxColumn(maxColumn: int, margin = null) -> void:
		_maxColumn = maxi(1, maxColumn)
		_margin = margin if margin != null else ((_host.size.x - _maxColumn * _cellSize.x) / (_maxColumn - 1) if _maxColumn > 1 else 0.0)

	## UIUtils.isEnoughWidthItems(width, n, cellW, margin)
	func fitsColumns(n: int, minMargin: float) -> bool:
		return n * _cellSize.x + (n - 1) * minMargin <= _host.size.x

	func setPaddingBottom(p: float) -> void: _paddingBottom = p

	func reloadData(count: int) -> void:
		# the cells are kept: out of the rows before the rows are freed
		for cell in _cells:
			if is_instance_valid(cell) and cell.get_parent():
				cell.get_parent().remove_child(cell)
		var keep: float = list._scroll_offset
		list.clear_items()
		while _cells.size() < count:
			_cells.append(_createCell.call())
		var rowW := _maxColumn * _cellSize.x + (_maxColumn - 1) * _margin
		var rows := ceili(float(count) / _maxColumn)
		for r in rows:
			var row := Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.custom_minimum_size = Vector2(rowW, _cellSize.y + _margin * 0.0)
			row.size = row.custom_minimum_size
			for c in _maxColumn:
				var idx := r * _maxColumn + c
				if idx >= count:
					break
				var cell: Control = _cells[idx]
				if cell.get_parent():
					cell.get_parent().remove_child(cell)
				row.add_child(cell)
				cell.position = Vector2(c * (_cellSize.x + _margin), 0)
				_updateCell.call(cell, idx)
			list.add_item(row)
		if _paddingBottom > 0:
			var pad := Control.new()
			pad.custom_minimum_size = Vector2(rowW, _paddingBottom)
			pad.size = pad.custom_minimum_size
			pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
			list.add_item(pad)
		list._scroll_offset = keep
		list._relayout.call_deferred()

	func getCells() -> Array: return _cells


## GridView.setCells for widgets with a size (GridView places the cell origin at the cell centre, like ItemCell):
## each widget moved so its anchor point is the centre
static func setGridCells(grid: GridView, cells: Array) -> void:
	grid.setCells(cells, true)
	for w in grid.getCells():
		if w is Control and (w as Control).size != Vector2.ZERO:
			(w as Control).position -= (w as Control).pivot_offset
