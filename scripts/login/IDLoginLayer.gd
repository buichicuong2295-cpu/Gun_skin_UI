## IDLoginLayer — ported from src/login/view/IDLoginLayer.js
## Dev login by user id (hidden on live). The last id is cached in UserData "LOGIN_WITH_ID"; empty input = id 1.
## Enter = login, keys A..L (desktop) = login with id 1..9 like the Cocos simulator shortcut.
class_name IDLoginLayer
extends PopupBehavior

var _editbox: LineEdit
var _imgIDEditbox: Control


func _ready() -> void:
	super()
	syncAllChild(Res.id_login_layer_ccs)
	_imgIDEditbox = ui("_imgIDEditbox")
	_btnClose = ui("_btnClose")
	UIUtils.loadTexture(ui("_imgTitle"), "title_dang_nhap.png")
	(ui("_btnLogin") as BaseButton).pressed.connect(_onBtnLoginClicked)
	_initPopup()
	_initEditbox()
	show_popup()


## GameUtils.addEditboxNumber(container, placeholder): LineEdit filling the edit-box image, digits only
func _initEditbox() -> void:
	_editbox = LineEdit.new()
	_editbox.placeholder_text = Localization.text("TXT_EX_ID")
	_editbox.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_editbox.flat = true
	_editbox.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_editbox.add_theme_font_size_override("font_size", 26)
	_editbox.add_theme_color_override("font_color", Color.BLACK)
	_editbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_editbox.text_submitted.connect(func(_t): _onBtnLoginClicked())
	_editbox.text_changed.connect(func(t: String):
		var digits := ""
		for ch in t:
			if ch >= "0" and ch <= "9":
				digits += ch
		if digits != t:
			_editbox.text = digits
			_editbox.caret_column = digits.length())
	_imgIDEditbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_imgIDEditbox.add_child(_editbox)
	var cache_id := int(UserData.getNumberFromKey("LOGIN_WITH_ID", 0))
	if cache_id == 0:
		cache_id = GC.LOGIN_USER_ID
	if cache_id > 0:
		_editbox.text = str(cache_id)


func _onBtnLoginClicked() -> void:
	var id := _editbox.text.to_int()
	if id <= 0:
		id = 1
	LoginManager.loginWithID(id)
	UserData.setNumberFromKey("LOGIN_WITH_ID", id)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or _editbox.has_focus():
		return
	var keys := [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L]
	var idx := keys.find((event as InputEventKey).keycode)
	if idx >= 0:
		get_viewport().set_input_as_handled()
		_editbox.text = str(idx + 1)
		_onBtnLoginClicked()
	elif (event as InputEventKey).keycode == KEY_ENTER:
		get_viewport().set_input_as_handled()
		_onBtnLoginClicked()
