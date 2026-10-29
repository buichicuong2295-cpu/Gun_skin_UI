## NocIndexTutorialLayer — ported from src/game/mini-game/menu/nocindex/view/tutorial/NocIndexTutorialLayer.js
## (layout Ccs.NocIndexTutorialLayer) Onboarding overlay over the real NocIndexScene: dark background that eats every
## tap, the taught element reparented above it (keeps its global place, lit + the only one taking input), the
## pointing hand, the speech bubble sliding in + typewriter text, the "tap to continue" hint, the welcome popup.
## Draw / input order = child order: dim, highlights (110), tooltip (200), welcome (210), hint (215), hand (220).
class_name NocIndexTutorialLayer
extends BaseNode

const LAYER_NAME := "noc_index_tutorial"
const TAP_HINT_DELAY := 1.2
const SLIDE_IN_TIME := 0.35
const TYPE_CHAR_TIME := 0.045
const HAND_IMG := "hand_1.png"
const GLOW_IMG := "endless_boss_tut_glow.png"
const HAND_TIME := 0.5
const HIGHLIGHT_Z := 110
const TOOLTIP_Z := 200
const WELCOME_Z := 210
const TAP_HINT_Z := 215
const HAND_Z := 220
const TOOLTIP_COMPACT_FRAME_H := 150.0
const TOOLTIP_COMPACT_BOTTOM := 0.0

## [{node, parent, index, filter}] the reparented nodes
var _highlights: Array = []
var _hand: Control = null
var _tapCb: Callable = Callable()
var _pendingTapCb: Callable = Callable()
var _tapHintGen := 0
var _startCb: Callable = Callable()
var _skipCb: Callable = Callable()
var _typeTimer: Timer = null
var _typeTick: Callable = Callable()
var _chars: Array = []
var _tooltipCompact := false
var _popupMode := false
var _hintTween: Tween = null
var _homePos := {}
var _frameHome = null


static func create() -> NocIndexTutorialLayer:
	var l := NocIndexTutorialLayer.new()
	l.syncAllChild(Ccs.NocIndexTutorialLayer)
	l.name = LAYER_NAME
	l._initState()
	l._initEvents()
	l._ensureChars()
	return l


## the characters stand on the two CSD marks (one per bubble): they slide in with it
func _ensureChars() -> void:
	if not _chars.is_empty():
		return
	for n in ["_nodeChar1", "_nodeChar2"]:
		if not hasUi(n):
			continue
		var sp := SpineUtils.createFromAtlas(Res.spine_noc_char_atlas)
		if not sp:
			continue
		sp.get_animation_state().set_animation("idle", true, 0)
		(ui(n) as Control).add_child(sp)
		_chars.append(sp)


func playCharAnim(animName: String, loop: bool = true) -> void:
	for c in _chars:
		if is_instance_valid(c):
			c.get_animation_state().set_animation(animName, loop, 0)


func _initState() -> void:
	for n in ["_panelDim", "_panelTooltip", "_panelWelcome", "_txtTapHint", "_imgContainers", "_imgBox"]:
		if hasUi(n):
			(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setZ(ui("_panelTooltip"), TOOLTIP_Z)
	_setZ(ui("_panelWelcome"), WELCOME_Z)
	_setZ(ui("_txtTapHint"), TAP_HINT_Z)
	(ui("_panelTooltip") as Control).visible = false
	(ui("_txtTapHint") as Control).visible = false
	(ui("_panelWelcome") as Control).visible = false


## every tap on the dark background lands here (the lit nodes come later in the tree: they take theirs first)
func _initEvents() -> void:
	_rootNode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if not e.pressed and _tapCb.is_valid():
				var cb := _tapCb
				_tapCb = Callable()
				_setTapHint(false)
				cb.call())


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnSkip") and _skipCb.is_valid():
		var cb := _skipCb
		_skipCb = Callable()
		cb.call()


func _enter_tree() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## child order of the layout root by z (Godot picks input by tree order, not z_index)
func _setZ(node: Node, z: int) -> void:
	node.set_meta(&"_tutZ", z)
	if node.get_parent() != _rootNode:
		_rootNode.add_child(node)
	var idx := 0
	for c in _rootNode.get_children():
		if c != node and c.has_meta(&"_tutZ") and int(c.get_meta(&"_tutZ")) <= z:
			idx += 1
		elif c != node and not c.has_meta(&"_tutZ"):
			idx += 1 if z >= 0 else 0
	_rootNode.move_child(node, idx)


