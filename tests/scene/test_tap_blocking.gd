## Taps behind layers and popups: a grid of screen points is hovered (Viewport GUI picking, no tap side effects); a
## point "leaks" when the pick is outside the view (the lobby / a probe Button standing for the room) or only
## MOUSE_FILTER_PASS Controls up to the top (the press is not handled: the lobby carousel / room shooting
## _unhandled_input gets it). The layout roots take no input (csd2tscn: a Cocos Node-document root is touch-disabled),
## so a layer blocks only where the JS blocks: a touch-enabled panel of the layout, PopupBehavior / RootPopup
## (EventUtils.onTouched(this, swallow): black layer + the popup node), a BaseScreen initTouchListener / fog...
## Default: representative views over the offline lobby (popups, quest, offer, shop, mail, settings, inventory,
## profile, vip, event 25, guild intro) and the room's result / interact / chat over a probe (asserted).
## TAP_SWEEP=1: every layout of tests/scene/smoke_all_layouts.gd (+ its cases; env SMOKE_FILTER as there) over a probe,
## one "TAP <script> rootArea leak inRoot pass" line each (no assertions; the triage list).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_tap_blocking.gd
extends Node

const SMOKE := preload("res://tests/scene/smoke_all_layouts.gd")
const COLS := 6
const ROWS := 10

var _fail := 0
var _probeBtn: Button = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


## the points sampled: a COLS x ROWS grid over the visible rect
func _points() -> Array:
	var vr := get_viewport().get_visible_rect()
	var out := []
	for j in ROWS:
		for i in COLS:
			out.append(vr.position + Vector2(vr.size.x * (i + 0.5) / COLS, vr.size.y * (j + 0.5) / ROWS))
	return out


## the Control the GUI picks at p (what a press there would go to)
func _pick(p: Vector2) -> Control:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	get_viewport().push_input(e, true)
	return get_viewport().gui_get_hovered_control()


