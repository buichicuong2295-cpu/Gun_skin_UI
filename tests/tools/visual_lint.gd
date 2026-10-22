## VisualLint — automatic visual check of the current scene tree, run once a screen has settled (tests/scene/visual_*.gd).
## Usage:
##   const VisualLint := preload("res://tests/tools/visual_lint.gd")
##   var lint := VisualLint.new()            # keep one per flow: rule b remembers the order the popups opened in
##   var recs: Array = lint.run("step_name") # scans get_tree().root, returns the records and appends them as JSON
##                                           # lines to env VISUAL_LINT_OUT (or to run(step, out_path))
## Every record: {"step", "rule", "verdict" ("bug" / "check"), "reason", "node" (tree path), "class", "layout" (the
## layout scene), "lnode" (the node path inside that layout), "rect" [x, y, w, h] in canvas (640-wide) coordinates}.
## Rules:
##   a  fill      a Godot Button drawing the default theme box (no style override), or a Panel / ColorRect / StyleBoxFlat fill (alpha > 0.15, area >= MIN_FILL) that is not a dim: "bug"
##                when the Cocos node is UserData IgnoreFill (no fill at runtime) or a plain layout without
##                ComboBoxIndex (no background in ccui), "check" for code-made fills; a fill the Cocos layout has
##                (ComboBoxIndex + BackColorAlpha) is the JS's too and is not reported
##   b  order     a popup / board (PopupBehavior, ShareBoard, class or node named *Popup* / *Board* / *Dialog*,
##                _imgPopup) drawn below a HUD element (seats, item bar, feature column, buff list, room buttons) that
##                overlaps it (with a dim: anywhere), or below a popup that opened in an earlier step ("bug") / was
##                created earlier in the same step ("check": a reused popup is created long before it shows)
##   c  tap       a visible BaseButton / tappable Control (STOP + gui_input) whose centre picks another Control
##                (Godot GUI picking: canvas layer, then reverse tree order, z_index is IGNORED by input). Full-screen
##                blockers (popup dims) are modal by design and skipped
##   d  text      raw localization key / key-like text, text that does not fit its box (wrapped lines cut, clipped,
##                wider than the Cocos custom size), an empty label where the Cocos layout has text
##   e  image     a TextureRect / Sprite2D / TextureButton / NinePatchRect drawing nothing (null texture, or hidden
##                by the converter with self_modulate.a = 0) while its Cocos node has a FileData
##   f  offscreen LayoutProbe.offscreen (tests/tools/layout_probe.gd): buttons / texts / close buttons outside the
##                visible rect, buttons overlapping each other
## Draw order (rule b, c): [CanvasLayer.layer, absolute z_index (z_as_relative sums), tree pre-order].
extends RefCounted

const MIN_FILL := 2500.0  # px² (canvas coordinates): a 50x50 box
const FILL_ALPHA := 0.15
const MODAL_RATIO := 0.8  # a blocker / fill covering this much of the screen is a dim / modal layer
const HUD_CLASSES := ["GuiUserInRoom", "GuiSkillItemList", "GuiRoomLayoutFeature", "GuiBuffItemList", "ItemCollecter",
	"OfferIconContainer", "QuestIcon"]
const HUD_NAMES := ["btnQuit", "btnChat", "btnScreenshot"]
const POPUP_EXTRA_CLASSES := ["GuiResultEndGame", "GuiChat", "GuiLevelUp", "UnlockGunPopup", "OfferLayer", "QuestLayer"]
const POPUP_SKIP_CLASSES := ["BroadcastLayer"]  # the news banner is on top of everything on purpose

var _firstSeen := {}  # popup instance id -> step index it was first seen in
var _stepIndex := 0
var _probe: LayoutProbe = LayoutProbe.new("visual_lint")
var _keys := {}  # instance id -> [layer, z, index]
var _visible := {}  # instance id -> true (visible in the tree, alpha > 0.05)
var _alphaOf := {}  # instance id -> alpha (modulate chain * self_modulate)
var _items: Array = []  # CanvasItems in pre-order
var _vr := Rect2()
var _recs: Array = []
var _step := ""
var _root: Node


