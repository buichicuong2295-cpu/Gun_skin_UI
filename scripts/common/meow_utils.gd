## MeowUtils — ported subset of src/libs/meow/utils/utils.js (number formatting)
class_name MeowUtils
extends RefCounted


## JS Number.prototype.toString for the values the game shows (integers stay integers)
static func _numStr(v: float) -> String:
	if v == floorf(v) and absf(v) < 1e21:
		return str(int(v))
	return str(v)


## meow.utils.numberToStringWithComma: 1234567.5 -> "1,234,567.5"
static func numberToStringWithComma(num: float) -> String:
	var parts := _numStr(num).split(".")
	var ip: String = parts[0]
	var neg := ip.begins_with("-")
	if neg:
		ip = ip.substr(1)
	var out := ""
	var n := ip.length()
	for i in n:
		out += ip[i]
		var left := n - 1 - i
		if left > 0 and left % 3 == 0:
			out += ","
	parts[0] = ("-" if neg else "") + out
	return ".".join(parts)


## meow.utils.formatNumber(value, maxCharacters=4, useDot=false): abbreviates with K/M/B/T/Qa when too long
static func formatNumber(value: float, max_characters: int = 4, use_dot: bool = false) -> String:
	var s := numberToStringWithComma(value) if use_dot else _numStr(value)
	if s.length() <= max_characters:
		var money := _numStr(value)
		if not money.contains("."):
			return s
		if not use_dot:
			return money
		return numberToStringWithComma(value)
	var units := ["K", "M", "B", "T", "Qa"]
	var order := int(floor(log(value) / log(1000.0))) if value > 0 else 0
	var postfix: String = units[order - 1] if order >= 1 and order <= units.size() else ""
	var num := value / pow(1000.0, order)
	s = _numStr(num).substr(0, max_characters - 1)
	if s.ends_with("."):
		s = s.substr(0, s.length() - 1)
	if postfix != "":
		var dot := s.find(".")
		var max_len := dot + 1 + 2
		if dot >= 0 and s.length() > max_len:
			s = s.substr(0, max_len)
		s += postfix
	return s


## meow.utils.sortenString(str, maxLength, postfix)
static func sortenString(s: String, max_length: int, postfix: String = "...") -> String:
	if s == "":
		return ""
	if s.length() <= max_length:
		return s
	return s.substr(0, max_length - postfix.length()) + postfix


## meow.cc.formatName(uiText, targetWidth, maxCharacters = 12)
static func formatName(ui_text: Label, target_width: float, max_characters: int = 12) -> void:
	if ui_text == null:
		return
	ui_text.text = sortenString(ui_text.text, max_characters, "...")
	TextUtils.fitTextWidth(ui_text, target_width)
