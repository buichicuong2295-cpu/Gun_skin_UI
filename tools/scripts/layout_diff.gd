## layout_diff — compares every converted layout (scenes/content, scenes/ccs) with its Cocos Studio JSON: each node's
## anchor point (Cocos: Position in the parent's bottom-left space, through the parents' rotation / scale) against
## the Godot node's pivot point once the scene is in the tree. Reports nodes off by more than TOL px.
## Run: godot --headless --path . -s res://tools/scripts/layout_diff.gd -- <client_master dir> <report.json> [filter]
extends SceneTree

const TOL := 2.0

var _client := ""
var _report := []
var _checked := 0
var _nodes := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_client = args[0] if args.size() > 0 else "D:/project/ica/client_master"
	var out: String = args[1] if args.size() > 1 else "user://layout_diff.json"
	var filt: String = args[2] if args.size() > 2 else ""
	_run.call_deferred(out, filt)


func _run(out: String, filt: String) -> void:
	var files := []
	_collect("res://scenes/content", files)
	_collect("res://scenes/ccs", files)
	for f in files:
		if filt != "" and not f.contains(filt):
			continue
		var srcs := _sources(f)
		if srcs.is_empty():
			continue
		await _check(f, srcs)
	var fa := FileAccess.open(out, FileAccess.WRITE)
	fa.store_string(JSON.stringify({"checked": _checked, "nodes": _nodes, "files": _report}, "  "))
	fa.close()
	var bad := 0
	for r in _report:
		bad += r["diffs"].size()
	print("LAYOUT_DIFF checked=%d nodes=%d files_with_diffs=%d diffs=%d -> %s" % [_checked, _nodes, _report.size(), bad, out])
	quit()