## describeAt(pt): what draws at a canvas point, bottom to top ([draw key, class, tree path, layout node, what]),
## and which Control takes a tap there. For the review of a screenshot: canvas = screenshot px * 640 / window width.
func describeAt(pt: Vector2, root: Node = null) -> Array:
	_root = root if root else (Engine.get_main_loop() as SceneTree).root
	_vr = _root.get_viewport().get_visible_rect()
	_collect()
	var out := []
	for ci in _items:
		if not _isVisible(ci) or not _draws(ci):
			continue
		var r = _rectOf(ci)
		if r == null or not (r as Rect2).has_point(pt):
			continue
		var what := ""
		if ci is TextureRect and (ci as TextureRect).texture:
			what = (ci as TextureRect).texture.resource_path.get_file()
		elif ci is Sprite2D:
			what = (ci as Sprite2D).texture.resource_path.get_file()
		elif ci is Label:
			what = (ci as Label).text.left(30)
		elif ci is Control:
			what = "fill " + _fillColor(ci).to_html(true)
		out.append([_key(ci), _className(ci), _rel(ci), _layoutPath(ci)[1], what, snappedf(_alpha(ci), 0.01)])
	out.sort_custom(func(a, b): return _above(b[0], a[0]))
	_pickRoots()
	var got := _pick(pt)
	out.append(["tap", _rel(got) if got else "-"])
	return out


## frees the LayoutProbe helper node (call at the end of the flow)
func dispose() -> void:
	if is_instance_valid(_probe):
		_probe.free()


static func outPath() -> String:
	return OS.get_environment("VISUAL_LINT_OUT")


## run(step): every rule on the whole tree; returns the records (also appended to out / env VISUAL_LINT_OUT)
func run(step: String, out: String = "", root: Node = null) -> Array:
	_step = step
	_stepIndex += 1
	_root = root if root else (Engine.get_main_loop() as SceneTree).root
	_recs = []
	_vr = _root.get_viewport().get_visible_rect()
	_collect()
	_ruleFill()
	_ruleOrder()
	_ruleTap()
	_ruleText()
	_ruleImage()
	_ruleOffscreen()
	if out == "":
		out = outPath()
	if out != "":
		for r in _recs:
			LayoutProbe._emitTo(out, r)
	return _recs


# ──────────────────────── tree walk / draw order ────────────────────────

func _collect() -> void:
	_keys.clear()
	_visible.clear()
	_alphaOf.clear()
	_items.clear()
	var idx := [0]
	_walk(_root, 0, 0, true, 1.0, false, idx)


func _walk(n: Node, layer: int, parentZ: int, vis: bool, alpha: float, parentIsCI: bool, idx: Array) -> void:
	if n is Viewport and n != _root.get_viewport() and n != _root:
		return  # a SubViewport is another canvas
	var z := parentZ
	var isCI := n is CanvasItem
	if n is CanvasLayer:
		layer = (n as CanvasLayer).layer
		vis = vis and (n as CanvasLayer).visible
		z = 0
		isCI = false
		parentIsCI = false
	elif isCI:
		var ci := n as CanvasItem
		z = (parentZ if ci.z_as_relative and parentIsCI else 0) + ci.z_index
		vis = vis and ci.visible
		alpha *= ci.modulate.a
		var id := ci.get_instance_id()
		_keys[id] = [layer, z, idx[0]]
		idx[0] += 1
		var a := alpha * ci.self_modulate.a
		_alphaOf[id] = a
		if vis and alpha > 0.05:
			_visible[id] = true
		_items.append(ci)
	for c in n.get_children():
		_walk(c, layer, z, vis, alpha, isCI, idx)


func _key(n: Node) -> Array:
	return _keys.get(n.get_instance_id(), [0, 0, -1])


static func _above(a: Array, b: Array) -> bool:
	for i in 3:
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


func _isVisible(n: Node) -> bool:
	return _visible.has(n.get_instance_id())


func _alpha(n: Node) -> float:
	return _alphaOf.get(n.get_instance_id(), 0.0)


static func _className(n: Node) -> String:
	var s = n.get_script()
	while s:
		var g: String = s.get_global_name()
		if g != "":
			return g
		s = s.get_base_script()
	return n.get_class()


static func _isA(n: Node, cls: String) -> bool:
	var s = n.get_script()
	while s:
		if s.get_global_name() == cls:
			return true
		s = s.get_base_script()
	return n.is_class(cls)


