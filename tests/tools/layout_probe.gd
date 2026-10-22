## LayoutProbe — runtime layout check (tests/runner.tscn adds it when the env LAYOUT_PROBE=1). Every 0.5 s and at the
## end it scans the tree for layouts built by BaseNode.syncAllChild (meta "ccs_path" on the layout root) and compares
## each visible node's anchor point with the Cocos JSON of that layout (same rules as tools/scripts/layout_diff.gd).
## A difference here is a node the game code moved (or a converter bug): check it against the JS code.
## Output: one JSON line per new (layout, node) difference, appended to env LAYOUT_PROBE_OUT (default user://layout_probe.jsonl).
class_name LayoutProbe
extends Node

const TOL := 2.0
const CLIENT := "D:/project/ica/client_master"

var _seen := {}
var _json := {}
var _out := ""
var _test := ""
var _t := 0.0


static func enabled() -> bool:
	return OS.get_environment("LAYOUT_PROBE") == "1"


func _init(testPath: String = "") -> void:
	_test = testPath
	_out = OS.get_environment("LAYOUT_PROBE_OUT")
	if _out == "":
		_out = "user://layout_probe.jsonl"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(dt: float) -> void:
	_t += dt
	if _t >= 0.5:
		_t = 0
		scan()


## scan(): every layout root in the tree
func scan() -> void:
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		# layout roots (syncAllChild) and the layouts nested in them (Cocos ProjectNodes: instanced sub-scenes)
		var path := str(n.get_meta(&"ccs_path")) if n.has_meta(&"ccs_path") else n.scene_file_path
		if path.begins_with("res://scenes/") and n is Control and (n as Control).is_visible_in_tree():
			_check(n as Control, path)
		for c in n.get_children():
			stack.append(c)


## the Cocos sources of a scene: res(_vn)/content JSON, or the ccs export JSON and the .csd (the export lags behind
## some .csd and build_ui_subset.py --match-ccs converts those from the .csd: _check keeps the closer one)
func _sources(tscn: String) -> Array:
	if tscn.begins_with("res://scenes/content/"):
		var rel := tscn.trim_prefix("res://scenes/content/").trim_suffix(".tscn") + ".json"
		for base in ["res_vn/content/", "res/content/"]:
			var p := CLIENT.path_join(base + rel)
			if FileAccess.file_exists(p):
				return [p]
		return []
	if tscn.begins_with("res://scenes/ccs/"):
		var rel := tscn.trim_prefix("res://scenes/ccs/").trim_suffix(".tscn")
		var out := []
		for p in [CLIENT.path_join("tools/ccs/ccs/export/" + rel + ".json"), CLIENT.path_join("tools/ccs/ccs/cocosstudio/" + rel + ".csd")]:
			if FileAccess.file_exists(p):
				out.append(p)
		return out
	return []


func _objectDatas(tscn: String) -> Array:
	if _json.has(tscn):
		return _json[tscn]
	var ods := []
	for src in _sources(tscn):
		var od = null
		if src.ends_with(".csd"):
			od = _csdObjectData(src)
		else:
			var data = JSON.parse_string(FileAccess.get_file_as_string(src))
			if data is Dictionary:
				od = data.get("Content", {}).get("Content", {}).get("ObjectData")
		if od is Dictionary:
			ods.append(od)
	_json[tscn] = ods
	return ods


func _check(root: Control, tscn: String) -> void:
	var ods := _objectDatas(tscn)
	if ods.is_empty():
		return
	if not _seen.has(tscn):  # coverage: one {"seen"} line per layout the test showed
		_seen[tscn] = true
		_emit({"test": _test, "seen": tscn})
	var inv := root.get_global_transform().affine_inverse()
	var owner_ := root.get_parent()
	var ownerName: String = owner_.get_script().resource_path.get_file() if owner_ and owner_.get_script() else str(owner_.name if owner_ else "")
	# ccui doLayout only runs when BaseNode stretched the layout to the screen (setContentSize + doLayout); a parent
	# resized later by the code (a texture load, setContentSize) does not move percent / edge children in this port's JS
	var best = null
	for od in ods:
		var stretched := not root.size.is_equal_approx(Vector2(float(od.get("Size", {}).get("X", 0)), float(od.get("Size", {}).get("Y", 0))))
		var recs := []
		_walk(od, root, Transform2D.IDENTITY, inv, root.size.y, "", tscn, ownerName, root.size, stretched, recs)
		if best == null or recs.size() < best.size():
			best = recs
	for rec in best:
		var key: String = tscn + str(rec["node"])
		if not _seen.has(key):
			_seen[key] = true
			_emit(rec)


