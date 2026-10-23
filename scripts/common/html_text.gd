## HtmlText — ported from src/base/HtmlText.js (html2json + element layout) onto RichTextLabel's push API.
## Markup (same strings as the Cocos client / localization):
##   <font color=#FFE86B size=24 outline=#A5613F,2 shadow=#000000,1,-1 style=font.ttf>..</font>
##   <img src="#frame.png" scale=0.5 width=30 height=30/>  <br>  <strike>..</strike>   \n -> <br>
## Attribute values may be quoted or bare. Unknown tags are ignored (their text is kept).
## Differences: per-span shadow is applied to the whole label (RichTextLabel limitation, like CustomRichText);
## <li>/<ul> bullets and <custom> nodes are not drawn.
## Modes: NONE = single line, size follows the text; WRAP_WIDTH = fixed width, wraps (HARD_SIZE treated alike).
class_name HtmlText
extends RichTextLabel

enum Align { CENTER = 1, LEFT = 2, RIGHT = 3, TOP = 4, BOTTOM = 5 }  # HtmlTextAlign
enum Mode { NONE = 0, WRAP_WIDTH = 1, HARD_SIZE = 2 }  # HtmlTextMode

const OUTLINE_FACTOR := Utility.OUTLINE_FACTOR
const VOID_TAGS := ["br", "img"]

var _defaultFont: Font = null
var _defaultFontSize := 20
var _defaultFontColor := Color.WHITE
var _defaultOutlineColor = null  # Color or null
var _defaultOutlineSize := 0
var _textMode: int = Mode.NONE
var _originText := ""
var _plainText := ""
var _hAlign: int = Align.CENTER
var _vAlign: int = Align.CENTER


## new HtmlText(fontName, fontSize, hAlign, vAlign)
static func create(font_size: int = 20, h_align: int = Align.CENTER, v_align: int = Align.CENTER, font: Font = null) -> HtmlText:
	var t := HtmlText.new()
	t.bbcode_enabled = false
	t.scroll_active = false
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.clip_contents = false
	t.setDefaultFont(font if font else Utility.getDefaultFont())
	t.setDefaultFontSize(font_size)
	t.setHorizontalAlign(h_align)
	t.setVerticalAlign(v_align)
	t.setMode(Mode.NONE)
	return t


## HtmlText.createFromText(textNode, replaceOrigin): same rect, font size, colour, alignment; WRAP_WIDTH mode
static func createFromText(text_node: Label, replace_origin: bool = true) -> HtmlText:
	var ls := text_node.label_settings
	var ht := create(ls.font_size if ls else 20, _alignH(text_node.horizontal_alignment), _alignV(text_node.vertical_alignment),
		ls.font if ls and ls.font else null)
	ht.name = text_node.name
	for p in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom", "offset_left", "offset_right", "offset_top",
			"offset_bottom", "pivot_offset", "pivot_offset_ratio", "scale", "rotation", "visible", "modulate"]:
		ht.set(p, text_node.get(p))
	if ls:
		ht.setDefaultFontColor(ls.font_color)
		if ls.outline_size > 0:
			ht.setDefaultOutline(ls.outline_color, int(ls.outline_size / OUTLINE_FACTOR))
		if ls.shadow_color.a > 0 and ls.shadow_offset != Vector2.ZERO:
			ht.add_theme_color_override("font_shadow_color", ls.shadow_color)
			ht.add_theme_constant_override("shadow_offset_x", int(ls.shadow_offset.x))
			ht.add_theme_constant_override("shadow_offset_y", int(ls.shadow_offset.y))
	# JS createFromText always wraps at the label width; a layout HtmlText (csd2tscn metadata/html_text) wraps only
	# when the csd has IsCustomSize (metadata/html_wrap), otherwise it is one line (HtmlTextParser: mode NONE)
	ht.setMode(Mode.NONE if text_node.has_meta(&"html_text") and not text_node.has_meta(&"html_wrap") else Mode.WRAP_WIDTH)
	if replace_origin and text_node.get_parent():
		var parent := text_node.get_parent()
		var idx := text_node.get_index()
		parent.remove_child(text_node)
		parent.add_child(ht)
		parent.move_child(ht, idx)
		if text_node.owner:
			ht.owner = text_node.owner
		text_node.queue_free()
	ht.setString(text_node.text)
	return ht