## the canvas rect a CanvasItem covers (AABB), null when it has no size
static func _rectOf(ci: CanvasItem):
	if ci is Control:
		var c := ci as Control
		if c.size.x < 1 or c.size.y < 1:
			return null
		return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	if ci is Sprite2D and (ci as Sprite2D).texture:
		return ci.get_global_transform_with_canvas() * (ci as Sprite2D).get_rect()
	return null


## does it draw pixels by itself (not counting its children)
func _draws(ci: CanvasItem) -> bool:
	if _alpha(ci) < 0.05:
		return false
	if ci is TextureRect:
		return (ci as TextureRect).texture != null
	if ci is TextureButton:
		return (ci as TextureButton).texture_normal != null
	if ci is NinePatchRect:
		return (ci as NinePatchRect).texture != null
	if ci is Sprite2D:
		return (ci as Sprite2D).texture != null
	if ci is Label:
		return (ci as Label).text.strip_edges() != ""
	if ci is RichTextLabel:
		return (ci as RichTextLabel).get_parsed_text().strip_edges() != ""
	if ci is ColorRect:
		return (ci as ColorRect).color.a > 0.05
	if ci is Panel or ci is PanelContainer:
		return _fillColor(ci as Control).a > 0.05
	if ci is Button:
		return true
	return ci.get_class() == "SpineSprite"


## the fill colour of a Panel / PanelContainer / ColorRect (alpha 0 when none)
static func _fillColor(c: Control) -> Color:
	if c is ColorRect:
		return (c as ColorRect).color
	if c is Panel or c is PanelContainer:
		var sb := c.get_theme_stylebox(&"panel")
		if sb is StyleBoxFlat and (sb as StyleBoxFlat).draw_center:
			return (sb as StyleBoxFlat).bg_color
		if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture:
			return Color(1, 1, 1, 1)
	return Color(0, 0, 0, 0)


func _vpArea() -> float:
	return _vr.get_area()


func _rel(n: Node) -> String:
	return str(_root.get_path_to(n))


func _rec(rule: String, verdict: String, reason: String, n: Node, extra: Dictionary = {}) -> void:
	var r := {"step": _step, "rule": rule, "verdict": verdict, "reason": reason, "node": _rel(n), "class": _className(n)}
	var lay := _layoutPath(n)
	if lay[0] != "":
		r["layout"] = lay[0]
		r["lnode"] = lay[1]
	if n is CanvasItem:
		var rr = _rectOf(n as CanvasItem)
		if rr != null:
			r["rect"] = _r4(rr)
	r.merge(extra, true)
	_recs.append(r)


static func _r4(r: Rect2) -> Array:
	return [snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)]


# ──────────────────────── the Cocos node of a layout node ────────────────────────

## [layout scene, path inside it] of the nearest layout a node belongs to ("" when built by code)
static func _layoutRoot(n: Node) -> Node:
	while n:
		if n.has_meta(&"ccs_path") or n.scene_file_path.begins_with("res://scenes/"):
			return n
		n = n.get_parent()
	return null


static func _layoutScene(root: Node) -> String:
	return str(root.get_meta(&"ccs_path")) if root.has_meta(&"ccs_path") else root.scene_file_path


func _layoutPath(n: Node) -> Array:
	var lr := _layoutRoot(n)
	if lr == null:
		return ["", ""]
	return [_layoutScene(lr), str(lr.get_path_to(n))]


## the Cocos ObjectData of a layout node, {} for nodes made by the code (its name is not in the layout)
func _cocos(n: Node) -> Dictionary:
	var lr := _layoutRoot(n)
	if lr == null:
		return {}
	var ods: Array = _probe._objectDatas(_layoutScene(lr))
	if ods.is_empty():
		return {}
	var chain: Array = []
	var p := n
	while p and p != lr:
		chain.push_front(str(p.name))
		p = p.get_parent()
	var od: Dictionary = ods[0]
	for nm in chain:
		var kids: Array = od.get("Children", []).filter(func(c): return c is Dictionary and not LayoutProbe._isFake(c))
		var names := LayoutProbe._godotNames(kids)
		var i := names.find(nm)
		if i < 0:
			return {}
		od = kids[i]
	return od