# ──────────────────────── Welcome ────────────────────────

## step 0: tap anywhere to start; [Bỏ qua] shows with the "tap to continue" hint
func showWelcome(text: String, onStart: Callable, onSkip: Callable) -> void:
	var fired := [false]
	var startOnce := func():
		if fired[0]:
			return
		fired[0] = true
		if onStart.is_valid():
			onStart.call()
	_startCb = startOnce
	_skipCb = onSkip
	(ui("_btnSkip") as Control).visible = false
	var panel: Control = ui("_panelWelcome")
	_animateDialogIn(panel, ui("_txtWelcome"), text, _home(panel), func():
		waitTap(startOnce, {hint = true, onReady = func(): (ui("_btnSkip") as Control).visible = true}))


func hideWelcome() -> void:
	var panel: Control = ui("_panelWelcome")
	_killTween(panel)
	panel.visible = false
	_cancelTypeTimer()


# ──────────────────────── Highlight / hand ────────────────────────

## node above the dark background (global place kept); noInput = only to look at (its own touch off meanwhile)
func highlight(node: Control, noInput: bool = false) -> void:
	if not is_instance_valid(node) or not node.get_parent():
		return
	var parent := node.get_parent()
	_highlights.append({node = node, parent = parent, index = node.get_index(), filter = node.mouse_filter,
		noInput = noInput})
	if noInput:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.reparent(_rootNode, true)
	_setZ(node, HIGHLIGHT_Z)


## every lit node back to its parent, place in the tree and touch
func clearHighlight() -> void:
	for h in _highlights:
		var node: Control = h.node
		var parent: Node = h.parent
		if is_instance_valid(node) and is_instance_valid(parent):
			node.remove_meta(&"_tutZ")
			node.reparent(parent, true)
			parent.move_child(node, mini(h.index, parent.get_child_count() - 1))
			if h.noInput:
				node.mouse_filter = h.filter
	_highlights = []


## the hand points at a global position; dpos = hand offset in Cocos units (y up)
func showHand(globalPos: Vector2, dpos: Vector2 = Vector2(40, -40)) -> void:
	hideHand()
	_hand = _createHandTips(_rootNode.get_global_transform().affine_inverse() * globalPos, dpos)
	_setZ(_hand, HAND_Z)


func hideHand() -> void:
	if is_instance_valid(_hand):
		_hand.queue_free()
	_hand = null


## AnimationUtils.createHandTips: a glow pulsing under the point + the hand tapping towards it
func _createHandTips(pos: Vector2, dposCc: Vector2) -> Control:
	var hint := Control.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.position = pos
	var glow := PersonalRecordIcon._image(GLOW_IMG, "glow")
	glow.position = -glow.size * 0.5
	glow.scale = Vector2.ZERO
	hint.add_child(glow)
	var tg := glow.create_tween().set_loops()
	tg.tween_interval(HAND_TIME)
	tg.tween_callback(func():
		glow.scale = Vector2.ZERO
		glow.modulate.a = 1.0)
	tg.tween_property(glow, "scale", Vector2.ONE, HAND_TIME)
	tg.parallel().tween_property(glow, "modulate:a", 0.0, HAND_TIME)
	var hand := PersonalRecordIcon._image(HAND_IMG, "hand")
	hand.pivot_offset = Vector2(hand.size.x * 0.25, hand.size.y * 0.15)
	hand.scale = Vector2.ONE * 0.5
	hand.rotation_degrees = 90 - rad_to_deg(atan2(-dposCc.y, -dposCc.x))
	var d := Vector2(dposCc.x, -dposCc.y)
	var p0 := d - hand.pivot_offset
	hand.position = p0
	hint.add_child(hand)
	var th := hand.create_tween().set_loops()
	th.tween_property(hand, "position", p0 - d, HAND_TIME)
	th.tween_property(hand, "position", p0, HAND_TIME)
	hint.scale = Vector2.ZERO
	hint.create_tween().tween_property(hint, "scale", Vector2.ONE, 0.15)
	return hint


