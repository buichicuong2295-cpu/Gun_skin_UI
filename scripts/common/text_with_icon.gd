## TextWithIcon — ported from src/game/ui/TextWithIcon.js (game.TextWithIcon + game.TextWithIconFirst)
## Zero-size node (origin = centre of the text + icon group): text and icon side by side, _dx apart.
## iconFirst = TextWithIconFirst (icon on the left).
class_name TextWithIcon
extends Control

const DEFAULT_DX := 2.0

var _dx := DEFAULT_DX
var _text: Label
var _icon: TextureRect
var _iconFirst := false


## game.TextWithIconFirst(text, icon, fontSize, texType, fontName)
static func createIconFirst(text: String, icon: String, font_size: int = 25, font: Font = null) -> TextWithIcon:
	var t := TextWithIcon.new()
	t._iconFirst = true
	t._build(text, font if font else Utility.getDefaultFont(), font_size, icon)
	return t


## new game.TextWithIcon(text, fontName, fontSize, icon)
static func create(text: String, font: Font, font_size: int, icon: String) -> TextWithIcon:
	var t := TextWithIcon.new()
	t._build(text, font, font_size, icon)
	return t


func _build(text: String, font: Font, font_size: int, icon: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text = Utility.createText(text, font_size)
	_text.name = "_text"
	if font:
		Utility._settings(_text).font = font
	add_child(_text)
	_icon = TextureRect.new()
	_icon.name = "_icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.texture = ResMgr.getTexture(icon) if icon != "" else null
	if _icon.texture:
		_icon.size = _icon.texture.get_size()
	_icon.pivot_offset = _icon.size * 0.5
	add_child(_icon)
	_alignCenterText()


func _textWidth() -> float:
	return _text.get_minimum_size().x


## TextWithIcon: text then icon / TextWithIconFirst: icon then text; the group is centred on the origin
func _alignCenterText() -> void:
	var haveIcon := _icon.visible and _icon.texture != null
	var dx := _dx if haveIcon else 0.0
	var iconWidth := _icon.size.x * _icon.scale.x if haveIcon else 0.0
	var dwidth := dx + iconWidth if haveIcon else 0.0
	var tw := _textWidth()
	var textX: float
	var iconX: float
	if _iconFirst:
		textX = dwidth * 0.5
		iconX = textX - (tw * 0.5 + dx + iconWidth * 0.5)
	else:
		textX = -dwidth * 0.5
		iconX = textX + tw * 0.5 + dx + iconWidth * 0.5
	_text.size = _text.get_minimum_size()
	_text.position = Vector2(textX, 0) - _text.size * 0.5
	_icon.position = Vector2(iconX, 0) - _icon.size * 0.5


func setString(s: String) -> void:
	_text.text = s
	_alignCenterText()


func getString() -> String:
	return _text.text


func setFontSize(sz: int) -> void:
	LabelStyle.setFontSize(_text, sz)
	_alignCenterText()


func setIconScale(s: float) -> void:
	_icon.scale = Vector2(s, s)
	_alignCenterText()


## fitIconHeight: the icon 0.8 of the text height
func fitIconHeight() -> void:
	if _icon.size.y > 0:
		setIconScale(_text.get_minimum_size().y * 0.8 / _icon.size.y)


func setDx(dx: float) -> void:
	_dx = dx
	_alignCenterText()


## setColor: tints the text only (like the JS class)
func setColor(c: Color) -> void:
	Utility.setTextColor(_text, c)


func enableOutline(c: Color, sz: int) -> void:
	Utility.setOutline(_text, c, sz)
	_alignCenterText()


func getPositionIcon() -> Vector2:
	return _icon.position + _icon.size * 0.5


func getWidth() -> float:
	return _textWidth() + _icon.size.x * _icon.scale.x + _dx


## setIcon(file): another icon frame (size follows the frame)
func setIcon(file: String) -> void:
	_icon.texture = ResMgr.getTexture(file) if file != "" else null
	if _icon.texture:
		_icon.size = _icon.texture.get_size()
		_icon.pivot_offset = _icon.size * 0.5
	_alignCenterText()


func setIconVisible(v: bool) -> void:
	_icon.visible = v
	_alignCenterText()


func setFont(font: Font) -> void:
	Utility._settings(_text).font = font
	_alignCenterText()


func enableShadow(c: Color, offset: Vector2) -> void:
	var s := Utility._settings(_text)
	s.shadow_color = c
	s.shadow_offset = offset
	s.shadow_size = 0