func setDefaultFont(font: Font) -> void:
	_defaultFont = font
	if font:
		add_theme_font_override("normal_font", font)


func setDefaultFontSize(sz: int) -> void:
	_defaultFontSize = sz
	add_theme_font_size_override("normal_font_size", sz)
	_reload()


func getFontSize() -> int:
	return _defaultFontSize


func setDefaultFontColor(c: Color) -> void:
	_defaultFontColor = c
	add_theme_color_override("default_color", c)
	_reload()


func getDefaultFontColor() -> Color:
	return _defaultFontColor


func getDefaultFont() -> Font:
	return _defaultFont


## {color: Color or null, size}
func getDefaultOutline() -> Dictionary:
	return {"color": _defaultOutlineColor, "size": _defaultOutlineSize}


func setDefaultOutline(color: Color, sz: int) -> void:
	_defaultOutlineColor = color
	_defaultOutlineSize = sz
	_reload()


func setMode(mode: int, sz: Vector2 = Vector2.ZERO) -> void:
	_textMode = mode
	if mode == Mode.NONE:
		autowrap_mode = TextServer.AUTOWRAP_OFF
		fit_content = true  # the rect grows to the text, away from the aligned side
		grow_horizontal = Control.GROW_DIRECTION_END if _hAlign == Align.LEFT else 			(Control.GROW_DIRECTION_BEGIN if _hAlign == Align.RIGHT else Control.GROW_DIRECTION_BOTH)
		grow_vertical = Control.GROW_DIRECTION_BOTH
	else:
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fit_content = false
		if sz != Vector2.ZERO:
			size = sz


func getMode() -> int:
	return _textMode


func setTargetContentSize(sz: Vector2) -> void:
	size = sz


func setHorizontalAlign(h: int) -> void:
	_hAlign = h
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if h == Align.LEFT else (HORIZONTAL_ALIGNMENT_RIGHT if h == Align.RIGHT else HORIZONTAL_ALIGNMENT_CENTER)


func setVerticalAlign(v: int) -> void:
	_vAlign = v
	vertical_alignment = VERTICAL_ALIGNMENT_TOP if v == Align.TOP else (VERTICAL_ALIGNMENT_BOTTOM if v == Align.BOTTOM else VERTICAL_ALIGNMENT_CENTER)


func getRealContentSize() -> Vector2:
	return Vector2(get_content_width(), get_content_height())


func getString() -> String:
	return _originText


func getPlainString() -> String:
	return _plainText


func setString(t: String) -> void:
	_originText = t.replace("\n", "<br>")
	_reload()


func _reload() -> void:
	clear()
	_plainText = ""
	var stack: Array = []  # [{tag, pushes}]
	var pos := 0
	var src := _originText
	while pos < src.length():
		var lt := src.find("<", pos)
		if lt < 0:
			_addText(src.substr(pos), stack)
			break
		if lt > pos:
			_addText(src.substr(pos, lt - pos), stack)
		var gt := src.find(">", lt)
		if gt < 0:  # broken tag: rest is raw text
			_addText(src.substr(lt), stack)
			break
		_handleTag(src.substr(lt + 1, gt - lt - 1).strip_edges(), stack)
		pos = gt + 1
	while not stack.is_empty():
		_popEntry(stack.pop_back())