static func _fileDataPath(od: Dictionary) -> String:
	for k in ["FileData", "NormalFileData", "BackGroundData"]:
		var fd = od.get(k)
		if fd is Dictionary and str(fd.get("Type", "")) != "Default" and str(fd.get("Path", "")) != "":
			return str(fd.get("Path"))
	return ""


# ──────────────────────── a) solid-colour fills ────────────────────────

func _isDim(c: Control, col: Color, area: float) -> bool:
	if c.get_parent() is PopupBehavior and (c.get_parent() as PopupBehavior)._bgr == c:
		return true
	return maxf(col.r, maxf(col.g, col.b)) < 0.12 and area >= _vpArea() * MODAL_RATIO


func _ruleFill() -> void:
	for ci in _items:
		# a Godot Button without its own styles draws the default theme's grey box (ccui.Button without images: nothing)
		if ci is Button and _isVisible(ci) and _alpha(ci) > 0.05 and not (ci as Button).flat 				and not (ci as Button).has_theme_stylebox_override(&"normal"):
			var sb := (ci as Button).get_theme_stylebox(&"normal")
			var rb = _rectOf(ci)
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.05 and rb != null 					and LayoutProbe._clipped(ci, rb) != null and (rb as Rect2).get_area() >= 100:
				var od := _cocos(ci)
				_rec("a", "bug", "Godot default Button box (no style override%s): ccui draws nothing there" % (
					", Cocos button without images" if od.has("ctype") and _fileDataPath(od) == "" else ""), ci,
					{"color": "#" + (sb as StyleBoxFlat).bg_color.to_html(true)})
			continue
		if not (ci is Panel or ci is PanelContainer or ci is ColorRect) or not _isVisible(ci):
			continue
		var c := ci as Control
		var col := _fillColor(c)
		var a := col.a * _alpha(c)
		if a <= FILL_ALPHA:
			continue
		var r = _rectOf(c)
		if r == null:
			continue
		var vis: Rect2 = (r as Rect2).intersection(_vr)
		var area := vis.get_area()
		var clipped = LayoutProbe._clipped(c, vis)
		if clipped == null:
			continue
		area = (clipped as Rect2).get_area()
		if area < MIN_FILL or _isDim(c, col, area):
			continue
		var od := _cocos(c)
		var hex := "#" + col.to_html(true)
		var extra := {"color": hex, "alpha": snappedf(a, 0.01), "area": int(area)}
		if not c is ColorRect and not c.has_theme_stylebox_override(&"panel"):
			_rec("a", "bug", "Godot default %s box (no panel style override)" % c.get_class(), c, extra)
			continue
		if od.is_empty():
			_rec("a", "check", "solid fill made by the code (not in a layout)", c, extra)
			continue
		var userData := str(od.get("UserData", ""))
		var hasCombo := od.has("ComboBoxIndex")
		var bgAlpha := int(od.get("BackColorAlpha", 255 if hasCombo else 0))
		if userData.contains("IgnoreFill"):
			_rec("a", "bug", "layout panel with UserData IgnoreFill is painted (the JS draws no fill)", c, extra)
		elif str(od.get("ctype", "")) in ["PanelObjectData", "ScrollViewObjectData", "ListViewObjectData", "PageViewObjectData"] \
				and (not hasCombo or bgAlpha == 0):
			_rec("a", "bug", "layout panel without ComboBoxIndex / BackColorAlpha is painted (no background in ccui)", c, extra)
		elif not hasCombo and not c is ColorRect:
			_rec("a", "check", "fill on a layout node that has no Cocos background colour", c, extra)
		# else: the Cocos layout has this fill too (JS draws it)


# ──────────────────────── b) draw-order inversions ────────────────────────

func _isPopup(n: Node) -> int:  # 0 no, 1 by name only, 2 by class
	var cls := _className(n)
	if cls in POPUP_SKIP_CLASSES:
		return 0
	if _isA(n, "PopupBehavior") or _isA(n, "ShareBoard") or cls in POPUP_EXTRA_CLASSES:
		return 2
	var re := RegEx.create_from_string("(Popup|Board|Dialog)")
	if n.get_script() and re.search(cls):
		return 2
	if str(n.name) == "_imgPopup":
		return 1
	return 0


