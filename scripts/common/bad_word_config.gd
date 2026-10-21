## BadWordConfig — src/config/BadWordConfig.js: the bad words of bad_word.json ("words") become "***"
## (case-insensitive, regex-escaped). Loaded on first use (ConfigMgr loads it at start in JS).
class_name BadWordConfig
extends RefCounted

const PATH := "res://assets/common/config/common/bad_word.json"

static var _regExp: RegEx = null
static var _loaded := false


static func init(data: Dictionary) -> void:
	_loaded = true
	_regExp = null
	var words: Array = data.get("words", [])
	if words.is_empty():
		return
	var parts := PackedStringArray()
	for w in words:
		var s := str(w)
		if s != "":
			parts.append(_escape(s))
	_regExp = RegEx.create_from_string("(?i)" + "|".join(parts))


static func _escape(s: String) -> String:
	var out := ""
	for c in s:
		out += ("\\" + c) if "-/\\^$*+?.()|[]{}".contains(c) else c
	return out


static func filterBadWord(text: String) -> String:
	if not _loaded:
		var f := FileAccess.open(PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		init(d if d is Dictionary else {})
	if _regExp == null or not _regExp.is_valid():
		return text
	return _regExp.sub(text, "***", true)