func _handleTag(inner: String, stack: Array) -> void:
	if inner.begins_with("/"):
		var close_name := inner.substr(1).strip_edges().to_lower()
		for i in range(stack.size() - 1, -1, -1):
			if stack[i]["tag"] == close_name:
				while stack.size() > i:
					_popEntry(stack.pop_back())
				return
		return
	var self_close := inner.ends_with("/")
	if self_close:
		inner = inner.substr(0, inner.length() - 1).strip_edges()
	var name_end := inner.find(" ")
	var tag := (inner if name_end < 0 else inner.substr(0, name_end)).to_lower()
	var attrs := _parseAttrs("" if name_end < 0 else inner.substr(name_end + 1))
	match tag:
		"br":
			add_text("\n")
			_plainText += "\n"
			return
		"img", "image":
			_addImage(attrs)
			return
	if self_close or tag in VOID_TAGS:
		return
	var pushes := 0
	match tag:
		"font":
			if attrs.has("style") and str(attrs["style"]).ends_with(".ttf"):
				var f := ResMgr.getFont(str(attrs["style"]).get_file())
				if f:
					push_font(f)
					pushes += 1
			if attrs.has("size"):
				push_font_size(int(attrs["size"]))
				pushes += 1
			if attrs.has("color"):
				push_color(ccColor(str(attrs["color"]), _defaultFontColor))
				pushes += 1
			if attrs.has("outline"):
				var o := str(attrs["outline"]).split(",")
				if o.size() >= 2:
					push_outline_color(ccColor(o[0].strip_edges(), Color.BLACK))
					push_outline_size(int(o[1]) * OUTLINE_FACTOR)
					pushes += 2
				elif o[0].strip_edges() == "none":
					push_outline_size(0)
					pushes += 1
			if attrs.has("shadow"):
				var sh := str(attrs["shadow"]).split(",")
				if sh.size() >= 3:
					add_theme_color_override("font_shadow_color", ccColor(sh[0].strip_edges(), Color.BLACK))
					add_theme_constant_override("shadow_offset_x", int(sh[1]))
					add_theme_constant_override("shadow_offset_y", -int(sh[2]))  # Cocos y up
		"strike", "s":
			push_strikethrough()
			pushes += 1
	stack.append({"tag": tag, "pushes": pushes, "outline": tag == "font" and attrs.has("outline")})


func _popEntry(entry: Dictionary) -> void:
	for i in entry["pushes"]:
		pop()


func _addText(t: String, stack: Array) -> void:
	t = t.replace("&lt;", "<").replace("&gt;", ">").replace("&nbsp;", " ").replace("&quot;", "\"").replace("&amp;", "&")
	if t == "":
		return
	var default_outline := _defaultOutlineColor != null and _defaultOutlineSize > 0 and not _hasOutline(stack)
	if default_outline:
		push_outline_color(_defaultOutlineColor)
		push_outline_size(_defaultOutlineSize * OUTLINE_FACTOR)
	add_text(t)
	if default_outline:
		pop()
		pop()
	_plainText += t


## a <font outline=..> is open (it overrides the default outline)
func _hasOutline(stack: Array) -> bool:
	return stack.any(func(e): return e.get("outline", false))


func _addImage(attrs: Dictionary) -> void:
	var src := str(attrs.get("src", ""))
	var tex := ResMgr.getTexture(src.trim_prefix("#"))
	if tex == null:
		push_warning("HtmlText: image not found " + src)
		return
	var s := float(attrs.get("scale", 1.0))
	var tsize := tex.get_size()
	if attrs.has("width"):
		s = float(attrs["width"]) / tsize.x
	if attrs.has("height"):
		s = float(attrs["height"]) / tsize.y
	var c := Color(1, 1, 1, float(attrs["opacity"]) / 255.0) if attrs.has("opacity") else Color.WHITE
	add_image(tex, int(tsize.x * s), int(tsize.y * s), c, INLINE_ALIGNMENT_CENTER)


## key=value / key="value" / key='value'
static func _parseAttrs(s: String) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("([A-Za-z_][\\w-]*)\\s*=\\s*(\"[^\"]*\"|'[^']*'|[^\\s\"']+)")
	for m in re.search_all(s):
		var v := m.get_string(2)
		if (v.begins_with("\"") and v.ends_with("\"")) or (v.begins_with("'") and v.ends_with("'")):
			v = v.substr(1, v.length() - 2)
		out[m.get_string(1).to_lower()] = v
	return out


