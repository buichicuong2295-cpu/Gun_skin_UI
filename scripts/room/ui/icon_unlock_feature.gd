## IconUnlockFeature — ported from src/game/unlockFeature/IconUnlockFeature.js: the next feature to unlock beside my
## seat (dim icon, padlock, "Lv. N"); it hides after 5 s. On a level up that reaches it the padlock shakes, opens
## and fades with three stars, then the icon flips to the next feature (RoomScene._refreshIconUnlockFeature).
## The node's origin is the icon centre (Cocos widget anchor 0.5).
class_name IconUnlockFeature
extends Control

const WIDTH_BG := 90.0
const FPS := 30.0

var _node: Control
var _imgBg: NinePatchRect
var _imgFeature: TextureRect
var _nodeUnlock: Node2D
var _imgLock: Sprite2D
var _txtInfo: Label
var _size := Vector2(WIDTH_BG, WIDTH_BG)
var unlocking := false
var _onUnlockFinishedFunc := Callable()
var _hideTween: Tween = null


func _init() -> void:
	name = "_iconUnlockFeature"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_node = Control.new()
	_node.name = "_node"
	_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_node)
	_addBg()
	_addIconFeature()
	_addIconLock()
	_addTextInfo()
	setFeatureEnabled(false)


func getIconWidth() -> float:
	return WIDTH_BG


## Cocos (y up) point in _imgBg -> Godot
func _bgPos(p: Vector2) -> Vector2:
	return Vector2(p.x, _size.y - p.y)


func _addBg() -> void:
	_imgBg = NinePatchRect.new()
	_imgBg.name = "_imgBg"
	_imgBg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgBg.texture = ResMgr.getFrame("build_up_box_item.png")
	if _imgBg.texture:
		var t := _imgBg.texture.get_size()
		_size = Vector2(WIDTH_BG, WIDTH_BG * t.y / t.x)
		_imgBg.patch_margin_left = int(t.x / 3)
		_imgBg.patch_margin_right = int(t.x / 3)
		_imgBg.patch_margin_top = int(t.y / 3)
		_imgBg.patch_margin_bottom = int(t.y / 3)
	_imgBg.size = _size
	_imgBg.position = -_size * 0.5
	_node.add_child(_imgBg)


func _addIconFeature() -> void:
	_imgFeature = TextureRect.new()
	_imgFeature.name = "_imgFeature"
	_imgFeature.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgFeature.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imgFeature.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_imgBg.add_child(_imgFeature)


func _featureCentre() -> Vector2:
	return _bgPos(Vector2(_size.x * 0.5, _size.y * 0.4))


func _addIconLock() -> void:
	_nodeUnlock = Node2D.new()
	_nodeUnlock.name = "_nodeUnlock"
	_imgLock = Sprite2D.new()
	_imgLock.name = "_imgLock"
	_imgLock.texture = ResMgr.getFrame("icon_lock_1.png")
	_imgLock.scale = Vector2.ONE * 0.8
	_nodeUnlock.add_child(_imgLock)
	_imgBg.add_child(_nodeUnlock)
	_nodeUnlock.position = _featureCentre()


func _addTextInfo() -> void:
	_txtInfo = Label.new()
	_txtInfo.name = "_txtInfo"
	_txtInfo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := LabelSettings.new()
	s.font = Utility.getDefaultFont()
	s.font_size = 22
	s.outline_color = Color.BLACK
	s.outline_size = 2
	_txtInfo.label_settings = s
	_txtInfo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_txtInfo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_imgBg.add_child(_txtInfo)
	_placeText()


func _placeText() -> void:
	var ms := _txtInfo.get_minimum_size()
	_txtInfo.size = Vector2(maxf(ms.x, _size.x), ms.y)
	_txtInfo.position = _bgPos(Vector2(_size.x / 2, _size.y * 0.9)) - _txtInfo.size * 0.5


## refreshIcon({featureId, level}): locked look, the feature picture fitted in the box, "Lv. N"; hides after 5 s
func refreshIcon(feature: Dictionary) -> void:
	setFeatureEnabled(false)
	_imgLock.modulate.a = 1.0
	_imgLock.texture = ResMgr.getFrame("icon_lock_1.png")
	_txtInfo.text = "Lv. " + str(feature.get("level", 0))
	_placeText()
	var tex := ResMgr.getFrame(UnlockFeatureData.getInstance().getIconFeatureById(int(feature.get("featureId", -1))))
	_imgFeature.texture = tex
	# meow.cc.fit(img, box - 10): scale down to fit, keep the centre
	var box := _size - Vector2(10, 10)
	var sz := tex.get_size() if tex else box
	var k := minf(box.x / sz.x, box.y / sz.y) if sz.x > 0 and sz.y > 0 else 1.0
	_imgFeature.size = sz * k
	_imgFeature.position = _featureCentre() - _imgFeature.size * 0.5
	_node.visible = true
	if _hideTween and _hideTween.is_valid():
		_hideTween.kill()
	_hideTween = create_tween()
	_hideTween.tween_interval(5.0)
	_hideTween.tween_callback(func(): _node.visible = false)


