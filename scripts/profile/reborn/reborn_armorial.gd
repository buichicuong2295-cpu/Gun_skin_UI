## RebornArmorial — ported from src/game/profile/reborn/view/RebornArmorial.js (+ RebornNumber.js as _createNumber):
## the rank badge of a reborn level (normal or Mini_ frame) with the level drawn in the rank's digit images.
## Level 0: the plain Mini_Iron icon. The node's origin is the badge centre (Cocos widget anchor 0.5, 0.5).
class_name RebornArmorial
extends Control

const TYPE_NORMAL := RebornUtils.TYPE_NORMAL
const TYPE_MINI := RebornUtils.TYPE_MINI

## RebornNumber.MARGIN / getScale
const NUMBER_MARGIN := {TYPE_NORMAL: 10.0, TYPE_MINI: 0.0}
const NUMBER_SCALE := {TYPE_NORMAL: 0.9, TYPE_MINI: 0.8}

var _type := TYPE_NORMAL
var _level := 0
var _imgMain: TextureRect = null
var _imgNumber: Control = null


func _init(level: int = 0, type: int = TYPE_NORMAL, s: float = 1.0) -> void:
	_type = type
	_level = level
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	scale = Vector2(s, s)
	if _level == 0:
		_imgMain = _image(RebornUtils.ICON)
		add_child(_imgMain)
		return
	var image := RebornUtils.getRebornImage(_level)
	_imgMain = _image(RebornUtils.getPostFixArmorial(_type) + image)
	add_child(_imgMain)
	_imgNumber = _createNumber()
	_imgMain.add_child(_imgNumber)
	_layoutNumber(image)


## a sprite centred on the origin (pivot in the middle so scaling keeps the centre)
static func _image(file: String) -> TextureRect:
	var img := TextureRect.new()
	img.name = "_imgMain"
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = ResMgr.getTexture(file)
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	img.position = -img.size * 0.5
	return img


## unscaled frame size (the second JS getSize wins)
func getSize() -> Vector2:
	return _imgMain.size if _imgMain else Vector2.ZERO


func setGrayScale(b: bool) -> void:
	GameUtils.setGrayScaleEnabled(_imgMain, not b)


## outline frame behind the badge
func addWhiteStoke() -> void:
	var stroke := _image(RebornUtils.getPostFixArmorial(_type) + RebornUtils.getRebornImage(_level))
	stroke.name = "_imgStroke"
	stroke.scale = _imgMain.scale
	add_child(stroke)
	move_child(stroke, 0)


## RebornNumber: digits right to left from totalWidth / 2, anchored on their right edge, shrunk to the rank's max width
func _createNumber() -> Control:
	var node := Control.new()
	node.name = "_imgNumber"
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: float = NUMBER_SCALE[_type]
	var margin: float = NUMBER_MARGIN[_type]
	var prefix := ("" if _type == TYPE_NORMAL else "Mini_") + RebornUtils.getRebornNumberImage(_level) + "_"
	var imgs: Array = []
	var temp := _level
	while temp != 0:
		var img := TextureRect.new()
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.texture = ResMgr.getTexture(prefix + str(temp % 10) + ".png")
		if img.texture:
			img.size = img.texture.get_size()
		img.scale = Vector2(s, s)
		node.add_child(img)
		imgs.append(img)
		temp /= 10
	var total := (imgs.size() - 1) * margin if imgs.size() > 0 else 0.0
	for img in imgs:
		total += img.size.x * s
	var right := total / 2
	for img in imgs:
		img.position = Vector2(right - img.size.x * s, -img.size.y * s * 0.5)
		right -= img.size.x * s + margin
	var maxWidth := _getNumberMaxWidth()
	if total > maxWidth:
		node.scale = Vector2.ONE * (maxWidth / total)
	return node


func _getNumberMaxWidth() -> float:
	var value := 100.0
	match RebornUtils.getRebornRank(_level):
		"Iron", "Platinum":
			value = 110
		"Bronze":
			value = 120
		"Silver", "Diamond", "Master", "Grandmaster":
			value = 125
		"Gold":
			value = 100
		"Challenger", "SuperStar", "Champion", "Legend", "Suzerain", "Immortal", "Eternal", "Mythology":
			value = 130
	return value if _type == TYPE_NORMAL else value / 5


## digit position per frame (Cocos fractions of the frame, y up)
func _layoutNumber(filename: String) -> void:
	var w := _imgMain.size.x
	var h := _imgMain.size.y
	var x := w * 0.5
	var y := h * 0.5
	var sc := 1.0
	match filename.get_basename():
		"Iron":
			y = h * 0.47
		"Bronze":
			y = h * 0.5
		"Silver":
			y = h * 0.505
		"Gold":
			y = h * 0.51
		"Platinum":
			x = w * 0.49
			y = h * 0.48
		"Crystal":
			y = h * 0.45
		"Diamond":
			x = w * 0.49
			y = h * 0.47
		"Elite":
			x = w * 0.475
			y = h * 0.45
		"Master":
			x = w * 0.49
			y = h * 0.49
		"Grandmaster":
			x = w * 0.49
			y = h * 0.48
		"SuperMaster":
			y = h * 0.46
		"Challenger":
			x = w * 0.495
			y = h * 0.48
			if _type == TYPE_MINI:
				_imgMain.scale = Vector2(0.8, 0.8)
		"Champion":
			sc = 1.1
		"Legend":
			sc = 1.1
			y = h * 0.55
	if _level == 1:
		x = w * 0.47
	_imgNumber.scale *= sc
	_imgNumber.position = Vector2(x, h - y)
