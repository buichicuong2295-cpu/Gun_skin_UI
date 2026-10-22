## Event36Ui — small helpers shared by the Event36 views (the JS views repeat them as private methods):
## the rendered width of a text / image (getVirtualRendererSize * scaleX), "text then icon" centring
## (_layoutIconAfterText / _layoutPlayIcon), setTouchEnabled of pressable widgets, gray of a whole subtree
## (meow.cc.setAllChildGrayScaleEnabled).
class_name Event36Ui
extends RefCounted


## getVirtualRendererSize().width * |scaleX|: a Label's text width, else the node's width
static func renderWidth(node: Control) -> float:
	if not is_instance_valid(node):
		return 0
	if node is Label:
		var l := node as Label
		var s := Utility._settings(l)
		var font: Font = s.font if s.font else l.get_theme_font(&"font")
		return font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x * absf(l.scale.x)
	return node.size.x * absf(node.scale.x)


## text + spacing + icon centred on the parent's middle (Cocos x of their anchor points); icon y = text y + offsetY
static func layoutIconAfterText(text: Control, icon: Control, spacing: float, offsetY: float) -> void:
	if not is_instance_valid(text) or not is_instance_valid(icon):
		return
	var parent := text.get_parent() as Control
	var parentWidth := parent.size.x if parent else 0.0
	var textWidth := renderWidth(text)
	var iconWidth := renderWidth(icon)
	var totalWidth := textWidth + spacing + iconWidth
	var centerX := parentWidth * 0.5 if parentWidth > 0 else EventUiUtils.getPos(text).x
	EventUiUtils.setX(text, centerX - totalWidth * 0.5 + textWidth * 0.5)
	var tp := EventUiUtils.getPos(text)
	EventUiUtils.setPos(icon, Vector2(tp.x + textWidth * 0.5 + spacing + iconWidth * 0.5, tp.y + offsetY))


## widget.setTouchEnabled(b) for a widget wired with GameUtils.initPressableWidget
static func setTouchEnabled(node: Control, enabled: bool) -> void:
	if is_instance_valid(node):
		node.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


## meow.cc.setAllChildGrayScaleEnabled(node, b): the node and every descendant drawn gray
static func setAllChildGray(node: CanvasItem, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	GameUtils.setGrayScaleEnabled(node, enabled)
	_useParentMaterial(node, enabled)


static func _useParentMaterial(node: Node, enabled: bool) -> void:
	for c in node.get_children():
		if c is CanvasItem:
			(c as CanvasItem).use_parent_material = enabled
		_useParentMaterial(c, enabled)


## a converted Label flagged HtmlText is already an HtmlText (BaseNode); a plain Label gets one in its place
static func asHtml(node: Node) -> Node:
	if node is Label:
		return HtmlText.createFromText(node as Label)
	return node


## HtmlTextBuilder.create(text).color(c).outline(oc, os).build() (attributes left out when "")
static func htmlFont(text: String, color: String = "", outlineColor: String = "", outlineSize: int = 1) -> String:
	var attrs := ""
	if outlineColor != "":
		attrs += " outline=%s,%d" % [outlineColor, outlineSize]
	if color != "":
		attrs += " color=" + color
	return "<font" + attrs + "> " + text + " </font>"


## HtmlTextBuilder.create().appendImage(src, scale).build()
static func htmlImage(src: String, scale: float = 1.0) -> String:
	var scaleAttr := " scale=" + str(scale) if scale != 1.0 else ""
	return "<font> <img src=#" + src + scaleAttr + "> </font>"


## text.setString(value) for Labels and HtmlText / CustomRichText alike
static func setText(node: Node, value) -> void:
	if not is_instance_valid(node):
		return
	if node.has_method("setString"):
		node.setString(str(value))
	elif node is Label:
		(node as Label).text = str(value)