func _isHud(n: Node) -> bool:
	return _className(n) in HUD_CLASSES or (str(n.name) in HUD_NAMES and n is BaseButton)


## [union rect of the drawing descendants (full-screen ones left out), has a dim, drawing items [ci, rect]]
func _content(top: CanvasItem) -> Array:
	var union = null
	var dim := false
	var drawn := []
	var stack: Array = [top]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for k in n.get_children():
			if k is CanvasItem:
				stack.append(k)
		var ci := n as CanvasItem
		if not _isVisible(ci) or not _draws(ci):
			continue
		var r = _rectOf(ci)
		if r == null:
			continue
		var rr: Rect2 = r
		if rr.intersection(_vr).get_area() >= _vpArea() * MODAL_RATIO:
			if ci is Control and maxf(_fillColor(ci).r, maxf(_fillColor(ci).g, _fillColor(ci).b)) < 0.12 and _fillColor(ci).a > 0:
				dim = true
			continue
		drawn.append([ci, rr])
		union = rr if union == null else (union as Rect2).merge(rr)
	return [union, dim, drawn]


func _ruleOrder() -> void:
	var popups := []
	var huds := []
	for ci in _items:
		if not _isVisible(ci) or not ci is CanvasItem:
			continue
		var kind := _isPopup(ci)
		if kind > 0:
			# the outermost one only
			var p: Node = ci.get_parent()
			var nested := false
			while p:
				if _isPopup(p) > 0:
					nested = true
					break
				p = p.get_parent()
			if not nested:
				popups.append([ci, kind])
		elif _isHud(ci):
			huds.append(ci)
	var contents := {}
	for e in popups:
		var pid: int = e[0].get_instance_id()
		if not _firstSeen.has(pid):
			_firstSeen[pid] = _stepIndex
		contents[pid] = _content(e[0])
	# popup vs HUD
	for e in popups:
		var pop: CanvasItem = e[0]
		var c: Array = contents[pop.get_instance_id()]
		if c[0] == null and not c[1]:
			continue
		var pk := _key(pop)
		for h in huds:
			if pop.is_ancestor_of(h) or h.is_ancestor_of(pop):
				continue
			var hc := _content(h)
			for d in hc[2]:
				if not _above(_key(d[0]), pk):
					continue
				var hit: bool = c[1] or (c[0] != null and (c[0] as Rect2).intersects(d[1]))
				if hit:
					_rec("b", "bug" if e[1] == 2 else "check",
						"popup drawn below the HUD element %s (%s)" % [_rel(h), "over its dim" if c[1] else "overlapping"], pop,
						{"hud": _rel(h), "hudNode": _rel(d[0]), "popupKey": pk, "hudKey": _key(d[0])})
					break
	# popup vs an earlier popup (first seen in an earlier step, or created earlier in the same step: "check")
	for i in popups.size():
		for j in popups.size():
			if i == j:
				continue
			var older: CanvasItem = popups[i][0]
			var newer: CanvasItem = popups[j][0]
			var so: int = _firstSeen[older.get_instance_id()]
			var sn: int = _firstSeen[newer.get_instance_id()]
			var sameStep := so == sn
			if so > sn or (sameStep and _created(older) >= _created(newer)):
				continue
			if not _above(_key(older), _key(newer)):
				continue
			var co: Array = contents[older.get_instance_id()]
			var cn: Array = contents[newer.get_instance_id()]
			if co[0] == null or cn[0] == null or not (co[0] as Rect2).intersects(cn[0]):
				continue
			_rec("b", "bug" if popups[i][1] == 2 and popups[j][1] == 2 and not sameStep else "check",
				"%s after %s but drawn below it" % ["created" if sameStep else "opened", _rel(older)], newer,
				{"older": _rel(older), "olderKey": _key(older), "newerKey": _key(newer)})


## creation order: an ObjectID's upper bits are ObjectDB's validator counter (increments for every new object)
static func _created(n: Object) -> int:
	return (n.get_instance_id() >> 24) & 0x7FFFFFFFFF


# ──────────────────────── c) covered buttons (Godot GUI picking) ────────────────────────

