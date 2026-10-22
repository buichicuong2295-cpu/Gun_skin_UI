## GuildLobbyUtils — helpers of the guild lobby / detail / user detail / mail views (no JS counterpart: the Cocos
## widget helpers they use: UIUtils.setContainer, Utility.getWorldPosition, meow.cc.fixTextWidth, ck.Text.setNumber,
## and calls into guild views of other groups found at runtime, so these views compile while those are stubs).
class_name GuildLobbyUtils
extends RefCounted

## UIUtils.setContainer(widget, container): the widget takes the container's size, the container (and the layout
## root) sit at the widget's top-left; the widget's origin stays the container's anchor point (pivot)
static func setContainer(w: Control, container: Control) -> void:
	var sz := container.size
	var pivot := container.pivot_offset
	container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	container.position = Vector2.ZERO
	container.size = sz
	w.size = sz
	w.custom_minimum_size = sz
	w.pivot_offset = pivot
	var root := (w as BaseNode).getRootNode() if w is BaseNode else null
	if root and root != container:
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = Vector2.ZERO
		root.size = sz


## Utility.getWorldPosition(node) seen from `target`: the node's centre in target's local coordinates
static func centerIn(node: Control, target: CanvasItem) -> Vector2:
	var g := node.get_global_transform_with_canvas() * (node.size * 0.5)
	return target.get_global_transform_with_canvas().affine_inverse() * g


## the single-line width of a label's text (Cocos Text content size)
static func textWidth(l: Label) -> float:
	if not is_instance_valid(l):
		return 0.0
	var s := l.label_settings
	var font: Font = s.font if s and s.font else l.get_theme_font(&"font")
	var fs: int = s.font_size if s else l.get_theme_font_size(&"font_size")
	return font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font else 0.0


## label.setString on a Label or a rich label (HtmlText / CustomRichText)
static func setText(n: Node, s: String) -> void:
	if not is_instance_valid(n):
		return
	if n.has_method(&"setString"):
		n.call(&"setString", s)
	elif n is Label:
		(n as Label).text = s


## ck.Text.setNumber(n): StrUtils.formatNumber (13 characters)
static func setNumber(n: Node, value: float) -> void:
	setText(n, GuildUtils.formatNumber(value))


## txt.enableShadow(color, cc.size(1, -1), 0)
static func setShadow(l: Label, color: Color) -> void:
	if not is_instance_valid(l):
		return
	var s := Utility._settings(l)
	s.shadow_color = color
	s.shadow_offset = Vector2(1, 1)
	s.shadow_size = 0


## a sprite frame on an image node, its size unchanged (UIUtils.setImageTexture)
static func setImage(n: Control, frame: String) -> void:
	UIUtils.loadTexture(n, frame)


## the guild view `className` (a class_name of another group's port) or null when it is not ported yet
static func viewClass(className: String) -> Script:
	return NotifyUtil.globalClass(className)


## ClassName.method(args...) of a guild view of another group; extra args are dropped when the (stub) method takes
## fewer; null when the class or the method does not exist
static func callStatic(className: String, method: String, args: Array = []) -> Variant:
	var cls := viewClass(className)
	if cls == null:
		return null
	for m in cls.get_script_method_list():
		if m.get("name") == method:
			var n: int = (m.get("args", []) as Array).size()
			return cls.callv(method, args.slice(0, n))
	return null


## ClassName.CONST[key] of a guild view of another group, or `fallback`
static func classConst(className: String, constName: String, key: String, fallback: Variant) -> Variant:
	var cls := viewClass(className)
	if cls == null:
		return fallback
	var c = cls.get_script_constant_map().get(constName)
	if c is Dictionary:
		return (c as Dictionary).get(key, fallback)
	return fallback


## obj.method(args...) when the object has it
static func callIf(obj: Object, method: StringName, args: Array = []) -> Variant:
	if obj != null and is_instance_valid(obj) and obj.has_method(method):
		return obj.callv(method, args)
	return null


static func isValid(o) -> bool:
	return o != null and is_instance_valid(o) and (not (o is Node) or not (o as Node).is_queued_for_deletion())