static func _alignH(a: int) -> int:
	match a:
		HORIZONTAL_ALIGNMENT_LEFT: return Align.LEFT
		HORIZONTAL_ALIGNMENT_RIGHT: return Align.RIGHT
	return Align.CENTER


static func _alignV(a: int) -> int:
	match a:
		VERTICAL_ALIGNMENT_TOP: return Align.TOP
		VERTICAL_ALIGNMENT_BOTTOM: return Align.BOTTOM
	return Align.CENTER


## cc.color("#hex") = cc.hexToColor: the digits are one number, r = c >> 16, g = (c >> 8) % 256, b = c % 256
## (so "#ff00" is green, not #RGBA like Color.from_string); 8-digit values keep Godot's #RRGGBBAA reading
static func ccColor(s: String, fallback: Color) -> Color:
	var hex := s.trim_prefix("#")
	if hex.length() > 6 or not hex.is_valid_hex_number():
		return Color.from_string(s, fallback)
	var c := hex.hex_to_int()
	return Color8(c >> 16, (c >> 8) % 256, c % 256)


## HtmlText.richTextStrToHtmlStr: CustomRichText markup (<color = #x>..</color>, <size = n>, <stroke = w;#c>,
## <shadow = x;y;#c>, <image = path>scale</image>, <scale = s>) -> HtmlText markup (<font ..>, <img ..>)
static func richTextStrToHtmlStr(input: String) -> String:
	var re := RegEx.new()
	re.compile("</([^>]+)>|<([^=]+)=([^>]+)>")
	var root := {tags = {}, contents = []}
	var stack: Array = []
	var lastIndex := 0
	for m in re.search_all(input):
		var index := m.get_start()
		if index > lastIndex:
			var text := input.substr(lastIndex, index - lastIndex)
			(stack[-1].contents if not stack.is_empty() else root.contents).append(text)
		lastIndex = m.get_end()
		if m.get_string(0)[1] != "/":
			var element := {tags = {m.get_string(2).strip_edges(): m.get_string(3).strip_edges()}, contents = []}
			(stack[-1].contents if not stack.is_empty() else root.contents).append(element)
			stack.append(element)
		elif not stack.is_empty():
			stack.pop_back()
	if lastIndex < input.length():
		root.contents.append(input.substr(lastIndex))
	return _richElementToHtml(root)


static func _richElementToHtml(element) -> String:
	if element is String:
		return element
	var tags: Dictionary = element.tags
	var contents: Array = element.contents
	while contents.size() == 1 and contents[0] is Dictionary:
		var child: Dictionary = contents[0]
		tags = tags.merged(child.tags, true)
		contents = child.contents
	var openTag := ""
	var closeTag := ""
	if not tags.is_empty():
		var font: Array = []
		var img: Array = []
		for key in tags:
			var value: String = tags[key]
			match key:
				"stroke":
					var a := value.split(";")
					font.append("outline=%s,%s" % [a[1] if a.size() > 1 else "", a[0]])
				"shadow":
					var a := value.split(";")
					font.append("shadow=%s,%s,%s" % [a[2] if a.size() > 2 else "", a[0], a[1] if a.size() > 1 else ""])
				"size", "color":
					font.append(key + "=" + value)
				"image":
					img.append("src=#" + value)
					if contents.size() > 0:
						img.append("scale=" + str(contents[0]))
						contents = []
				"scale":
					img.append(key + "=" + value)
		if not font.is_empty():
			openTag = "<font " + " ".join(font) + ">"
			closeTag = "</font>"
		if not img.is_empty():
			openTag += "<img " + " ".join(img) + ">"
	var inner := ""
	for c in contents:
		inner += _richElementToHtml(c)
	return openTag + inner + closeTag