static func _mouseFilter(c: Control) -> int:
	var f := c.mouse_filter
	var p: Node = c
	while p is Control:
		var mb = p.get("mouse_behavior_recursive")
		if mb != null and int(mb) == 1:  # MOUSE_BEHAVIOR_DISABLED
			return Control.MOUSE_FILTER_IGNORE
		if mb != null and int(mb) == 2:
			break
		p = p.get_parent()
	return f


## Viewport._gui_find_control_at_pos: children in reverse order first (clip_contents cuts), then the node itself
func _pickIn(n: CanvasItem, pt: Vector2) -> Control:
	if not n.visible:
		return null
	var c := n as Control
	if c == null or not c.clip_contents or _hasPoint(c, pt):
		for i in range(n.get_child_count() - 1, -1, -1):
			var k := n.get_child(i) as CanvasItem
			if k == null or k.top_level:
				continue
			var ret := _pickIn(k, pt)
			if ret:
				return ret
	if c == null or _mouseFilter(c) == Control.MOUSE_FILTER_IGNORE or not _hasPoint(c, pt):
		return null
	return c


static func _hasPoint(c: Control, pt: Vector2) -> bool:
	var t := c.get_global_transform_with_canvas()
	if absf(t.determinant()) < 1e-6:
		return false
	var lp := t.affine_inverse() * pt
	return Rect2(Vector2.ZERO, c.size).has_point(lp)


## Viewport.gui_find_control: the root Controls (no CanvasItem parent, or top level), canvas layer first, then the
## later in the tree first
var _roots: Array = []


func _pickRoots() -> void:
	_roots = []
	for ci in _items:
		if not ci is Control:
			continue
		var p: Node = ci.get_parent()
		if ci.top_level or not p is CanvasItem:
			_roots.append(ci)
	_roots.sort_custom(func(a, b): return _above(_key(a), _key(b)))


func _pick(pt: Vector2) -> Control:
	for r in _roots:
		var rr := r as Control
		if not rr.is_visible_in_tree():
			continue
		var cl := rr.get_canvas_layer_node()
		if cl and not cl.visible:
			continue
		var ret := _pickIn(rr, pt)
		if ret:
			return ret
	return null


## the outermost popup / board a node is in (null when none)
func _popupOf(n: Node) -> Node:
	var found: Node = null
	while n:
		if _isPopup(n) > 0:
			found = n
		n = n.get_parent()
	return found


func _tappable(c: Control) -> bool:
	if c is BaseButton:
		return not (c as BaseButton).disabled
	return c.mouse_filter == Control.MOUSE_FILTER_STOP and not c.get_signal_connection_list(&"gui_input").is_empty() \
		and not (c.get_parent() is PopupBehavior and (c.get_parent() as PopupBehavior)._bgr == c)


func _ruleTap() -> void:
	_pickRoots()
	for ci in _items:
		if not ci is Control or not _isVisible(ci) or _alpha(ci) < 0.05:
			continue
		var c := ci as Control
		if not _tappable(c) or c.size.x < 6 or c.size.y < 6:
			continue
		var r = _rectOf(c)
		if r == null or (r as Rect2).intersection(_vr).get_area() >= _vpArea() * MODAL_RATIO:
			continue  # a full-screen tap catcher (popup dim, "tap outside to close")
		var cr = LayoutProbe._clipped(c, r)
		if cr == null:
			continue
		var pt: Vector2 = (cr as Rect2).get_center()
		if not _vr.has_point(pt):
			continue  # rule f reports it
		var got := _pick(pt)
		if got == c:
			continue
		if got == null:
			_rec("c", "check", "nothing takes a tap at its centre (mouse_filter IGNORE on it or a parent clips it)", c)
			continue
		if c.is_ancestor_of(got):
			# a child takes it first: fine unless it STOPs the event before the button (and is not a button itself)
			var p: Node = got
			var stop := false
			while p and p != c:
				if p is Control and _mouseFilter(p) == Control.MOUSE_FILTER_STOP and not _tappable(p):
					stop = true
					break
				p = p.get_parent()
			if stop:
				_rec("c", "check", "a child with mouse_filter STOP takes the tap first: %s" % _rel(p), c, {"blocker": _rel(p)})
			continue
		if got.is_ancestor_of(c):
			_rec("c", "check", "its parent %s takes the tap (the button has mouse_filter IGNORE?)" % _rel(got), c,
				{"blocker": _rel(got)})
			continue
		var br = _rectOf(got)
		if br != null and (br as Rect2).intersection(_vr).get_area() >= _vpArea() * MODAL_RATIO:
			continue  # a modal layer (popup dim / full-screen layout): covered by design
		var gotPopup := _popupOf(got)
		if gotPopup and gotPopup != _popupOf(c) and _above(_key(gotPopup), _key(c)):
			continue  # under an open popup / board: covered by design
		var drawnAbove := _drawsAbove(got, c, pt)
		var verdict := "check" if drawnAbove or _tappable(got) else "bug"
		var why := "covered by %s drawn above it" % _rel(got) if drawnAbove else \
			"%s takes the tap but draws nothing over it (an invisible / lower blocker: input ignores z_index)" % _rel(got)
		_rec("c", verdict, why, c, {"blocker": _rel(got), "blockerClass": _className(got), "pt": [snappedf(pt.x, 0.1), snappedf(pt.y, 0.1)],
			"blockerLayout": _layoutPath(got)[0], "blockerLnode": _layoutPath(got)[1]})