func _collect(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_collect(dir.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".tscn"):
			out.append(dir.path_join(f))


## build_ui.py: res/content/<x>.json (res_vn overrides res) -> scenes/content/<x>.tscn;
## tools/ccs/ccs/export/<rel>.json -> scenes/ccs/<rel>.tscn, the cocosstudio/<rel>.csd when there is no JSON export.
## build_ui_subset.py --match-ccs converts some ccs layouts from the .csd although a JSON exists (the export lags behind
## the .csd the client's _ccs classes come from): both are candidates, the scene is compared with the closest one.
func _sources(tscn: String) -> Array:
	if tscn.begins_with("res://scenes/content/"):
		var rel := tscn.trim_prefix("res://scenes/content/").trim_suffix(".tscn") + ".json"
		for base in ["res_vn/content/", "res/content/"]:
			var p := _client.path_join(base + rel)
			if FileAccess.file_exists(p):
				return [p]
		return []
	var rel2 := tscn.trim_prefix("res://scenes/ccs/").trim_suffix(".tscn")
	var out := []
	# StudioX layouts (build_ui.py studiox_layouts: tools/studiox/<folder>/<x>.json -> scenes/ccs/game/<folder>/<x>.tscn)
	# replace the export JSON / .csd of the same name: when one exists, it is the only source
	if rel2.begins_with("game/"):
		var sx := _client.path_join("tools/studiox/" + rel2.trim_prefix("game/") + ".json")
		if FileAccess.file_exists(sx) and _objectData(sx) is Dictionary:
			return [sx]
	for p in [_client.path_join("tools/ccs/ccs/export/" + rel2 + ".json"), _client.path_join("tools/ccs/ccs/cocosstudio/" + rel2 + ".csd")]:
		if FileAccess.file_exists(p):
			out.append(p)
	return out


func _check(tscn: String, srcs: Array) -> void:
	var ps := load(tscn) as PackedScene
	if ps == null:
		return
	var best = null
	var counted := false
	for src in srcs:
		var od = _objectData(src)
		if not od is Dictionary:
			continue
		var root := ps.instantiate()
		if not root is Control:
			root.free()
			return
		var holder := Control.new()
		holder.size = _size(od)  # the layout's own size (a zero-size Node / Layer root is a point, as BaseNode places it)
		get_root().add_child(holder)
		holder.add_child(root)
		await process_frame
		await process_frame
		var nodes0 := _nodes
		var diffs := []
		var inv := (root as Control).get_global_transform().affine_inverse()
		# root content space: Cocos origin = bottom-left of the root
		_walk(od, root, Transform2D.IDENTITY, inv, _size(od).y, "", diffs)
		if counted:
			_nodes = nodes0  # count each scene's nodes once
		counted = true
		holder.queue_free()
		await process_frame
		if best == null or diffs.size() < best["diffs"].size():
			best = {"tscn": tscn, "json": src, "diffs": diffs}
		if diffs.is_empty():
			break
	if best == null:
		return
	_checked += 1
	if not best["diffs"].is_empty():
		_report.append(best)


## Content.Content.ObjectData of a published JSON, or of a .csd (XML) rebuilt in the JSON shape
func _objectData(src: String):
	if src.ends_with(".json"):
		var data = JSON.parse_string(FileAccess.get_file_as_string(src))
		if not data is Dictionary:
			return null
		var od = data.get("Content", {}).get("Content", {}).get("ObjectData")
		if src.contains("/tools/studiox/"):
			if not str(data.get("Version", "")).begins_with("4.") or not od is Dictionary:
				return null  # StudioxReader skips non-4.x files
			_studioxOrder(od)
		return od
	return _csdObjectData(src)


## parser.py normalize_studiox: siblings stably ordered by ZOrder (UserData "zOrder: N" wins), as the converter emits
## them (Cocos draws by local z order); the same-name dedupe (_godotNames) depends on that order
func _studioxOrder(o: Dictionary) -> void:
	var kids = o.get("Children")
	if not kids is Array:
		return
	var keyed := []
	var anyZ := false
	for i in kids.size():
		var c = kids[i]
		if not c is Dictionary:
			continue
		_studioxOrder(c)
		var z := int(c.get("ZOrder", 0))
		var m := RegEx.create_from_string("zOrder\\s*:\\s*(-?\\d+)").search(str(c.get("UserData", "")))
		if m != null:
			z = int(m.get_string(1))
		anyZ = anyZ or z != 0
		keyed.append([z, i, c])
	if not anyZ:
		return
	keyed.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	o["Children"] = keyed.map(func(k): return k[2])


## .csd: <ObjectData>/<AbstractNodeData> attributes are the JSON scalars, their sub-elements (Size, Position, Scale,
## AnchorPoint, InnerNodeSize, FileData...) the JSON dicts, <Children> the JSON list (parser.py reads both the same way)
func _csdObjectData(src: String):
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


func _size(o: Dictionary) -> Vector2:
	var s = o.get("Size", {})
	return Vector2(float(s.get("X", 0)), float(s.get("Y", 0)))


## parentT: Cocos (y up) transform of the parent's content space (its bottom-left) in the root's content space
func _walk(o: Dictionary, g: Node, parentT: Transform2D, inv: Transform2D, rootH: float, path: String, diffs: Array) -> void:
	var kids: Array = o.get("Children", []).filter(func(c): return c is Dictionary and not _isFake(c))
	var names := _godotNames(kids)
	var byName := {}
	for k in g.get_children():
		byName[str(k.name)] = k
	for i in kids.size():
		var c: Dictionary = kids[i]
		var nm: String = names[i]
		var gn: Node = byName.get(nm)
		if gn == null:
			# a Cocos node the converter did not emit (fake nodes are filtered above): the layout lost it
			diffs.append({"node": path + "/" + nm, "type": str(c.get("ctype", "")), "missing": true, "d": -1})
			continue
		if not gn is CanvasItem:
			continue
		var pos := Vector2(float(c.get("Position", {}).get("X", 0)), float(c.get("Position", {}).get("Y", 0)))
		var sz := _size(c)
		var ap := Vector2(float(c.get("AnchorPoint", {}).get("ScaleX", 0)), float(c.get("AnchorPoint", {}).get("ScaleY", 0)))
		var sc := Vector2(float(c.get("Scale", {}).get("ScaleX", 1)), float(c.get("Scale", {}).get("ScaleY", 1)))
		var rx := float(c.get("RotationSkewX", c.get("Rotation", 0)))
		var ry := float(c.get("RotationSkewY", c.get("Rotation", 0)))
		# the node's content space in root space: P * T(pos) * RS * T(-anchor * size), RS = cocos2d Node transform
		# for (RotationSkewX, RotationSkewY) (clockwise degrees, y up): x axis (cos -ry, sin -ry) * scaleX,
		# y axis (-sin -rx, cos -rx) * scaleY; rx == ry is a plain rotation. (Godot Controls cannot skew their
		# children: converter.py emits metadata/skew_rad, a shader skews only the node's own drawing.)
		var rxr := deg_to_rad(-rx)
		var ryr := deg_to_rad(-ry)
		var rs := Transform2D(Vector2(cos(ryr), sin(ryr)) * sc.x, Vector2(-sin(rxr), cos(rxr)) * sc.y, pos)
		var local := rs * Transform2D(0.0, -ap * sz)
		var nodeT := parentT * local
		var cocosPt := parentT * pos  # the anchor point (root space, y up)
		_nodes += 1
		if gn is Control and gn.visible != false:
			var gc := gn as Control
			# the anchor point at the node's current size (a label resized to its text keeps its anchor, not its pivot)
			var gp: Vector2 = inv * (gc.get_global_transform() * Vector2(gc.size.x * ap.x, gc.size.y * (1.0 - ap.y)))
			var godotPt := Vector2(gp.x, rootH - gp.y)
			var d := godotPt.distance_to(cocosPt)
			if d > TOL:
				diffs.append({"node": path + "/" + nm, "type": str(c.get("ctype", "")), "cocos": [snappedf(cocosPt.x, 0.1), snappedf(cocosPt.y, 0.1)],
					"godot": [snappedf(godotPt.x, 0.1), snappedf(godotPt.y, 0.1)], "d": snappedf(d, 0.1),
					"size": [sz.x, sz.y], "gsize": [snappedf(gc.size.x, 0.1), snappedf(gc.size.y, 0.1)], "anchor": [ap.x, ap.y]})
		var content: Node = gn.get_node_or_null(NodePath(nm + "_Content")) if gn is ScrollContainer else null
		if content != null:
			# ScrollView: converter.py puts the children in a <name>_Content Control (the scrollable area). Cocos places
			# them in the inner container (InnerNodeSize, at least the view size), its top on the view's top at scroll 0
			var isz = c.get("InnerNodeSize", {})
			var inner := Vector2(maxf(float(isz.get("Width", 0)), sz.x), maxf(float(isz.get("Height", 0)), sz.y))
			_walk(c, content, nodeT * Transform2D(0.0, Vector2(0, sz.y - inner.y)), inv, rootH, path + "/" + nm, diffs)
		else:
			# ListView / PageView children are checked at their designed positions in the view: the converter keeps
			# them so and the screens re-arrange them at runtime (ScrollList / PageView helpers), as ccui.ListView does
			_walk(c, gn, nodeT, inv, rootH, path + "/" + nm, diffs)


## parser.py _is_fake: designer-only preview nodes the converter drops
func _isFake(c: Dictionary) -> bool:
	if str(c.get("FrameEvent", "")).contains("Fake") or str(c.get("Name", "")).to_lower().contains("fake"):
		return true
	if str(c.get("ctype", "")) in ["ImageViewObjectData", "SpriteObjectData"]:
		var fd = c.get("FileData", {})
		return fd is Dictionary and str(fd.get("Path", "")).contains("/_fake/")
	return false


## the Godot names converter.py gives to these siblings: _sanitize_name, then _dedupe_sibling_names (same-name
## siblings: the last keeps the name, the earlier ones become <name>_dup<k>)
func _godotNames(kids: Array) -> Array:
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