# ──────────────────────── Tooltip ────────────────────────

## the bubble slides in from the right then types the text; onDone after the typing
func showTooltip(text: String, pos = null, onDone: Callable = Callable()) -> void:
	var panel: Control = ui("_panelTooltip")
	var home: Vector2 = pos if pos != null else (_compactTooltipPos() if _tooltipCompact else _home(panel))
	_animateDialogIn(panel, ui("_txtTooltip"), text, home, onDone)


## smaller bubble at the screen bottom (the trade popup steps): the frame keeps its top edge, the char rises
func setTooltipCompact(on: bool) -> void:
	var frame: Control = ui("_imgContainers")
	_home(ui("_panelTooltip"))
	if _frameHome == null:
		_frameHome = {size = frame.size, charY = (ui("_nodeChar1") as Control).position.y}
	_tooltipCompact = on
	var full: Vector2 = _frameHome.size
	var h := TOOLTIP_COMPACT_FRAME_H if on else full.y
	frame.size = Vector2(full.x, h)
	(ui("_nodeChar1") as Control).position.y = _frameHome.charY - (full.y - h)


func _compactTooltipPos() -> Vector2:
	var panel: Control = ui("_panelTooltip")
	var frame: Control = ui("_imgContainers")
	var frameBottom := frame.position.y + frame.size.y
	return Vector2(_home(panel).x, size.y * (1 - TOOLTIP_COMPACT_BOTTOM) - frameBottom)


func hideTooltip() -> void:
	var panel: Control = ui("_panelTooltip")
	_killTween(panel)
	panel.visible = false
	_cancelTypeTimer()


func _home(panel: Control) -> Vector2:
	if not _homePos.has(panel):
		_homePos[panel] = panel.position
	return _homePos[panel]


func _killTween(n: Node) -> void:
	if n.has_meta(&"_tutTween"):
		var t: Tween = n.get_meta(&"_tutTween")
		if t and t.is_valid():
			t.kill()


## slide in from the right edge (back out), then type the text
func _animateDialogIn(panel: Control, txt: Control, text: String, home: Vector2, onDone: Callable) -> void:
	if not is_instance_valid(panel):
		if onDone.is_valid():
			onDone.call()
		return
	_cancelTypeTimer()
	_killTween(panel)
	panel.visible = true
	panel.position = Vector2(home.x + size.x, home.y)
	if txt:
		_setText(txt, "")
	playCharAnim("tutorial")
	var t := panel.create_tween()
	panel.set_meta(&"_tutTween", t)
	t.tween_property(panel, "position", home, SLIDE_IN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		_typeText(txt, text, func():
			playCharAnim("idle")
			if onDone.is_valid():
				onDone.call()))


## typewriter over the visible characters (the markup never cut)
func _typeText(txt: Control, full: String, onDone: Callable) -> void:
	_cancelTypeTimer()
	if not is_instance_valid(txt) or full == "":
		if is_instance_valid(txt):
			_setText(txt, full)
		if onDone.is_valid():
			onDone.call()
		return
	_setText(txt, full)
	txt.set("visible_characters", 0)
	var n: int = txt.call(&"get_total_character_count")
	if n <= 0:
		txt.set("visible_characters", -1)
		if onDone.is_valid():
			onDone.call()
		return
	var i := [0]
	_typeTimer = Timer.new()
	_typeTimer.wait_time = TYPE_CHAR_TIME
	add_child(_typeTimer)
	_typeTimer.timeout.connect(func():
		i[0] += 1
		if is_instance_valid(txt):
			txt.set("visible_characters", i[0] if i[0] < n else -1)
		if i[0] >= n:
			_cancelTypeTimer()
			if onDone.is_valid():
				onDone.call())
	_typeTimer.start()


func _setText(txt: Control, s: String) -> void:
	if txt.has_method(&"setString"):
		txt.call(&"setString", s)
	else:
		(txt as Label).text = s


func _cancelTypeTimer() -> void:
	if is_instance_valid(_typeTimer):
		_typeTimer.stop()
		_typeTimer.queue_free()
	_typeTimer = null


# ──────────────────────── Tap to continue ────────────────────────

