## StrUtils — cc.formatStr (cocos2d-html5 CCCommon.js) for localized formats like "%s ăn %s được %s"
class_name StrUtils
extends RefCounted


## cc.formatStr(format, args...): each arg replaces the first "%d" / "%s" (numbers) or "%s" (others);
## an arg with no placeholder left is appended after 4 spaces, like Cocos
static func formatStr(format: String, args: Array) -> String:
	var s := format
	for a in args:
		var isNum := typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT
		var i := -1
		if isNum:
			var d := s.find("%d")
			var t := s.find("%s")
			i = d if t < 0 or (d >= 0 and d < t) else t
		else:
			i = s.find("%s")
		var v := _str(a)
		if i >= 0:
			s = s.substr(0, i) + v + s.substr(i + 2)
		else:
			s += "    " + v
	return s


## JS String(number): integers without ".0"
static func _str(a: Variant) -> String:
	if typeof(a) == TYPE_FLOAT and a == floorf(a) and absf(a) < 1e15:
		return str(int(a))
	return str(a)


## capitalizeFirst(text): upper-cases the first character, keeps the rest (accented characters too)
static func capitalizeFirst(text) -> String:
	var s := str(text) if text != null else ""
	return s.substr(0, 1).to_upper() + s.substr(1) if s.length() > 0 else s


## StrUtils.formatNumber(value, maxCharacters = 13): always comma separated ("1,234,567"), abbreviated (K/M/B/T) when
## longer than maxCharacters (meow.utils.formatNumber with useDot: the same but for the unit above T)
static func formatNumber(value: float, maxCharacters: int = 13) -> String:
	return MeowUtils.formatNumber(value, maxCharacters, true)
