## CKText — the auto-fit part of ck.Text (src/ui/CKText.js) for layout labels.
## ccs-parser CKTextParser.parseFitCustomSize turns a ck.Text's UserData into autoFitSingleLine() / autoFitMultipleLine() /
## autoFitTextWidth(true, N) / autoFitEllipsis(true, str) (the first one of these, in that order); the published-layout
## loader (timelineParser-2.x initText) does autoFitSingleLine / autoFitMultipleLine for ck.Text too. ck.Text.setString
## then re-runs every enabled fit from the default font size (setDefaultFontSize) each time the string changes.
## csd2tscn writes the flags as metadata/ck_fit ("single", "multiple", "width:330", "ellipsis:..." - comma separated);
## BaseNode._collect attaches this script to such a Label (CKText.attach): `label.text = x` then runs the fits like
## setString (a Label script's _set sees the assignment). The default size is the TextUtils meta _defaultFontSize, so
## a view that also calls TextUtils.fitTextWidth on the label starts from the same size (both fits stay idempotent).
class_name CKText
extends Label

var _fitSingleLine := false
var _fitMultipleLine := false
var _maxTextWidth := -1.0  # autoFitTextWidth: > 0 when on
var _ellipsis := false
var _ellipsisStr := "..."
var _originalText := ""
var _fitWidthDone := -1.0  # the width the fits last ran for (_onResized)


## the Label from the layout gets this script (its properties and metadata stay) and its first fit
static func attach(label: Label) -> CKText:
	var fits: String = label.get_meta(&"ck_fit", "")
	TextUtils.defaultFontSize(label)  # before any fit: the layout's size
	label.set_script(load("res://scripts/common/ck_text.gd"))
	var t := label as CKText
	for f in fits.split(",", false):
		var kv := f.strip_edges().split(":", true, 1)
		match kv[0]:
			"single":
				t._fitSingleLine = true
			"multiple":
				t._fitMultipleLine = true
			"width":
				var w := float(kv[1]) if kv.size() > 1 else -1.0
				# autoFitTextWidth(true, -1): this.width (the custom width; 0 for an auto-size text: never fits)
				t._maxTextWidth = w if w > 0 else (t.size.x if t.get_meta(&"ck_custom_size", false) else -1.0)
			"ellipsis":
				t._ellipsis = true
				if kv.size() > 1 and kv[1] != "" and kv[1] != "undefined":
					t._ellipsisStr = kv[1]
	t.setString(t.text)
	# a custom-size text anchored by percent has no width until its parent is laid out (out of the tree its size is
	# its minimum): the first fit shrank the font to 1 (Prophecy roll button). The Cocos text has its size from the
	# start; here the fits run again once the real size is known.
	if t.get_meta(&"ck_custom_size", false) and not t.resized.is_connected(t._onResized):  # attach runs twice on adopted layouts
		t.resized.connect(t._onResized)
	return t


## Label.text = x goes through _set while a script is attached (set_text() does not): ck.Text.setString
func _set(property: StringName, value: Variant) -> bool:
	if property == &"text":
		setString(str(value))
		return true
	return false


func setString(t: String) -> void:
	set_text(t)
	_originalText = t
	_fitSingle()
	_fitMultiple()
	_fitWidth()
	_fitEllipsis()


func _onResized() -> void:
	if size.x > 0 and not is_equal_approx(size.x, _fitWidthDone):
		_fitWidthDone = size.x
		setString(_originalText)


## ck.Text.getOriginalText: the string before the ellipsis
func getOriginalText() -> String:
	return _originalText


func _resetFontSize() -> void:
	Utility._settings(self).font_size = TextUtils.defaultFontSize(self)


func _fitSingle() -> void:
	if _fitSingleLine:
		_resetFontSize()
		TextUtils.fitTextCustomSizeSingleLine(self)


func _fitMultiple() -> void:
	if _fitMultipleLine:
		_resetFontSize()
		TextUtils.fitTextCustomSizeMultipleLine(self)


func _fitWidth() -> void:
	if _maxTextWidth > 0:
		_resetFontSize()
		TextUtils.fitTextWidth(self, _maxTextWidth)


func _fitEllipsis() -> void:
	if _ellipsis:
		_resetFontSize()
		set_text(TextUtils.ellipsisString(self, _originalText, size.x, _ellipsisStr))
