## TextUtils — ported subset of src/utils/TextUtils.js (fitTextWidth; meow.cc.fixTextWidth calls it)
class_name TextUtils
extends RefCounted

const FONT_SIZE_MAX := 200


## Shrink the font so the text's widest line fits targetWidth (isFitMax: also grow up to it)
static func fitTextWidth(text: Label, targetWidth: float, isFitMax: bool = false) -> void:
	if not is_instance_valid(text) or targetWidth <= 0:
		return
	var s := Utility._settings(text)
	if not text.has_meta(&"_defaultFontSize"):
		text.set_meta(&"_defaultFontSize", s.font_size)
	var curFontSize: int = text.get_meta(&"_defaultFontSize")
	s.font_size = curFontSize
	var font: Font = s.font if s.font else text.get_theme_font(&"font")
	# getVirtualRendererSize().width: the widest line (get_string_size adds up the lines of a multi-line text)
	var currentWidth := font.get_multiline_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, curFontSize).x
	if currentWidth <= 0 or (not isFitMax and targetWidth >= currentWidth):
		return
	var fontSize := curFontSize * (targetWidth / currentWidth)
	if fontSize > FONT_SIZE_MAX:
		push_error("[TextUtils.fitTextWidth] font size %s > FONT_SIZE_MAX" % fontSize)
		return
	s.font_size = floori(fontSize)


## meow.cc.adjustFontSizeWithArea(text, size) -> TextUtils.fitTextCustomSizeMultipleLine:
## shrink the font 1 px at a time until the text wrapped at size.x is not taller than size.y
## (starts from the label's default size each call)
static func adjustFontSizeWithArea(text: Label, area: Vector2) -> void:
	if not is_instance_valid(text) or area == Vector2.ZERO:
		return
	var s := Utility._settings(text)
	if not text.has_meta(&"_defaultFontSize"):
		text.set_meta(&"_defaultFontSize", s.font_size)
	var fontSize: int = text.get_meta(&"_defaultFontSize")
	var font: Font = s.font if s.font else text.get_theme_font(&"font")
	while fontSize > 0:
		var h := font.get_multiline_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, area.x, fontSize).y
		if h <= area.y:
			break
		fontSize -= 1
	s.font_size = fontSize


## the label's font size before any fit (ck.Text __defaultFontSize; the layout's FontSize, BaseNode stores it)
static func defaultFontSize(text: Label) -> int:
	if not text.has_meta(&"_defaultFontSize"):
		var s := text.label_settings
		text.set_meta(&"_defaultFontSize", s.font_size if s else Utility._settings(text).font_size)
	return text.get_meta(&"_defaultFontSize")


static func _font(text: Label) -> Font:
	var s := text.label_settings
	return s.font if s and s.font else text.get_theme_font(&"font")


## single-line renderer width of value at fontSize (the widest line when it has "\n"): getVirtualRendererSize().width
static func textWidth(text: Label, value: String, fontSize: int) -> float:
	if value.is_empty() or fontSize <= 0:
		return 0.0
	return _font(text).get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fontSize).x


## height of value wrapped at width (Cocos setTextAreaSize(width, 0)), with the label's line spacing
static func wrappedHeight(text: Label, value: String, width: float, fontSize: int) -> float:
	var font := _font(text)
	var lineH := font.get_height(fontSize)
	if value.is_empty() or lineH <= 0:
		return 0.0
	var h := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, width, fontSize, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	var lines := maxi(1, roundi(h / lineH))
	var spacing := text.label_settings.line_spacing if text.label_settings else 0.0
	return lines * lineH + (lines - 1) * spacing


## TextUtils.fitTextCustomSizeSingleLine(text, isFitMax, virtualRendererSize): shrink the font (from its current size)
## so the one-line text fits the label's custom width. rendererWidth: the width to fit instead of the text's own
## (fitTextCustomSizeMultipleLine passes its longest word's); the extra -1 checks of the JS are kept.
static func fitTextCustomSizeSingleLine(text: Label, isFitMax: bool = false, rendererWidth: float = -1.0) -> void:
	if not is_instance_valid(text):
		return
	var s := Utility._settings(text)
	var curFontSize := s.font_size
	var contentW := text.size.x
	var vw := rendererWidth if rendererWidth >= 0 else textWidth(text, text.text, curFontSize)
	if vw <= 0 or contentW <= 0:
		return
	if not isFitMax and contentW > vw + 0.2:
		return
	var fontSize := curFontSize * (contentW / vw)
	if absf(contentW - vw) < 0.2:
		fontSize -= 1
	var size := floori(fontSize)
	if size > FONT_SIZE_MAX:
		push_warning("[TextUtils.fitTextCustomSizeSingleLine] font size %s > FONT_SIZE_MAX" % size)
		return
	if textWidth(text, text.text, size) + 0.2 > contentW:
		size -= 1
	s.font_size = maxi(size, 1)


## TextUtils.fitTextCustomSizeMultipleLine(text): the font shrinks 1 px at a time until the text wrapped at the label's
## width is not taller than the label, then its longest word must fit the width on one line
static func fitTextCustomSizeMultipleLine(text: Label) -> void:
	if not is_instance_valid(text) or text.size.x <= 0:
		return
	var s := Utility._settings(text)
	var fontSize := s.font_size
	var area := text.size
	while fontSize > 0 and wrappedHeight(text, text.text, area.x, fontSize) > area.y:
		fontSize -= 1
	s.font_size = maxi(fontSize, 1)
	var longest := ""
	for w in text.text.replace("\n", " ").split(" "):
		if w.length() > longest.length():
			longest = w
	fitTextCustomSizeSingleLine(text, false, textWidth(text, longest, s.font_size))


## TextUtils.fitTextEllipsis(text, maxWidth, ellipsisStr): the longest prefix of the text that fits maxWidth with
## ellipsisStr appended (binary search, the JS keeps one character less: substring(0, low - 1)). Returns the new string
## (the label's text when it fits); a ck.Text sets it without re-running its fits (setCCUITextString).
static func ellipsisString(text: Label, value: String, maxWidth: float, ellipsisStr: String = "...") -> String:
	if not is_instance_valid(text) or maxWidth <= 0:
		return value
	var fontSize := Utility._settings(text).font_size
	if textWidth(text, value, fontSize) <= maxWidth:
		return value
	var low := 0
	var high := value.length()
	while low < high:
		var mid := (low + high) / 2
		if textWidth(text, value.substr(0, mid) + ellipsisStr, fontSize) <= maxWidth:
			low = mid + 1
		else:
			high = mid
	return value.substr(0, maxi(low - 1, 0)) + ellipsisStr


static func fitTextEllipsis(text: Label, maxWidth: float, ellipsisStr: String = "...") -> void:
	if not is_instance_valid(text):
		return
	var t := ellipsisString(text, text.text, maxWidth, ellipsisStr)
	if t != text.text:
		text.set_text(t)