## ccui.LayoutComponent.refreshLayout: a child's size / anchor position once its parent is resized (setContentSize +
## doLayout, BaseNode stretches >= 640x1136 layouts to the screen). Edge None keeps the distance to the left / bottom.
static func _layoutChild(c: Dictionary, parentNew: Vector2, parentOld: Vector2) -> Array:
	var pos := Vector2(float(c.get("Position", {}).get("X", 0)), float(c.get("Position", {}).get("Y", 0)))
	var s = c.get("Size", {})
	var sz := Vector2(float(s.get("X", 0)), float(s.get("Y", 0)))
	if parentNew.is_equal_approx(parentOld):
		return [pos, sz]
	var ap := Vector2(float(c.get("AnchorPoint", {}).get("ScaleX", 0)), float(c.get("AnchorPoint", {}).get("ScaleY", 0)))
	var pre = c.get("PrePosition", {})
	var preS = c.get("PreSize", {})
	var lm := float(c.get("LeftMargin", 0))
	var rm := float(c.get("RightMargin", 0))
	var tm := float(c.get("TopMargin", 0))
	var bm := float(c.get("BottomMargin", 0))
	var he := str(c.get("HorizontalEdge", ""))
	var ve := str(c.get("VerticalEdge", ""))
	if _truthy(c.get("PercentWidthEnabled", false)):
		sz.x = float(preS.get("X", 0)) * parentNew.x
	elif he == "BothEdge" and _truthy(c.get("StretchWidthEnable", false)):
		sz.x = parentNew.x - lm - rm
	if _truthy(c.get("PercentHeightEnabled", false)):
		sz.y = float(preS.get("Y", 0)) * parentNew.y
	elif ve == "BothEdge" and _truthy(c.get("StretchHeightEnable", false)):
		sz.y = parentNew.y - tm - bm
	if _truthy(c.get("PositionPercentXEnabled", false)):
		pos.x = float(pre.get("X", 0)) * parentNew.x
	elif he == "RightEdge":
		pos.x = parentNew.x - rm - (1.0 - ap.x) * sz.x
	elif he == "LeftEdge" or he == "BothEdge":
		pos.x = lm + ap.x * sz.x
	if _truthy(c.get("PositionPercentYEnabled", false)):
		pos.y = float(pre.get("Y", 0)) * parentNew.y
	elif ve == "TopEdge":
		pos.y = parentNew.y - tm - (1.0 - ap.y) * sz.y
	elif ve == "BottomEdge" or ve == "BothEdge":
		pos.y = bm + ap.y * sz.y
	return [pos, sz]


func _walk(o: Dictionary, g: Node, parentT: Transform2D, inv: Transform2D, rootH: float, path: String, tscn: String,
		ownerName: String, parentNew: Vector2 = Vector2.ZERO, stretched: bool = false, recs: Array = []) -> void:
	var s0 = o.get("Size", {})
	var parentOld := Vector2(float(s0.get("X", 0)), float(s0.get("Y", 0)))
	if parentNew == Vector2.ZERO or not stretched:
		parentNew = parentOld if not (g is Control) or stretched else (g as Control).size
	# an auto-size ccui.Text gets its size from the font renderer when its string is set, and LayoutComponent
	# .setPositionPercentX/Y puts a percent child at parent.width/height * percent of that real size
	# (UILayoutComponent.js:175-182): its children follow the text's measured size, not the designer's
	var autoText: bool = str(o.get("ctype", "")) == "TextObjectData" and not _truthy(o.get("IsCustomSize", false)) \
		and g is Control
	if autoText:
		parentNew = (g as Control).size
	# a Sprite2D parent draws centred on its origin: its children's Cocos space starts at its texture's bottom-left
	var spriteOrigin := Vector2.ZERO
	var inSprite := false
	if g is Sprite2D and (g as Sprite2D).texture and (g as Sprite2D).centered:
		var ts := (g as Sprite2D).texture.get_size()
		# its offset (a Cocos anchor point other than the centre) moves the texture, so the children's origin too
		spriteOrigin = Vector2(-ts.x * 0.5, ts.y * 0.5) + (g as Sprite2D).offset
		inSprite = true
		parentNew = ts
	var kids: Array = o.get("Children", []).filter(func(c): return c is Dictionary and not _isFake(c))
	var names := _godotNames(kids)
	var byName := {}
	for k in g.get_children():
		byName[str(k.name)] = k
	for i in kids.size():
		var c: Dictionary = kids[i]
		var nm: String = names[i]
		var gn: Node = byName.get(nm)
		if gn == null or not gn is CanvasItem:
			continue
		var lay := _layoutChild(c, parentNew, parentOld) if stretched or autoText else _layoutChild(c, parentOld, parentOld)
		var pos: Vector2 = lay[0]
		var sz: Vector2 = lay[1]
		var ap := Vector2(float(c.get("AnchorPoint", {}).get("ScaleX", 0)), float(c.get("AnchorPoint", {}).get("ScaleY", 0)))
		var p2 := path + "/" + nm
		var gSize := sz
		if gn is Control and (gn as Control).is_visible_in_tree():
			# parent-local: the anchor point in the parent's content space (Cocos y up from its bottom-left), so a parent
			# the code moved / turned does not flag its children; only what the code did to this node shows
			var gc := gn as Control
			gSize = gc.size
			var lp: Vector2 = gc.get_transform() * Vector2(gc.size.x * ap.x, gc.size.y * (1.0 - ap.y))
			var godotPt := Vector2(lp.x, parentNew.y - lp.y)
			if inSprite:
				godotPt = Vector2(lp.x - spriteOrigin.x, spriteOrigin.y - lp.y)
			var d := godotPt.distance_to(pos)
			if d > TOL:
				recs.append({"test": _test, "layout": tscn, "owner": ownerName, "node": p2, "type": str(c.get("ctype", "")),
					"cocos": [snappedf(pos.x, 0.1), snappedf(pos.y, 0.1)],
					"godot": [snappedf(godotPt.x, 0.1), snappedf(godotPt.y, 0.1)], "d": snappedf(d, 0.1)})
		_walk(c, gn, parentT, inv, rootH, p2, tscn, ownerName, gSize if gn is Control else sz, stretched, recs)


