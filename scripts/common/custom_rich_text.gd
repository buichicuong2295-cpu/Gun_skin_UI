## CustomRichText — ported from src/base/RichText.js (CustomRichTextExtend, CustomRichText.create/createFromText)
## Same markup as the Cocos client, rendered with RichTextLabel BBCode:
##   <color = #FFC800>..</color>  <size = 24>..</size>  <font = x>..</font>  <opacity = 128>..</opacity>
##   <stroke = 2;#000000>..</stroke>  <shadow = x;y;#color;size>..</shadow>  <image = name.png>0.5</image>
##   @_greater@ / @_lower@ -> > / <
## The tag walk is a line-by-line port of CustomRichTextExtend.setString, including its quirk: nested tags merge their
## attributes into one element and only the last text segment before the outermost closing tag is drawn.
## Differences: per-span shadow is not supported by RichTextLabel; the first shadowed span's shadow is applied to the
## whole label (strings in the game use one style per label).
class_name CustomRichText
extends RichTextLabel

enum Align { LEFT = 0, RIGHT = 1, CENTER = 2, JUSTIFIED = 3, TOP = 4, MIDDLE = 5, BOTTOM = 6 }  # RichTextAlignment
const OUTLINE_FACTOR := Utility.OUTLINE_FACTOR

var _font: Font = null
var _size: int = 20
var _color := Color.WHITE
var _originalStr := ""
var _innerString := ""
var _bb := ""
var _autoHeight := false


## CustomRichText.create(text, size, defFont, defSize, defColor, defAlignHorizontal, defAlignVertical)
static func create(text: String = "", sz: Vector2 = Vector2(500, 200), def_font: Font = null, def_size: int = 20,
		def_color: Color = Color.WHITE, align_h: int = Align.CENTER, align_v: int = Align.MIDDLE) -> CustomRichText:
	var label := CustomRichText.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_contents = false  # a Cocos RichText never clips: the outline of right-aligned text passes its box
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size = sz
	label._autoHeight = sz.y <= 0
	label.fit_content = label._autoHeight
	label.setDefaultFont(def_font if def_font else Utility.getDefaultFont())  # defFont: fonts/gc.DEFAULT_FONT
	label.setDefaultColor(def_color)
	label.setDefaultSize(def_size)
	label.setDefaultAlignHorizontal(align_h)
	label.setDefaultAlignVertical(align_v)
	label.setString(text)
	return label


## CustomRichText.createFromText(textNode, replaceOrigin): same rect, size, colour and alignment as the Label, in
## fr.ClientConfig.getFontDefault() (font_default_bold) whatever the Text's font: the layout Text has none, Godot's
## fallback font drew the pegasus accumulated gold thin
static func createFromText(text_node: Label, replace_origin: bool = true) -> CustomRichText:
	var ls := text_node.label_settings
	var fsize := ls.font_size if ls else 20
	var color := ls.font_color if ls else Color.WHITE
	var rt := create(text_node.text, text_node.size, Utility.getDefaultFont(), fsize, color,
		_alignFromLabelH(text_node.horizontal_alignment), _alignFromLabelV(text_node.vertical_alignment))
	rt.name = text_node.name
	rt.anchor_left = text_node.anchor_left
	rt.anchor_right = text_node.anchor_right
	rt.anchor_top = text_node.anchor_top
	rt.anchor_bottom = text_node.anchor_bottom
	rt.offset_left = text_node.offset_left
	rt.offset_right = text_node.offset_right
	rt.offset_top = text_node.offset_top
	rt.offset_bottom = text_node.offset_bottom
	rt.pivot_offset = text_node.pivot_offset
	rt.pivot_offset_ratio = text_node.pivot_offset_ratio  # a turned / scaled Text's anchor (csd2tscn)
	rt.scale = text_node.scale
	rt.rotation = text_node.rotation
	rt.visible = text_node.visible
	rt.modulate = text_node.modulate
	if ls and ls.outline_size > 0:
		rt.add_theme_constant_override("outline_size", ls.outline_size)
		rt.add_theme_color_override("font_outline_color", ls.outline_color)
	if replace_origin and text_node.get_parent():
		var parent := text_node.get_parent()
		var idx := text_node.get_index()
		parent.remove_child(text_node)
		text_node.queue_free()
		parent.add_child(rt)
		parent.move_child(rt, idx)
		if text_node.owner:
			rt.owner = text_node.owner
	return rt


func getFontSize() -> int:
	return _size


func setDefaultFont(font: Font) -> void:
	_font = font
	if font:
		add_theme_font_override("normal_font", font)


func setDefaultSize(sz: int) -> void:
	_size = sz
	add_theme_font_size_override("normal_font_size", sz)


func setDefaultColor(c: Color) -> void:
	_color = c
	add_theme_color_override("default_color", c)


func setDefaultAlignHorizontal(v: int) -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if v == Align.RIGHT else (HORIZONTAL_ALIGNMENT_CENTER if v == Align.CENTER else HORIZONTAL_ALIGNMENT_LEFT)


func setDefaultAlignVertical(v: int) -> void:
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if v == Align.BOTTOM else (VERTICAL_ALIGNMENT_CENTER if v == Align.MIDDLE else VERTICAL_ALIGNMENT_TOP)


func getInnerString() -> String:
	return _innerString


func reformat() -> void:
	setString(_originalStr)


