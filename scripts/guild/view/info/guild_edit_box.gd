## GuildEditBox — cc.EditBox as the guild views use it (Utility.creatEditBox, opacity 0 over a frame whose label shows
## the text): an invisible LineEdit that shows its text only while editing; the delegate gets the JS EditBox
## delegate calls editBoxEditingDidBegin(box) / editBoxReturn(box) / editBoxEditingDidEnd(box).
class_name GuildEditBox
extends LineEdit

var _delegate: Object = null
var _editing := false


func setup(fontSize: int, color: Color) -> void:
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "focus", "read_only"]:
		add_theme_stylebox_override(st, empty)
	add_theme_font_override("font", Utility.getDefaultFont())
	add_theme_font_size_override("font_size", fontSize)
	add_theme_color_override("font_color", color)
	add_theme_color_override("font_placeholder_color", Color(color, 0.6))
	context_menu_enabled = false
	modulate.a = 0.0  # setOpacity(0)
	focus_entered.connect(_onBegin)
	focus_exited.connect(_onEnd)
	text_submitted.connect(func(_t): release_focus())


func setDelegate(delegate: Object) -> void:
	_delegate = delegate


func getString() -> String:
	return text


func setString(s: String) -> void:
	text = s


## setTouchEnabled(b)
func setTouchEnabled(b: bool) -> void:
	editable = b
	mouse_filter = Control.MOUSE_FILTER_STOP if b else Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_ALL if b else Control.FOCUS_NONE


func _onBegin() -> void:
	_editing = true
	modulate.a = 1.0
	if _delegate and _delegate.has_method(&"editBoxEditingDidBegin"):
		_delegate.editBoxEditingDidBegin(self)


func _onEnd() -> void:
	if not _editing:
		return
	_editing = false
	modulate.a = 0.0
	if _delegate and _delegate.has_method(&"editBoxReturn"):
		_delegate.editBoxReturn(self)
	if _delegate and _delegate.has_method(&"editBoxEditingDidEnd"):
		_delegate.editBoxEditingDidEnd(self)


## a tap outside ends the editing (the native keyboard closes in Cocos)
func _input(event: InputEvent) -> void:
	if not _editing:
		return
	if event is InputEventMouseButton and event.pressed and not get_global_rect().has_point(event.global_position):
		release_focus()