## does blocker (or a descendant of it) draw at pt above the button
func _drawsAbove(blocker: Control, button: Control, pt: Vector2) -> bool:
	var bk := _key(button)
	var stack: Array = [blocker]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for k in n.get_children():
			if k is CanvasItem:
				stack.append(k)
		var ci := n as CanvasItem
		if not _isVisible(ci) or not _draws(ci) or not _above(_key(ci), bk):
			continue
		var r = _rectOf(ci)
		if r != null and (r as Rect2).has_point(pt):
			return true
	return false


# ──────────────────────── d) text ────────────────────────

const KEY_RE := "^(txt|TXT|text|TEXT|lbl|str|Txt)_[A-Za-z0-9_]+$"
const SNAKE_RE := "^[a-z][a-z0-9]*(_[a-z0-9]+)+$"


func _ruleText() -> void:
	var keyRe := RegEx.create_from_string(KEY_RE)
	var snakeRe := RegEx.create_from_string(SNAKE_RE)
	for ci in _items:
		if not (ci is Label or ci is RichTextLabel) or not _isVisible(ci) or _alpha(ci) < 0.05:
			continue
		var c := ci as Control
		var r = _rectOf(c)
		if r == null or LayoutProbe._clipped(c, r) == null:
			continue
		var text: String = (c as Label).text if c is Label else (c as RichTextLabel).get_parsed_text()
		var t := text.strip_edges()
		if t == "":
			var od := _cocos(c)
			var lt := str(od.get("LabelText", od.get("Text", ""))).strip_edges()
			if lt != "" and not lt.is_valid_float() and lt.length() > 1:
				_rec("d", "check", "empty text where the layout has \"%s\"" % lt.left(40), c, {"layoutText": lt.left(60)})
			continue
		if Localization.getStringForKey(t) != t:
			_rec("d", "bug", "raw localization key shown (Localization.text missing)", c, {"text": t.left(60)})
		elif keyRe.search(t) or snakeRe.search(t):
			_rec("d", "check", "looks like an untranslated key", c, {"text": t.left(60)})
		if c is Label:
			_labelFit(c as Label, t)
		elif c is RichTextLabel:
			var rt := c as RichTextLabel
			if not rt.fit_content and not rt.scroll_active and rt.get_content_height() > rt.size.y + 4:
				_rec("d", "check", "rich text taller than its box (%d > %d)" % [rt.get_content_height(), int(rt.size.y)], c,
					{"text": t.left(60)})