## the tap counts only once the hint shows (after `delay` to read); opts {hint, delay, onReady}
func waitTap(cb: Callable, opts: Dictionary = {}) -> void:
	var showHint: bool = opts.get("hint", true)
	var d = opts.get("delay")
	var delay: float = TAP_HINT_DELAY if d == null else float(d)
	_cancelTapHintTimer()
	_setTapHint(false)
	_tapCb = Callable()
	_pendingTapCb = cb
	if not cb.is_valid():
		return
	var enable := func():
		_tapCb = _pendingTapCb
		_pendingTapCb = Callable()
		if showHint:
			_setTapHint(true)
		var onReady: Callable = opts.get("onReady", Callable())
		if onReady.is_valid():
			onReady.call()
	if delay > 0:
		var gen := _tapHintGen
		get_tree().create_timer(delay).timeout.connect(func():
			if is_instance_valid(self) and gen == _tapHintGen:
				enable.call())
	else:
		enable.call()


func _setTapHint(on: bool) -> void:
	var hint: Control = ui("_txtTapHint")
	if _hintTween and _hintTween.is_valid():
		_hintTween.kill()
	_hintTween = null
	hint.visible = on
	hint.modulate.a = 1
	if on:
		_hintTween = ActionUtils.fadeIdle(hint, 0.5)


func _cancelTapHintTimer() -> void:
	_tapHintGen += 1


# ──────────────────────── Steps ────────────────────────

## one step: {target, extraHighlights, noInput, targetWorldPos, handAnchor, tooltip, tooltipPos, hand, handDpos,
## tapToContinue, guidedTap, tapDelay, onNext, compactTooltip}; handAnchor = Cocos (0..1, y up) on the target box;
## targetWorldPos may be a Callable: read when the hand shows (after the typing), a list laid out meanwhile counts
func showStep(cfg: Dictionary) -> void:
	reset()
	var target = cfg.get("target")
	if target:
		highlight(target, cfg.get("noInput", false))
	for h in cfg.get("extraHighlights", []):
		if h:
			highlight(h, cfg.get("noInput", false))
	var afterText := func():
		if cfg.get("hand", false) and (target or cfg.get("targetWorldPos") != null):
			var wp = cfg.get("targetWorldPos")
			if wp is Callable:
				wp = (wp as Callable).call()
			elif wp == null:
				wp = _targetWorldPos(target, cfg.get("handAnchor"))
			if wp != null:
				showHand(wp, cfg.get("handDpos", Vector2(40, -40)))
		var onNext: Callable = cfg.get("onNext", Callable())
		if onNext.is_valid():
			if cfg.get("guidedTap", false):
				waitTap(onNext, {hint = false, delay = 0.0})
			elif cfg.get("tapToContinue", false):
				waitTap(onNext, {hint = true, delay = cfg.get("tapDelay")})
	if cfg.get("compactTooltip", false):
		setTooltipCompact(true)
	if cfg.get("tooltip", "") != "":
		showTooltip(cfg.tooltip, cfg.get("tooltipPos"), afterText)
	else:
		afterText.call()


## global point of the node: its anchor point, or (ax, ay) Cocos fractions of its box
func _targetWorldPos(node: Control, anchor = null) -> Vector2:
	if not is_instance_valid(node):
		return Vector2.ZERO
	if anchor != null:
		var r := node.get_global_rect()
		return r.position + r.size * Vector2(anchor.x, 1 - anchor.y)
	return node.get_global_transform() * node.pivot_offset


## between the steps: hand / bubble / tap / welcome off, the lit nodes back
func reset() -> void:
	hideHand()
	setTooltipCompact(false)
	hideTooltip()
	hideWelcome()
	_cancelTapHintTimer()
	_tapCb = Callable()
	_pendingTapCb = Callable()
	_setTapHint(false)
	clearHighlight()


## a real popup (in the scene, under this layer) is open: no dim, no tap eating; bubble / hand stay on top
func setPopupMode(on: bool) -> void:
	_popupMode = on
	(ui("_panelDim") as Control).visible = not on
	mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP


## only the dim (the taps are still eaten): the candles fly to the HUD under this layer
func setDimVisible(v: bool) -> void:
	(ui("_panelDim") as Control).visible = v

