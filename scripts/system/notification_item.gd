## NotificationItem — ported from src/libs/meow/mvc/view/notify/NotificationItem.js
## One notification card: a 9-slice system_toast_bg.png with a message (white, black outline) and optional left /
## right pictures (border + image + name under it, or any node via setLeftSprite) or a whole widget.
## The node's origin is its top-left; pivot_offset is the centre (the layer moves / squashes it around the centre).
## Layout maths are done in Cocos coordinates (y up from the bottom) and converted with _y().
class_name NotificationItem
extends Control

const TYPE_MESSAGE_ONLY := 0  # meow.NOTIFICATION_TYPE_MESSAGE_ONLY
const TYPE_ONE_IMAGE := 1
const TYPE_TWO_IMAGE := 2
const TYPE_WIDGET := 3

const DEFAULT_SIZE := Vector2(445, 100)
const PERSONAL_RECORD_SIZE := Vector2(445, 189)

var _imgBg: NinePatchRect
var _message: Label
var _leftBorder: TextureRect
var _leftImage: TextureRect
var _leftName: Label
var _leftSprite: Node = null
var _rightBorder: TextureRect
var _rightImage: TextureRect
var _rightName: Label
var _rightSprite: Node = null
var _messageRichText: Control = null
var _messageHtmlText: HtmlText = null

var _type := TYPE_MESSAGE_ONLY
var _margin := 15.0
var _lifeTime := 3.0


func _init(bgFile: String = "system_toast_bg.png") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgBg = NinePatchRect.new()
	_imgBg.name = "_imgBg"
	_imgBg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgBg.texture = ResMgr.getFrame(bgFile)
	if _imgBg.texture:
		# ccui scale9 without cap insets: a third of the picture on each side
		var t := _imgBg.texture.get_size() / 3.0
		_imgBg.patch_margin_left = int(t.x)
		_imgBg.patch_margin_right = int(t.x)
		_imgBg.patch_margin_top = int(t.y)
		_imgBg.patch_margin_bottom = int(t.y)
	add_child(_imgBg)
	_leftBorder = _image("_leftBorder")
	_leftImage = _image("_leftImage")
	_leftName = _label("_leftName")
	_rightBorder = _image("_rightBorder")
	_rightImage = _image("_rightImage")
	_rightName = _label("_rightName")
	_message = _label("_message")
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	setContentSize(DEFAULT_SIZE)
	resetFontSize()
	refresh()


func _image(n: String) -> TextureRect:
	var img := TextureRect.new()
	img.name = n
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(img)
	return img


func _label(n: String) -> Label:
	var l := Label.new()
	l.name = n
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := LabelSettings.new()
	s.font = Utility.getDefaultFont()
	s.font_color = Color.WHITE
	l.label_settings = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(l)
	return l


## Cocos y (from the bottom) -> Godot y
func _y(cy: float) -> float:
	return size.y - cy


## centre a Control of size sz at the Cocos point (cx, cy)
func _placeCentre(c: Control, cx: float, cy: float, sz: Vector2) -> void:
	c.size = sz
	c.position = Vector2(cx, _y(cy)) - sz * 0.5


func setContentSize(sz: Vector2) -> void:
	size = sz
	pivot_offset = sz * 0.5
	_imgBg.size = sz
	_imgBg.position = Vector2.ZERO
	refresh()


func getContentSize() -> Vector2:
	return size


# ──────────────────────── fonts / text ────────────────────────

func resetFontSize() -> void:
	setMessageFontSize(22)
	setNameFontSize(20)


func setMessageFontSize(fontSize: int) -> void:
	_message.label_settings.font_size = fontSize
	if _message.has_meta(&"_defaultFontSize"):
		_message.remove_meta(&"_defaultFontSize")


func getMessageFontSize() -> int:
	return _message.label_settings.font_size


func setMessageFontName(font: Font) -> void:
	if font:
		_message.label_settings.font = font


func setNameFontSize(fontSize: int) -> void:
	_leftName.label_settings.font_size = fontSize
	_rightName.label_settings.font_size = fontSize


func setNameFontName(font: Font) -> void:
	if font:
		_leftName.label_settings.font = font
		_rightName.label_settings.font = font


func setNameColor(c: Color) -> void:
	_leftName.label_settings.font_color = c
	_rightName.label_settings.font_color = c