func _labelFit(l: Label, t: String) -> void:
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
		var lines := l.get_line_count()
		var vis := l.get_visible_line_count()
		if l.max_lines_visible < 0 and lines > vis and vis > 0:
			_rec("d", "check", "wrapped text needs %d lines, %d fit its box" % [lines, vis], l, {"text": t.left(60)})
		return
	var font := l.get_theme_font(&"font")
	var fs := l.get_theme_font_size(&"font_size")
	if l.label_settings:
		if l.label_settings.font:
			font = l.label_settings.font
		fs = l.label_settings.font_size
	var w := font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font else 0.0
	if l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		if w > l.size.x + 2:
			_rec("d", "check", "text cut: %d px wide in a %d px box" % [int(w), int(l.size.x)], l, {"text": t.left(60)})
		return
	var od := _cocos(l)
	if od.is_empty() or not LayoutProbe._truthy(od.get("IsCustomSize", false)):
		return
	var sx := float(od.get("Size", {}).get("X", 0)) * absf(l.scale.x)
	if sx > 0 and w * absf(l.scale.x) > sx + 4 and t.length() > 1:
		_rec("d", "check", "text %d px wider than the Cocos custom size %d (the JS wraps / clips it)" % [int(w), int(sx)], l,
			{"text": t.left(60)})


# ──────────────────────── e) missing images ────────────────────────

func _ruleImage() -> void:
	for ci in _items:
		if not (ci is TextureRect or ci is Sprite2D or ci is TextureButton or ci is NinePatchRect):
			continue
		if not _isVisible(ci):
			continue
		var tex: Texture2D = null
		if ci is TextureRect:
			tex = (ci as TextureRect).texture
		elif ci is Sprite2D:
			tex = (ci as Sprite2D).texture
		elif ci is TextureButton:
			tex = (ci as TextureButton).texture_normal
		else:
			tex = (ci as NinePatchRect).texture
		var hidden: bool = ci.self_modulate.a < 0.01
		if tex != null and not hidden:
			continue
		var od := _cocos(ci)
		var path := _fileDataPath(od) if not od.is_empty() else ""
		if path == "":
			continue
		var frame := ResMgr.getFrame(path.get_file())
		var why := "converter hid it (self_modulate.a = 0)" if hidden and tex != null else "no texture"
		_rec("e", "bug" if frame != null and tex == null else "check",
			"%s while the layout has %s%s" % [why, path, "" if frame else " (frame not found in ResMgr)"], ci, {"file": path})


# ──────────────────────── f) off-screen ────────────────────────

func _ruleOffscreen() -> void:
	var tmp := OS.get_user_data_dir().path_join("visual_lint_offscreen_%d.jsonl" % OS.get_process_id())
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	var probe := LayoutProbe.new("visual_lint")
	probe._offOut = tmp
	var stack: Array = [[_root, false]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var n: Node = top[0]
		var inLayout: bool = top[1]
		var path := str(n.get_meta(&"ccs_path")) if n.has_meta(&"ccs_path") else n.scene_file_path
		if path.begins_with("res://scenes/") and n is Control and (n as Control).is_visible_in_tree():
			if not inLayout:
				var owner_ := n.get_parent()
				probe.offscreen(owner_ if owner_ is Control else n, _rel(owner_ if owner_ is Control else n))
			inLayout = true
		for c in n.get_children():
			stack.append([c, inLayout])
	probe.free()
	if not FileAccess.file_exists(tmp):
		return
	for line in FileAccess.get_file_as_string(tmp).split("\n", false):
		var d = JSON.parse_string(line)
		if not d is Dictionary:
			continue
		var rec := {"step": _step, "rule": "f", "verdict": "check"}
		if d.has("overlap"):
			# a popup over the screen: its buttons over the screen's are covered by design
			var na := _root.get_node_or_null(NodePath(str(d["view"]) + "/" + str(d["overlap"][0])))
			var nb := _root.get_node_or_null(NodePath(str(d["view"]) + "/" + str(d["overlap"][1])))
			if na and nb and _popupOf(na) != _popupOf(nb):
				continue
			rec["reason"] = "buttons overlap by %d%%" % int(float(d.get("ratio", 0)) * 100)
			rec["node"] = str(d["view"]) + "/" + str(d["overlap"][0])
			rec["other"] = str(d["view"]) + "/" + str(d["overlap"][1])
		else:
			rec["reason"] = "outside the visible rect by %s (left, top, right, bottom)%s" % [str(d.get("out")),
				" fully" if d.get("full", false) else ""]
			rec["node"] = str(d["view"]) + "/" + str(d.get("node", ""))
			rec["rect"] = d.get("rect")
			if d.has("text"):
				rec["text"] = d["text"]
		rec["class"] = d.get("class", "")
		rec["layout"] = d.get("layout", "")
		_recs.append(rec)
	DirAccess.remove_absolute(tmp)
