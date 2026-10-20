## CurrencyFrame — ported from src/game/ui/CurrencyFrame.js (game.CurrencyFrame): capsule frame, currency icon centred on
## its left edge, "+" button centred on its right edge, amount right-aligned before the button.
## Zero-size node whose origin is the anchor point given to setAnchor (default (1, 0.5): right centre, like the shop).
class_name CurrencyFrame
extends Control

var _frame: TextureRect
var _icon: TextureRect
var _btnAdd: TextureButton
var _text: Label
var _dx := 0.0
var _anchor := Vector2(1, 0.5)
var _contentSize := Vector2.ZERO
var _holder: Control


static func create(frame: String, icon: String, iconScale: float, onClick: Callable) -> CurrencyFrame:
	var f := CurrencyFrame.new()
	f.setFrame(frame)
	f.setIcon(icon)
	f.setIconScale(iconScale)
	f.setButtonAddTextures("ui_icon_plus.png")
	if onClick.is_valid():
		f._btnAdd.pressed.connect(onClick)
		f._frame.mouse_filter = Control.MOUSE_FILTER_STOP
		f._frame.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				onClick.call())
	return f


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_frame = TextureRect.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(_frame)
	_text = Utility.createText("", 27)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_text.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_frame.add_child(_text)
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_icon)
	_btnAdd = TextureButton.new()
	_btnAdd.ignore_texture_size = true
	_btnAdd.stretch_mode = TextureButton.STRETCH_SCALE
	_frame.add_child(_btnAdd)


func setFrame(file: String) -> void:
	var tex := ResMgr.getTexture(file)
	_frame.texture = tex
	if tex:
		_frame.size = tex.get_size()
	_adjustPosition()


func setIcon(file: String) -> void:
	var tex := ResMgr.getTexture(file)
	_icon.texture = tex
	if tex:
		_icon.size = tex.get_size()
		_icon.pivot_offset = _icon.size * 0.5
	_adjustPosition()


func setIconScale(s: float) -> void:
	_icon.scale = Vector2(s, s)
	_adjustPosition()


func setButtonAddTextures(file: String) -> void:
	var tex := ResMgr.getTexture(file)
	_btnAdd.texture_normal = tex
	if tex:
		_btnAdd.size = tex.get_size()
		_btnAdd.pivot_offset = _btnAdd.size * 0.5
	_adjustPosition()


func setFont(font: Font, sz: int) -> void:
	var s := Utility._settings(_text)
	s.font = font
	s.font_size = sz
	_adjustPosition()


func enableOutline(c: Color, sz: int) -> void:
	Utility.setOutline(_text, c, sz)


func setString(s: String) -> void:
	_text.text = s
	_adjustPosition()


func setAnchor(a: Vector2) -> void:
	_anchor = a
	_adjustPosition()


func getBtnAdd() -> TextureButton:
	return _btnAdd


func getIcon() -> TextureRect:
	return _icon


## _adjustPosition: content = frame + half the icon on the left; height = max(frame, icon)
func _adjustPosition() -> void:
	var iconW := _icon.size.x * _icon.scale.x
	var iconH := _icon.size.y * _icon.scale.y
	_contentSize = Vector2(_frame.size.x + iconW * 0.5, maxf(_frame.size.y, iconH))
	_holder.position = -_contentSize * _anchor
	_frame.position = Vector2(iconW * 0.5, (_contentSize.y - _frame.size.y) * 0.5)
	_icon.position = Vector2(0, _frame.size.y * 0.5) - _icon.size * 0.5
	_btnAdd.position = Vector2(_frame.size.x, _frame.size.y * 0.5) - _btnAdd.size * 0.5
	var ts := _text.get_minimum_size()
	_text.size = ts
	var right := _frame.size.x - _btnAdd.size.x * 0.5 * _btnAdd.scale.x - _dx
	_text.position = Vector2(right - ts.x, _frame.size.y * 0.5 - ts.y * 0.5)


## getIconPosition: the icon's centre in Cocos world space
func getIconPosition() -> Vector2:
	return GameUtils.getWorldPosition(_icon)