func setMessageColor(c: Color) -> void:
	_message.label_settings.font_color = c


## setMessage: white text, black outline 2 and a 1 px drop shadow
func setMessage(message: String) -> void:
	_message.text = message
	_message.visible = true
	var s := _message.label_settings
	s.font_color = Color.WHITE
	s.outline_color = Color.BLACK
	s.outline_size = 4  # Cocos outline 2 = 2 px each side
	s.shadow_color = Color.BLACK
	s.shadow_offset = Vector2(0, 1)
	s.shadow_size = 0
	if _messageRichText:
		_messageRichText.visible = false
	if _messageHtmlText:
		_messageHtmlText.visible = false
	refresh()


func getMessage() -> String:
	return _message.text


## enableUseCustomRichText: the message as a CustomRichText (<color> tags) in the same area
func enableUseCustomRichText() -> void:
	_message.visible = false
	if _messageRichText:
		_messageRichText.queue_free()
	var area := getMessageArea()
	var rt := CustomRichText.create(_message.text, area, Utility.getDefaultFont(), getMessageFontSize())
	if rt == null:
		_message.visible = true
		return
	rt.setDefaultAlignHorizontal(CustomRichText.Align.LEFT)  # setDefaultAlignHorizontal(LEFT) + the message's anchor
	rt.name = "_messageRichText"
	add_child(rt)
	rt.position = _message.position
	_messageRichText = rt


## enableUseCustomHtmlText: the message as an HtmlText (<font color=...> tags) over the label (notifyBotWithHtmlText)
func enableUseCustomHtmlText() -> void:
	if _messageHtmlText == null or not is_instance_valid(_messageHtmlText):
		_messageHtmlText = HtmlText.createFromText(_message, false)
		_messageHtmlText.name = "_messageHtmlText"
		add_child(_messageHtmlText)
	_message.visible = false
	_messageHtmlText.position = _message.position
	_messageHtmlText.size = _message.size
	_messageHtmlText.visible = true
	_messageHtmlText.setString(_message.text)
	if _messageRichText:
		_messageRichText.visible = false


func getMessageHtmlText() -> HtmlText:
	return _messageHtmlText


func setLifeTime(t: float) -> void:
	_lifeTime = t


func getLifeTime() -> float:
	return _lifeTime


func setMargin(m: float) -> void:
	_margin = m
	refresh()


func getMargin() -> float:
	return _margin


func setType(t: int) -> void:
	_type = t
	refresh()


func getType() -> int:
	return _type


# ──────────────────────── pictures ────────────────────────

func setLeftBorder(file: String) -> void:
	_leftBorder.texture = ResMgr.getFrame(file) if file != "" else null


func setLeftImage(file: String) -> void:
	_leftImage.texture = ResMgr.getFrame(file) if file != "" else null


func setLeftName(n: String) -> void:
	_leftName.text = n
	refresh()


func setRightBorder(file: String) -> void:
	_rightBorder.texture = ResMgr.getFrame(file) if file != "" else null


func setRightImage(file: String) -> void:
	_rightImage.texture = ResMgr.getFrame(file) if file != "" else null


func setRightName(n: String) -> void:
	_rightName.text = n
	refresh()


func setLeftBorderVisible(v: bool) -> void:
	_leftBorder.visible = v


func setRightBorderVisible(v: bool) -> void:
	_rightBorder.visible = v


## setLeftSprite(node): any node (Avatar, PersonalRecordIcon, TextureRect ...) stretched over the left image
func setLeftSprite(sprite: Node) -> void:
	if sprite == null:
		return
	if sprite.get_parent():
		sprite.get_parent().remove_child(sprite)
	if _leftSprite and is_instance_valid(_leftSprite):
		_leftSprite.queue_free()
	_leftSprite = sprite
	sprite.name = "_leftSprite"
	add_child(sprite)
	_fitSprite(sprite, _leftImage)


func setRightSprite(sprite: Node) -> void:
	if sprite == null:
		return
	if sprite.get_parent():
		sprite.get_parent().remove_child(sprite)
	if _rightSprite and is_instance_valid(_rightSprite):
		_rightSprite.queue_free()
	_rightSprite = sprite
	sprite.name = "sprite"
	add_child(sprite)
	_fitSprite(sprite, _rightImage)


