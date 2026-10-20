## TextUtils — ported subset of src/utils/TextUtils.js (fitTextWidth; meow.cc.fixTextWidth calls it)
class_name TextUtils
extends RefCounted

const FONT_SIZE_MAX := 200


## Shrink the font so the single-line text fits targetWidth (isFitMax: also grow up to it)
static func fitTextWidth(text: Label, targetWidth: float, isFitMax: bool = false) -> void:
	if not is_instance_valid(text) or targetWidth <= 0:
		return
	var s := Utility._settings(text)
	if not text.has_meta(&"_defaultFontSize"):
		text.set_meta(&"_defaultFontSize", s.font_size)
	var curFontSize: int = text.get_meta(&"_defaultFontSize")
	s.font_size = curFontSize
	var font: Font = s.font if s.font else text.get_theme_font(&"font")
	var currentWidth := font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, curFontSize).x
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