## setString: CustomRichTextExtend.setString tag walk
func setString(t: String) -> void:
	_originalStr = t
	_innerString = ""
	_bb = ""
	# 1) split before every "<" (except at position 0)
	var split_arr: Array[String] = []
	var tmp := t
	while true:
		var i1 := tmp.find("<")
		if i1 == 0:
			i1 = tmp.find("<", 1)
		if i1 < 0:
			split_arr.append(tmp)
			break
		split_arr.append(tmp.substr(0, i1))
		tmp = tmp.substr(i1)
	# 2) split tags from the text that follows them
	var parts: Array[String] = []
	for s in split_arr:
		var gi := s.find(">")
		if gi < 0:
			parts.append(s)
			continue
		parts.append(s.substr(0, gi + 1))
		if gi + 1 < s.length():
			parts.append(s.substr(gi + 1))
	# 3) walk
	var init := false
	var obj := {}
	var num_tag := 0
	var is_img := false
	for p in parts:
		if not init:
			num_tag = 0
			obj = {}
			init = true
		if not p.contains("</") and not p.contains("<"):
			if is_img:
				obj["scale"] = p
			else:
				obj["text"] = p
			if num_tag == 0:
				if obj.has("text") and obj["text"] != null:
					_appendText(_unescape(obj["text"]), obj)
				init = false
			continue
		if not p.contains("</") and p.contains("<"):
			num_tag += 1
			var kv := _parseTag(p)
			obj[kv[0]] = kv[1]
			is_img = kv[0] == "image"
			if is_img and obj.get("text") != null:
				_appendStyled(_unescape(obj["text"]), obj)
				obj["text"] = null
			continue
		if p.contains("</"):
			num_tag -= 1
			if obj.get("image") != null:
				_appendImage(obj["image"], obj.get("scale"), obj)
				obj["scale"] = null
				obj["image"] = null
				is_img = false
				continue
			if num_tag <= 0:
				if obj.get("text") != null:
					_appendStyled(_unescape(obj["text"]), obj)
					obj["text"] = null
				init = false
	text = _bb


## tag "<name = value>" in any of the spacing variants handled by JS -> [name, value]
static func _parseTag(tag: String) -> Array:
	var eq := tag.find("=")
	var end := tag.find(">")
	if eq < 0:
		return [tag.substr(1, end - 1).strip_edges(), ""]
	return [tag.substr(1, eq - 1).strip_edges(), tag.substr(eq + 1, end - eq - 1).strip_edges()]


static func _unescape(s: String) -> String:
	return s.replace("@_greater@", ">").replace("@_lower@", "<")


static func _escapeBB(s: String) -> String:
	return s.replace("[", "[lb]")


func _appendText(s: String, _obj: Dictionary) -> void:
	if s == "":
		return
	_innerString += s
	_bb += _escapeBB(s)


## appendText / appendTextWithFontDefinition with the element's color, size, opacity, stroke and shadow
func _appendStyled(s: String, obj: Dictionary) -> void:
	if s == "":
		return
	_innerString += s
	var open := ""
	var close := ""
	var color := _color
	if obj.get("color") != null and str(obj["color"]) != "":
		color = Color.html(str(obj["color"]))
	if obj.get("opacity") != null:
		color.a = float(obj["opacity"]) / 255.0
	if color != _color:
		open += "[color=#%s]" % color.to_html(color.a < 1.0)
		close = "[/color]" + close
	if obj.get("size") != null:
		open += "[font_size=%d]" % int(obj["size"])
		close = "[/font_size]" + close
	if obj.get("stroke") != null:
		var st := str(obj["stroke"]).split(";")
		var ssize := int(st[0]) if st.size() > 0 and st[0] != "" else 1
		var scolor := Color.html(st[1]) if st.size() > 1 else Color.BLACK
		open += "[outline_size=%d][outline_color=#%s]" % [ssize * OUTLINE_FACTOR, scolor.to_html(false)]
		close = "[/outline_color][/outline_size]" + close
	if obj.get("shadow") != null and not has_theme_color_override("font_shadow_color"):
		var sh := str(obj["shadow"]).split(";")
		var ox := float(sh[0]) if sh.size() > 0 else 0.0
		var oy := float(sh[1]) if sh.size() > 1 else -2.0
		add_theme_color_override("font_shadow_color", Color.html(sh[2]) if sh.size() > 2 else Color.BLACK)
		add_theme_constant_override("shadow_offset_x", int(ox))
		add_theme_constant_override("shadow_offset_y", int(-oy))  # Cocos y up
	_bb += open + _escapeBB(s) + close


## appendImage / appendImageWithScale (scale relative to the texture size)
func _appendImage(path: String, scale_v: Variant, _obj: Dictionary) -> void:
	var p := ResMgr.getTexturePath(path)
	if p == "":
		push_warning("CustomRichText: image not found " + path)
		return
	var tex := load(p) as Texture2D
	var sc := float(scale_v) if scale_v != null and str(scale_v) != "" else 1.0
	var sz := tex.get_size() * sc
	_bb += "[img width=%d height=%d]%s[/img]" % [int(sz.x), int(sz.y), p]


static func _alignFromLabelH(a: int) -> int:
	match a:
		HORIZONTAL_ALIGNMENT_RIGHT:
			return Align.RIGHT
		HORIZONTAL_ALIGNMENT_CENTER:
			return Align.CENTER
	return Align.LEFT


static func _alignFromLabelV(a: int) -> int:
	match a:
		VERTICAL_ALIGNMENT_BOTTOM:
			return Align.BOTTOM
		VERTICAL_ALIGNMENT_CENTER:
			return Align.MIDDLE
	return Align.TOP