## setOneSpriteCenter(node): a big picture at (45 %, 35 %) under a yellow message at the top left (personal records)
func setOneSpriteCenter(sprite: Node) -> void:
	if sprite == null:
		return
	if sprite.get_parent():
		sprite.get_parent().remove_child(sprite)
	if _leftSprite and is_instance_valid(_leftSprite):
		_leftSprite.queue_free()
	_leftSprite = sprite
	sprite.name = "_leftSprite"
	add_child(sprite)
	_setNodeCentre(sprite, Vector2(size.x * 0.45, _y(size.y * 0.35)))
	# the layout's message box (_messageSize): a pooled card's label may still be grown to its last (long) text
	fixMessageSize()
	_message.position = Vector2(size.x * 0.08, _y(size.y * 0.85)) - Vector2(0, _messageSize.y * 0.5)
	_message.label_settings.font_color = Color("#FCCE00")
	_message.label_settings.outline_color = Color("#562F1F")
	setMessageFontSize(20)


## the unscaled size of a node and whether its origin is its centre (Avatar / PersonalRecordIcon / Node2D)
static func _nodeSize(n: Node) -> Vector2:
	if n is Avatar:
		return Vector2((n as Avatar).getWidth(), (n as Avatar).getHeight())
	if n is Sprite2D and (n as Sprite2D).texture:
		return (n as Sprite2D).texture.get_size()
	if n is PersonalRecordIcon:
		return Vector2(150, 150)
	if n is Control:
		return (n as Control).size
	return Vector2.ONE


static func _centredOrigin(n: Node) -> bool:
	return n is Avatar or n is Node2D or n is PersonalRecordIcon or n is RebornArmorial or n is PersonalRecordMilestone


func _setNodeCentre(n: Node, p: Vector2) -> void:
	if n is Sprite2D and not (n as Sprite2D).centered:
		# a Cocos sprite built with its origin at the top-left (EventActionUtils.getSpriteNotify): anchor (0.5, 0.5)
		n.position = p - _nodeSize(n) * (n as Sprite2D).scale * 0.5
	elif _centredOrigin(n):
		n.position = p
	elif n is Control:
		var c := n as Control
		c.position = p - c.size * c.scale * 0.5


## refreshSprites: stretch the sprite to the image box (scaleX / scaleY like the JS)
func _fitSprite(n: Node, box: Control) -> void:
	var sz := _nodeSize(n)
	if sz.x > 0 and sz.y > 0 and (n is Control or n is Node2D):
		n.scale = Vector2(box.size.x / sz.x, box.size.y / sz.y)
	_setNodeCentre(n, box.position + box.size * 0.5)


func refreshSprites() -> void:
	if _leftSprite and is_instance_valid(_leftSprite):
		_fitSprite(_leftSprite, _leftImage)
	if _rightSprite and is_instance_valid(_rightSprite):
		_fitSprite(_rightSprite, _rightImage)


# ──────────────────────── layout ────────────────────────

func refresh() -> void:
	if _message == null:
		return
	match _type:
		TYPE_MESSAGE_ONLY:
			_refreshForTypeMessageOnly()
		TYPE_ONE_IMAGE:
			_refreshForTypeOneImage()
		TYPE_TWO_IMAGE:
			_refreshForTypeTwoImage()
		TYPE_WIDGET:
			_refreshForTypeWidget()


func _setSideVisible(left: bool, right: bool) -> void:
	_leftBorder.visible = left
	_leftImage.visible = left
	_leftName.visible = left
	_rightBorder.visible = right
	_rightImage.visible = right
	_rightName.visible = right
	if _leftSprite and is_instance_valid(_leftSprite):
		_leftSprite.visible = left or _type == TYPE_ONE_IMAGE
	if _rightSprite and is_instance_valid(_rightSprite):
		_rightSprite.visible = right


func _refreshForTypeMessageOnly() -> void:
	_setSideVisible(false, false)
	if _leftSprite and is_instance_valid(_leftSprite):
		_leftSprite.visible = false
	_message.autowrap_mode = TextServer.AUTOWRAP_OFF
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_setMessageSize(Vector2(size.x, size.y))
	_message.position = Vector2.ZERO


func _nameHeight() -> float:
	return _leftName.get_minimum_size().y if _leftName.text != "" else 0.0