func _emit(rec: Dictionary) -> void:
	var f := FileAccess.open(_out, FileAccess.READ_WRITE if FileAccess.file_exists(_out) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify(rec))
	f.close()


## parser.py _is_fake: designer-only preview nodes the converter drops (same as tools/scripts/layout_diff.gd)
static func _isFake(c: Dictionary) -> bool:
	if str(c.get("FrameEvent", "")).contains("Fake") or str(c.get("Name", "")).to_lower().contains("fake"):
		return true
	if str(c.get("ctype", "")) in ["ImageViewObjectData", "SpriteObjectData"]:
		var fd = c.get("FileData", {})
		return fd is Dictionary and str(fd.get("Path", "")).contains("/_fake/")
	return false


## converter.py names: _sanitize_name, then same-name siblings: the last keeps the name, earlier ones <name>_dup<k>
static func _godotNames(kids: Array) -> Array:
	var names := []
	var groups := {}
	for c in kids:
		var nm := str(c.get("Name", ""))
		nm = "Node" if nm == "" else nm.replace("/", "_").replace(".", "_").replace(" ", "_")
		names.append(nm)
		if not groups.has(nm):
			groups[nm] = []
		groups[nm].append(names.size() - 1)
	var taken := {}
	for nm in groups:
		taken[nm] = true
	for nm in groups:
		var idx: Array = groups[nm]
		var k := 0
		for j in idx.size() - 1:
			k += 1
			while taken.has("%s_dup%d" % [nm, k]):
				k += 1
			names[idx[j]] = "%s_dup%d" % [nm, k]
			taken[names[idx[j]]] = true
	return names


## .csd: <ObjectData>/<AbstractNodeData> attributes are the JSON scalars, their sub-elements (Size, Position, Scale,
## AnchorPoint, InnerNodeSize, FileData...) the JSON dicts, <Children> the JSON list (parser.py reads both the same way)
static func _csdObjectData(src: String):
	var xp := XMLParser.new()
	if xp.open(src) != OK:
		return null
	var stack := []  # [tag, Dictionary or Array or null]
	var root = null
	while xp.read() == OK:
		var t := xp.get_node_type()
		if t == XMLParser.NODE_ELEMENT:
			var tag := xp.get_node_name()
			var attrs := {}
			for i in xp.get_attribute_count():
				attrs[xp.get_attribute_name(i)] = xp.get_attribute_value(i)
			var top = stack.back()[1] if not stack.is_empty() else null
			var item = null
			if tag == "ObjectData" and root == null and stack.size() >= 2 and stack[-1][0] == "Content" and stack[-2][0] == "Content":
				item = attrs
				root = item
			elif tag == "AbstractNodeData" and top is Array:
				item = attrs
				top.append(item)
			elif tag == "Children" and top is Dictionary:
				item = []
				top["Children"] = item
			elif top is Dictionary:
				top[tag] = attrs
				item = null
			if not xp.is_empty():
				stack.append([tag, item])
		elif t == XMLParser.NODE_ELEMENT_END:
			stack.pop_back()
	return root


## a JSON bool, or a .csd attribute string ("True" / "False")
static func _truthy(v) -> bool:
	return (v is bool and v) or (v is String and v.to_lower() == "true")