func setFeatureEnabled(b: bool) -> void:
	_imgFeature.modulate.a = 1.0 if b else 150 / 255.0


## runAnimUnlock(onFinish): the padlock shakes, opens (icon lights up), fades; three stars fly off
func runAnimUnlock(onFinish: Callable = Callable()) -> void:
	if _hideTween and _hideTween.is_valid():
		_hideTween.kill()
	_node.visible = true
	_onUnlockFinishedFunc = onFinish
	unlocking = true
	_imgLock.position = Vector2.ZERO
	var t := _imgLock.create_tween()
	t.tween_interval(10 / FPS)
	t.tween_callback(func():
		_imgLock.texture = ResMgr.getFrame("icon_lock_1_open.png")
		setFeatureEnabled(true))
	t.tween_interval(11 / FPS)
	t.tween_property(_imgLock, "modulate:a", 0.0, 12 / FPS)
	t.tween_interval(20 / FPS)
	t.tween_callback(_onUnlockFinished)
	# the shake (Cocos moveTo in the lock node, y up)
	var m := _imgLock.create_tween()
	m.tween_interval(1 / FPS)
	for p in [Vector2(-3.9, 2), Vector2(-2.76, -3.07), Vector2(-3, 0), Vector2(-0.48, -6.77), Vector2(-15.56, -9.43),
			Vector2(-4.66, -4.96), Vector2(0, 0)]:
		m.tween_property(_imgLock, "position", Vector2(p.x, -p.y), 1 / FPS)
	m.tween_interval(6 / FPS)
	m.tween_property(_imgLock, "position", Vector2(-5.01, -8.96), 2 / FPS)
	m.tween_property(_imgLock, "position", Vector2.ZERO, 4 / FPS)
	_addUnlockStar(8, 11, 20, 0.5, [[7, Vector2(-5.65, 29.77)], [13, Vector2(-42.50, 76.18)]])
	_addUnlockStar(10, 8, 9, 0.12, [[5, Vector2(-1.30, 18.12)], [8, Vector2(-39.15, -6.10)]])
	_addUnlockStar(8, 11, 20, 1.0, [[5, Vector2(47.08, -11.63)], [10, Vector2(63.97, -22.02)]])


## _addUnlockStar1..3: icon_star.png pops at (4.5, 22.18), spins, grows to `scaleTo` and flies along `moves`
func _addUnlockStar(delay: float, stay: float, spin: float, scaleTo: float, moves: Array) -> void:
	var star := Sprite2D.new()
	star.name = "star"
	star.texture = ResMgr.getFrame("icon_star.png")
	if star.texture == null:
		return
	_nodeUnlock.add_child(star, true)
	star.modulate.a = 0
	star.scale = Vector2.ONE * 0.1
	star.position = Vector2(4.50, -22.18)
	var d := delay / FPS
	var a := star.create_tween()
	a.tween_interval(d)
	a.tween_property(star, "modulate:a", 1.0, 1 / FPS)
	a.tween_interval(stay / FPS)
	a.tween_property(star, "modulate:a", 0.0, 6 / FPS)
	a.tween_callback(star.queue_free)
	var r := star.create_tween()
	r.tween_interval(d)
	r.tween_property(star, "rotation_degrees", 360.0, spin / FPS).as_relative()
	var s := star.create_tween()
	s.tween_interval(d)
	s.tween_property(star, "scale", Vector2.ONE * scaleTo, 5 / FPS)
	var mv := star.create_tween()
	mv.tween_interval(d)
	for mvs in moves:
		var p: Vector2 = mvs[1]
		mv.tween_property(star, "position", Vector2(p.x, -p.y), mvs[0] / FPS)


func _onUnlockFinished() -> void:
	unlocking = false
	if _onUnlockFinishedFunc.is_valid():
		_onUnlockFinishedFunc.call()


func isUnlocking() -> bool:
	return unlocking


func getContentSize() -> Vector2:
	return _size
