## NocIndexUi — layout helpers of the NocIndex views (no JS counterpart: UIUtils.setContainer / Utility.doLayout).
## The ccs widgets of NocIndex are a zero-size node with a `_panelContainer`: the node is the panel's anchor point
## (UIUtils.setContainer), so resizing the panel keeps that point and the percent-anchored children follow.
class_name NocIndexUi
extends RefCounted


## panel.setContentSize(size) keeping its anchor point (pivot) where it is
static func setPanelSize(panel: Control, sz: Vector2) -> void:
	if not panel:
		return
	var old := panel.size
	var ratio := Vector2(panel.pivot_offset.x / old.x if old.x > 0 else 0.0, panel.pivot_offset.y / old.y if old.y > 0 else 0.0)
	var anchorPt := panel.position + panel.pivot_offset
	panel.size = sz
	panel.pivot_offset = ratio * sz
	panel.position = anchorPt - panel.pivot_offset


## BaseNode._collect walks the nested ccs instances too, the deeper node winning a shared name (the nested
## widget's `_panelContainer` over the layout's own): a JS ccs class only sees its own nodes -> the shallowest wins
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


## the widget's content size (its _panelContainer)
static func panelSize(w: BaseNode) -> Vector2:
	var p: Control = w.ui("_panelContainer") if w and w.hasUi("_panelContainer") else null
	return p.size if p else Vector2.ZERO


## a TextureRect / Button reacting like UIUtils.initPressableWidget (press zoom + click sound + callback)
static func pressable(w: Control, cb: Callable) -> void:
	if not w:
		return
	w.mouse_filter = Control.MOUSE_FILTER_STOP
	var base := w.scale
	w.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			w.pivot_offset = w.size * 0.5
			if e.pressed:
				w.scale = base * 0.95
				Sound.playSoundEffect(SoundEffects.button_click)
			else:
				w.scale = base
				if Rect2(Vector2.ZERO, w.size).has_point(e.position):
					cb.call())


## the tips bubble of NocIndexRewardBar / NocIndexRankingTotalReward: tap toggles it, pops in (scale 0 -> back
## out), hides itself after autoHideSec, shrinks + fades out
class Tips extends RefCounted:
	const POP_SEC := 0.28
	const HIDE_SEC := 0.12

	var _tips: Control = null
	var _autoHideSec := 4.0
	var _tween: Tween = null
	var _timer: SceneTreeTimer = null

	func _init(tips: Control, autoHideSec: float = 4.0) -> void:
		_tips = tips
		_autoHideSec = autoHideSec
		if _tips:
			_tips.visible = false

	func toggle() -> void:
		if not is_instance_valid(_tips):
			return
		if _tips.visible:
			hide()
		else:
			show()

	func show() -> void:
		if not is_instance_valid(_tips):
			return
		if _tween:
			_tween.kill()
		_tips.pivot_offset = _tips.size * 0.5
		_tips.visible = true
		_tips.scale = Vector2.ZERO
		_tips.modulate.a = 0
		_tween = _tips.create_tween().set_parallel()
		_tween.tween_property(_tips, "scale", Vector2.ONE, POP_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_tips, "modulate:a", 1.0, POP_SEC * 0.6)
		var t := _tips.get_tree().create_timer(_autoHideSec)
		_timer = t
		t.timeout.connect(func():
			if _timer == t:
				hide())

	func hide() -> void:
		_timer = null
		if not is_instance_valid(_tips) or not _tips.visible:
			return
		if _tween:
			_tween.kill()
		_tween = _tips.create_tween().set_parallel()
		_tween.tween_property(_tips, "scale", Vector2.ONE * 0.6, HIDE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tween.tween_property(_tips, "modulate:a", 0.0, HIDE_SEC)
		_tween.chain().tween_callback(func():
			_tips.visible = false
			_tips.scale = Vector2.ONE
			_tips.modulate.a = 1)

	## hidden at once (the widget leaves the tree / its tab is hidden)
	func reset() -> void:
		_timer = null
		if _tween:
			_tween.kill()
		if is_instance_valid(_tips):
			_tips.visible = false
			_tips.scale = Vector2.ONE
			_tips.modulate.a = 1
