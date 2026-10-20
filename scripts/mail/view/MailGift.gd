## MailGift — ported from src/game/mail/view/MailGift.js
## Reward icon of a mail row: item box, item icon fitted into it, amount bottom-right (yellow, brown outline).
## Built in code like the JS (no layout). The node's origin is the box centre (JS: box added at (0, 0) of a 63×62
## widget, i.e. centred on its bottom-left corner); MailSlot positions it accordingly.
class_name MailGift
extends Control

const SIZE := Vector2(63, 62)

var _imgBox: TextureRect = null
var _icon: TextureRect = null
var _txtAmount: Label = null
var _id := 0
var _amount := 0.0


static func create() -> MailGift:
	return MailGift.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgBox = _image("build_up_box_item.png")
	add_child(_imgBox)
	_imgBox.position = -_imgBox.size * 0.5
	_icon = _image("icon_tracker.png")
	_imgBox.add_child(_icon)
	_txtAmount = Utility.createText("", 24)
	Utility.setTextColor(_txtAmount, Color("#FFFF00"))
	Utility.setOutline(_txtAmount, Color("#562F1F"), 1)
	var ls := _txtAmount.label_settings
	ls.shadow_color = Color("#562F1F")
	ls.shadow_offset = Vector2(0, 1)
	ls.shadow_size = 0
	_txtAmount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_imgBox.add_child(_txtAmount)


## setInfo(id, amount)
func setInfo(id: int, amount: float) -> void:
	_id = id
	_amount = amount
	UIUtils.loadTexture(_icon, ItemUtils.getItemImage(id))
	_txtAmount.text = GameUtils.formatTextAmountItem(id, amount)
	TextUtils.fitTextWidth(_txtAmount, _imgBox.size.x * 0.95)
	# anchor (1, 0) at (0.98 w, 0.02 h)
	var ts := _txtAmount.get_minimum_size()
	_txtAmount.size = ts
	_txtAmount.position = Vector2(_imgBox.size.x * 0.98 - ts.x, _imgBox.size.y * 0.98 - ts.y)
	_adjust()


func getID() -> int:
	return _id


func getAmount() -> float:
	return _amount


## icon scaled to fit the box, centred
func _adjust() -> void:
	var tex := _icon.texture
	if tex == null:
		return
	var cur := tex.get_size()
	var s := minf(_imgBox.size.x / cur.x, _imgBox.size.y / cur.y)
	_icon.size = cur * s
	_icon.position = (_imgBox.size - _icon.size) * 0.5


## setTargetSize(size): uniform scale so the box fits
func setTargetSize(targetSize: Vector2) -> void:
	var s := minf(targetSize.x / _imgBox.size.x, targetSize.y / _imgBox.size.y)
	scale = Vector2(s, s)


func _image(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	var tex := ResMgr.getTexture(frame)
	img.texture = tex
	img.size = tex.get_size() if tex else SIZE
	return img