func _layoutLeft() -> void:
	var img := getImageSize()
	var cx := getMargin() + img.x * 0.5
	var cy := size.y * 0.5 + _nameHeight() * 0.5 * 0.7
	_placeCentre(_leftBorder, cx, cy, img)
	_placeCentre(_leftImage, cx, cy, img)
	# name: anchor (0.5, 0) at (border.x, 0)
	var ns := _leftName.get_minimum_size()
	_leftName.size = ns
	_leftName.position = Vector2(cx - ns.x * 0.5, _y(0) - ns.y)


func _refreshForTypeOneImage() -> void:
	_setSideVisible(true, false)
	_layoutLeft()
	refreshSprites()
	# message: anchor (0, 0.5) right of the border, wrapped in the message area
	var area := getMessageArea()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_setMessageSize(area)
	_message.position = Vector2(_leftBorder.position.x + _leftBorder.size.x + getMargin(), _y(size.y * 0.5) - area.y * 0.5)


func _refreshForTypeTwoImage() -> void:
	_setSideVisible(true, true)
	_layoutLeft()
	var lc := _leftBorder.position + _leftBorder.size * 0.5
	var rcx := size.x - lc.x
	_rightBorder.size = _leftBorder.size
	_rightBorder.position = Vector2(rcx, lc.y) - _rightBorder.size * 0.5
	_rightImage.size = _rightBorder.size
	_rightImage.position = _rightBorder.position
	var ns := _rightName.get_minimum_size()
	_rightName.size = ns
	_rightName.position = Vector2(rcx - ns.x * 0.5, _y(0) - ns.y)
	refreshSprites()
	var area := getMessageArea()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_setMessageSize(area)
	_message.position = Vector2(size.x * 0.5, size.y * 0.5) - area * 0.5


func _refreshForTypeWidget() -> void:
	_message.visible = false
	_setSideVisible(false, false)
	if _leftSprite and is_instance_valid(_leftSprite):
		_leftSprite.visible = false


func getMessageWidth() -> float:
	var lw := getImageSize().x
	var lx := getMargin() + lw * 0.5
	match _type:
		TYPE_MESSAGE_ONLY:
			return size.x - getMargin() * 2
		TYPE_ONE_IMAGE:
			return size.x - lx - lw * 0.5 - getMargin() * 2
	return (size.x - lx) - lx - lw - getMargin() * 2


func getMessageArea() -> Vector2:
	return Vector2(getMessageWidth(), size.y)


func getImageSize() -> Vector2:
	var w := (size.y - _nameHeight() * 0.7) * 0.85
	return Vector2(w, w)


## adjustSize: as wide as the message (+ margins), at most 80 % of the screen
func adjustSize() -> void:
	var w := _message.get_minimum_size().x + _margin * 2
	var win := GameUtils.getWinSize(self)
	if w > win.x:
		w = win.x * 0.8
	setContentSize(Vector2(w, size.y))


func autoAdjustFontSize() -> void:
	TextUtils.adjustFontSizeWithArea(_message, getMessageArea())


func hideImgBg() -> void:
	_imgBg.visible = false


## the message box of the layout. A pooled card's label coming back into the tree is grown again to the minimum size
## of its LAST text (Control keeps that cached until its deferred update): fixMessageSize() puts the box back.
var _messageSize := Vector2.ZERO


func _setMessageSize(v: Vector2) -> void:
	_messageSize = v
	_message.size = v


## NotificationLayer._showItem (a frame after addItem, the label's minimum size is up to date)
func fixMessageSize() -> void:
	if _messageSize != Vector2.ZERO and _message.size != _messageSize:
		_message.size = _messageSize


## reset: no widget, default size, background back (notificationItemPool.get)
func reset() -> void:
	# out of the card now (a reused card gets its new "widget" / "_leftSprite" the same frame: no name clash)
	for n in [get_node_or_null("widget"), _leftSprite, _rightSprite, _messageRichText]:
		if n and is_instance_valid(n):
			if n.get_parent() == self:
				remove_child(n)
			n.queue_free()
	_leftSprite = null
	_rightSprite = null
	_messageRichText = null
	# the last message (a long rich text tag string wraps tall) must not keep the label tall
	_message.text = ""
	_setMessageSize(Vector2.ZERO)
	_imgBg.visible = true
	modulate.a = 1.0
	scale = Vector2.ONE
	setContentSize(DEFAULT_SIZE)