## where a press at p ends: "behind" (the probe: a button of the screen behind), "pass" (picked Controls that are all
## MOUSE_FILTER_PASS: the press is not handled and reaches _unhandled_input, i.e. the lobby carousel / room shooting),
## "" (a STOP Control of the view takes it)
func _fate(p: Vector2) -> String:
	var c := _pick(p)
	if c == _probeBtn or c == null:
		return "behind"
	var k: Node = c
	while k is Control:
		if (k as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			return ""
		if (k as Control).top_level:
			break
		k = k.get_parent()
	return "pass"


## {leak: points that reach the screen behind, inRoot: of them inside the layout root's rect, rootArea: root rect /
## screen, at: the first leaking point}
func _measure(n: Control) -> Dictionary:
	var root: Control = n
	if n is BaseNode and (n as BaseNode).getRootNode():
		root = (n as BaseNode).getRootNode()
	var rr := root.get_global_rect() if root.is_inside_tree() else Rect2()
	var vr := get_viewport().get_visible_rect()
	var leak := 0
	var inRoot := 0
	var passes := 0
	var at = null
	var pts := _points()
	for p: Vector2 in pts:
		var f := _fate(p)
		if f != "":
			leak += 1
			if f == "pass":
				passes += 1
			if at == null:
				at = p
			if rr.has_point(p):
				inRoot += 1
	var area := rr.intersection(vr).get_area() / maxf(vr.get_area(), 1.0)
	return {leak = leak, inRoot = inRoot, passes = passes, total = pts.size(), rootArea = area, at = at}


class UnhandledCatcher extends Node:
	var presses := 0

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			presses += 1


func _press(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		get_viewport().push_input(e, true)


## the "pass" rule of _fate: a press on a MOUSE_FILTER_PASS Control (no STOP above it) reaches _unhandled_input,
## one on a STOP Control does not
func _checkPassReachesUnhandled(holder: Control, p: Vector2) -> void:
	_probeBtn.visible = false
	var catcher := UnhandledCatcher.new()
	add_child(catcher)
	var c := Control.new()
	holder.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	await get_tree().process_frame
	_press(p)
	_check("a press on a PASS Control reaches _unhandled_input", catcher.presses == 1)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.presses = 0
	_press(p)
	_check("a press on a STOP Control does not", catcher.presses == 0)
	c.free()
	catcher.free()
	_probeBtn.visible = true
	await get_tree().process_frame


func _makeHolder() -> Control:
	var holder := Control.new()
	holder.name = "TapHolder"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_probeBtn = Button.new()
	_probeBtn.name = "ProbeBehind"
	_probeBtn.flat = true
	_probeBtn.focus_mode = Control.FOCUS_NONE
	holder.add_child(_probeBtn)
	_probeBtn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return holder


func run() -> int:
	var holder := _makeHolder()
	# headless: the OS never reports the mouse inside the window, and the viewport only tracks the hovered Control
	# while it is
	get_tree().root.notification(NOTIFICATION_WM_MOUSE_ENTER)
	await get_tree().process_frame
	var mid := get_viewport().get_visible_rect().get_center()
	_check("probe alone is picked", _pick(mid) == _probeBtn)
	await _checkPassReachesUnhandled(holder, mid)
	if OS.get_environment("TAP_SWEEP") == "1":
		await _sweep(holder)
	else:
		await _representative(holder)
	holder.queue_free()
	await get_tree().process_frame
	return _fail


# ──────────────────────── sweep ────────────────────────

func _sweep(holder: Control) -> void:
	var smoke = SMOKE.new()
	var env := OS.get_environment("SMOKE_FILTER")
	var filters := Array(env.split(",", false)) if env != "" else []
	var files := []
	smoke._scripts("res://scripts", files)
	var n := 0
	for p: String in files:
		if not smoke._match(p, filters) or SMOKE.SKIP.any(func(k): return p.contains(k)):
			continue
		var s := load(p) as GDScript
		if s == null:
			continue
		for cls in smoke._classes(s, p):
			var v = smoke._make(cls)
			var label: String = p.trim_prefix("res://scripts/") + ("" if cls == s else ":" + str(cls.get_global_name()))
			await _report(label, v, holder)
			n += 1
	# the smoke cases (showPopup-style factories add their popup to the current scene: a full-screen scene above the
	# probe)
	var scene := Control.new()
	scene.name = "TapScene"
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().current_scene = scene
	for c: Dictionary in smoke._cases():
		var label := "case %s %s%s" % [c["path"].trim_prefix("res://scripts/"), c.get("inner", ""), c.get("tag", "")]
		if not smoke._match(label, filters):
			continue
		var s = smoke._cls(c["path"], c.get("inner", ""))
		if s == null:
			continue
		if c.has("setup"):
			c["setup"].call()
		var how: String = c.get("call", "create")
		if how == "generic":
			for cls in smoke._classes(s, c["path"]):
				await _report(label, smoke._make(cls), scene)
		else:
			var args: Array = c["argsFn"].call() if c.has("argsFn") else c.get("args", [])
			var v = s.callv(how, args)
			if c.has("after") and v is Node:
				await get_tree().process_frame
				if is_instance_valid(v):
					c["after"].call(v)
			await _report(label, v, scene)
		if c.has("teardown"):
			c["teardown"].call()
		n += 1
	get_tree().current_scene = null
	scene.queue_free()
	smoke.free()
	print("SWEEP views=%d" % n)


func _report(label: String, v, holder: Control) -> void:
	if v is RefCounted and v.get("root") is Control:
		v = v.get("root")
	if not v is Control:
		if v is Node and not (v as Node).is_inside_tree():
			v.free()
		return
	var c := v as Control
	if not c.is_inside_tree():
		holder.add_child(c)
		if c.size == Vector2.ZERO and c.get_child_count() > 0:
			c.position = holder.size * 0.5
		if c.has_method("show_popup"):
			c.show_popup()
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout
	if is_instance_valid(c) and c.is_inside_tree():
		var m := _measure(c)
		var kind := "popup" if c is PopupBehavior else "view"
		print("TAP %s %s rootArea=%.2f leak=%d/%d inRoot=%d pass=%d at=%s" % [label, kind, m.rootArea, m.leak, m.total,
			m.inRoot, m.passes, m.at])
	if is_instance_valid(c):
		c.queue_free()
	await get_tree().process_frame


# ──────────────────────── representative views ────────────────────────

## leak points of v over the screen behind it: picked outside v ("behind": the lobby / the probe) or only PASS
## Controls up to a STOP ("pass": _unhandled_input, the lobby carousel / room shooting)
func _leaks(v: Control, pts: Array = []) -> Array:
	var out := []
	for p: Vector2 in (pts if not pts.is_empty() else _points()):
		var c := _pick(p)
		if c == null or not (c == v or v.is_ancestor_of(c)):
			out.append(p)
			continue
		var k: Node = c
		var stop := false
		while k is Control:
			if (k as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				stop = true
				break
			if (k as Control).top_level:
				break
			k = k.get_parent()
		if not stop:
			out.append(p)
	return out


func _settle(t: float = 0.6) -> void:
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(t).timeout


## a view over the lobby: no point of the screen reaches the lobby (JS: a popup / RootPopup swallows every touch, a
## layer's full-screen touch-enabled background / initTouchListener swallow)
func _checkBlocks(label: String, v) -> void:
	if not v is Control:
		_check("%s built (got %s)" % [label, v], false)
		return
	var c := v as Control
	if not c.is_inside_tree():
		PopupManager.showLayer(c, label)
	await _settle()
	if not is_instance_valid(c) or not c.is_inside_tree():
		_check("%s still shown" % label, false)
		return
	var l := _leaks(c)
	_check("%s blocks the screen behind (leaks %d/%d%s)" % [label, l.size(), COLS * ROWS,
		"" if l.is_empty() else " first " + str(l[0])], l.is_empty())
	c.queue_free()
	await get_tree().process_frame


func _representative(holder: Control) -> void:
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 785000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 120
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await _settle(1.0)
	var lobby := get_tree().current_scene as LobbyLayer
	_check("lobby mounted", lobby != null)
	if lobby == null:
		return
	# the lobby alone: its buttons take the taps
	var mine := _leaks(lobby)
	_check("the lobby takes taps itself (%d/%d points on its widgets)" % [COLS * ROWS - mine.size(), COLS * ROWS],
		mine.size() < COLS * ROWS)
	for c in lobby.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().process_frame

	await _checkBlocks("PopupConfirmWithEmo", PopupManager.showPopupConfirm("tap_confirm", "tap blocking?"))
	await _checkBlocks("PopupInformWithEmo", PopupManager.inform("tap blocking"))
	await _checkBlocks("QuestLayer", QuestLayer.new())
	await _checkBlocks("OfferLayer", OfferLayer.create(OfferConstant.THEME.THEME_REPAY_ZLP))
	var shop := GuiShopBase.create(ShopConstant.SHOP_TYPE.SHOP_GOLD, [])
	if shop:
		shop.showGui()
	await _checkBlocks("GuiShopBase", shop)
	await _checkBlocks("MailPopup", MailPopup.new())
	await _checkBlocks("GuiSettingNew", GuiSettingNew.showSettingLayer(lobby))
	await _checkBlocks("InventoryLayer", InventoryLayer.showInventoryUI())
	await _checkBlocks("ProfileLayer", ProfileLayer.showLayer())
	await _checkBlocks("VipPopup", VipPopup.create())
	await _checkBlocks("Event25Layer", Event25Layer.new())
	await _checkBlocks("GuildIntroductionLayer", GuildIntroductionLayer.create())

	await _checkPopupPassWidget(lobby)
	await _checkTapOutsideCloses()

	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return null)
	get_tree().current_scene = null
	lobby.queue_free()
	await get_tree().process_frame
	await _roomViews(holder)


## a MOUSE_FILTER_PASS widget inside a popup (a row that lets the list drag): its press stops at the popup, it does
## not reach the lobby carousel (_unhandled_input)
func _checkPopupPassWidget(lobby: LobbyLayer) -> void:
	var p := MailPopup.new()
	PopupManager.showLayer(p, "tap_pass_popup", lobby)
	await _settle()
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	p.getRootNode().add_child(row)
	row.position = p.getRootNode().get_global_transform().affine_inverse() * get_viewport().get_visible_rect().get_center()
	row.size = Vector2(40, 40)
	await get_tree().process_frame
	var catcher := UnhandledCatcher.new()
	get_tree().root.add_child(catcher)
	var at := row.get_global_rect().get_center()
	_check("the PASS row is picked", _pick(at) == row)
	_press(at)
	_check("a press on a PASS row of a popup does not reach _unhandled_input", catcher.presses == 0)
	await get_tree().process_frame
	catcher.free()
	if is_instance_valid(p):
		p.queue_free()
	await get_tree().process_frame


## tap outside the panel still closes a popup (the black layer takes it; PopupBehavior._closeOnTouch)
func _checkTapOutsideCloses() -> void:
	var p := MailPopup.new()
	PopupManager.showLayer(p, "tap_close_popup")
	await _settle(0.8)
	var vr := get_viewport().get_visible_rect()
	var at := vr.position + Vector2(10, 10)
	_check("the corner is the popup's black layer", _pick(at) == p._bgr)
	_press(at)
	await get_tree().create_timer(0.6).timeout
	_check("a tap outside closes the popup", not is_instance_valid(p) or not p.is_inside_tree())


## the room's views over the probe (the room behind): result board / interact popup block, the chat board only
## blocks on itself (JS GuiChat: only _imgBg swallows; the room gets the rest)
func _roomViews(holder: Control) -> void:
	var res := GuiResultEndGame.new()
	holder.add_child(res)
	await _settle()
	var l := _leaks(res)
	_check("GuiResultEndGame blocks the room (leaks %d)" % l.size(), l.is_empty())
	res.queue_free()
	var ip := InteractPopup.new()
	holder.add_child(ip)
	await _settle()
	l = _leaks(ip)
	_check("InteractPopup blocks the room (leaks %d)" % l.size(), l.is_empty())
	ip.queue_free()
	var chat := GuiChat.new()
	holder.add_child(chat)
	await _settle()
	var bg := chat.ui("_imgBg") as Control
	var onBoard := _leaks(chat, [bg.get_global_rect().get_center()])
	_check("GuiChat board takes its taps", onBoard.is_empty())
	l = _leaks(chat)
	_check("GuiChat lets the room get the taps outside the board (%d points)" % l.size(), l.size() > 0)
	chat.queue_free()
	await get_tree().process_frame
