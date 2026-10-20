## Event22MapCell — ported from src/game/event/event22/view/Event22Map.js (Event22MapCell)
## A 113 x 115 box: mask, broken mask, the item icon and a bomb explosion. Zero-size node, origin = box centre.
class_name Event22MapCell
extends Control

const BOX_SIZE := Vector2(113, 115)

var _isOpened := false
var _index := -1
var _imgBox: Control
var _imgMask: TextureRect
var _imgBrokenMask: TextureRect
var _imgIcon: TextureRect
var _effectBomb: Sprite2D
var _seq: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgBox = Control.new()
	_imgBox.size = BOX_SIZE
	_imgBox.position = -BOX_SIZE * 0.5
	_imgBox.pivot_offset = BOX_SIZE * 0.5
	_imgBox.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgBox): taps do nothing (JS handler empty)
	add_child(_imgBox)
	_imgMask = _image("event22_cell_mask.png")
	_imgBrokenMask = _image("event22_cell_mask_1.png")
	_imgBrokenMask.visible = false
	_imgIcon = _image("event22_cell_mask.png")
	_imgIcon.visible = false
	_effectBomb = Sprite2D.new()
	_effectBomb.texture = ResMgr.getFrame("bomb_explosion_00000.png")
	_effectBomb.position = BOX_SIZE * 0.5
	_effectBomb.visible = false
	_imgBox.add_child(_effectBomb)


## createImageView(frame) centred on the box
func _image(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = ResMgr.getTexture(frame)
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	img.position = BOX_SIZE * 0.5 - img.pivot_offset
	_imgBox.add_child(img)
	return img


func _runSeq() -> Tween:
	if _seq and _seq.is_valid():
		_seq.kill()
	_seq = create_tween()
	return _seq


func open(itemId: int, delayTime: float, callback: Callable) -> void:
	_isOpened = true
	var t := _runSeq()
	t.tween_interval(delayTime)
	t.tween_callback(func():
		_imgMask.scale = Vector2.ONE
		_imgMask.visible = true
		_imgMask.modulate.a = 1
		_imgMask.create_tween().tween_property(_imgMask, "modulate:a", 0.0, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_imgBrokenMask.modulate.a = 0
		_imgBrokenMask.visible = true
		_imgBrokenMask.create_tween().tween_property(_imgBrokenMask, "modulate:a", 1.0, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		bombExplode()
		Utility.reloadImageTexture(_imgIcon, ItemUtils.getItemImage(itemId))
		_imgIcon.position = BOX_SIZE * 0.5 - _imgIcon.pivot_offset
		_imgIcon.scale = Vector2.ONE
		_imgIcon.visible = true
		adjust())
	t.tween_interval(1)
	t.tween_callback(func(): _imgMask.visible = false)
	t.tween_interval(1.75)
	t.tween_callback(func():
		if callback.is_valid():
			callback.call())


func adjust() -> void:
	var cs := _imgIcon.size
	if cs.x > 0 and cs.y > 0:
		var s: float = min(90 / cs.x, 90 / cs.y)
		_imgIcon.scale = Vector2(s, s)


func setIndex(index: int) -> void:
	_index = index


func bombExplode() -> void:
	_effectBomb.modulate.a = 1
	_effectBomb.visible = true
	var nFrame := 5
	var time := 0.35
	FrameAnim.play(_effectBomb, FrameAnim.names("bomb_explosion_", nFrame + 1, 1, 5), time / nFrame, 1)
	var t := _effectBomb.create_tween()
	t.tween_interval(time - 0.1)
	t.tween_property(_effectBomb, "modulate:a", 0.0, 0.2)


func reset() -> void:
	if not _isOpened:
		return
	var t := _runSeq()
	t.tween_callback(func(): _imgIcon.create_tween().tween_property(_imgIcon, "modulate:a", 0.0, 0.2))
	t.tween_interval(0.3)
	t.tween_callback(func():
		_imgMask.scale = Vector2.ZERO
		_imgMask.modulate.a = 1
		_imgMask.visible = true
		_imgMask.create_tween().tween_property(_imgMask, "scale", Vector2.ONE, 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_imgIcon.modulate.a = 1
		_imgIcon.visible = false
		_effectBomb.visible = false
		_imgBrokenMask.visible = false
		_isOpened = false)
