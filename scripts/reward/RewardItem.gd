## RewardItem — ported from src/game/reward/RewardNode.js (RewardItem + EffectLight, layout Res.ui_reward_item):
## an item icon with its "xN" amount, fitted to a design size (120 x 120), with an optional rotating light and
## jump / zoom-in actions. Zero-size node, origin = the centre of the design size (ccui.Widget anchor 0.5).
class_name RewardItem
extends BaseNode

const ITEM_DESIGN_SIZE := Vector2(120, 120)

var _id := 0
var _amount: float = 0
var _designSize := ITEM_DESIGN_SIZE
var _maxChar := 9
var _ccs: Control
var _imgItem: Control
var _txtAmount: Label
var lightEffect: EffectLight = null


static func create(itemId: int, itemAmount: float) -> RewardItem:
	var r := RewardItem.new()
	r.syncAllChild(Res.ui_reward_item)
	r.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(r._rootNode)
	r._ccs = r._rootNode
	r._imgItem = r.ui("_imgItem")
	r._txtAmount = r.ui("_txtAmount")
	LabelStyle.setFontSize(r._txtAmount, 40)
	r._initLight()
	r._initData(itemId, itemAmount)
	return r


func _initLight() -> void:
	lightEffect = EffectLight.new()
	_ccs.add_child(lightEffect)
	_ccs.move_child(lightEffect, 0)
	lightEffect.visible = false
	lightEffect.scale = Vector2(1.2, 1.2)


func _initData(itemId: int, itemAmount: float) -> void:
	if itemId == 0 or itemAmount == 0:
		return
	_id = itemId
	_amount = itemAmount
	var file := ItemUtils.getItemImage(_id)
	if file != "":
		Utility.reloadImageTexture(_imgItem, file)
	_updateTxtAmount()
	setDesignSize(_designSize)


func _updateTxtAmount() -> void:
	_txtAmount.text = GameUtils.formatTextAmountItem(_id, _amount, _maxChar)


func getDesignSize() -> Vector2: return _designSize


## the content takes `s`, the layout sits at (0.5, 0.6) of it
func setDesignSize(s: Vector2) -> void:
	_designSize = s
	_ccs.position = Vector2(0, -0.1 * s.y)
	_updateItemScale()


func setMaxChar(maxChar: int) -> void:
	_maxChar = maxChar
	_updateTxtAmount()


func _updateItemScale() -> void:
	_imgItem.pivot_offset = _imgItem.size * 0.5
	EventUiUtils.fitMax(_imgItem, _designSize.x, _designSize.y)
	# _txtAmount.y = -imgItem.height * scaleY * 0.5 - txt.height * 0.5 (Cocos, from the item centre)
	var itemCentre := EventUiUtils.getPos(_imgItem)
	EventUiUtils.setY(_txtAmount, itemCentre.y - _imgItem.size.y * _imgItem.scale.y * 0.5 - _txtAmount.size.y * 0.5)


func setDy(dy: float) -> void:
	EventUiUtils.setY(_txtAmount, EventUiUtils.getPos(_imgItem).y - dy)


func showLight() -> void:
	lightEffect.visible = true
	lightEffect.run()


func show_item(delay: float = 0) -> void:
	showLight()
	_zoomIn(_ccs, 0.2, 0.2, delay)
	Sound.playSoundEffect(SoundEffects.penalty_collect_gift)


func setFontSize(fontSize: int) -> void:
	LabelStyle.setFontSize(_txtAmount, fontSize)


## meow.action.zoomIn(node, duration, dscale, delay): 0 -> scale + dscale -> scale
static func _zoomIn(node: CanvasItem, duration: float, dscale: float, delay: float) -> void:
	var s: Vector2 = node.scale
	node.scale = Vector2.ZERO
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "scale", s + Vector2(dscale, dscale), duration)
	t.tween_property(node, "scale", s, duration)


func _jumpBy(offset: Vector2, height: float, duration: float, callback: Callable) -> void:
	var from := position
	var to := from + offset
	var t := create_tween()
	t.tween_method(func(k: float):
		position = from.lerp(to, k) + Vector2(0, -height * 4 * k * (1 - k)), 0.0, 1.0, duration)
	if callback.is_valid():
		t.tween_callback(callback)


## jumps 50 px high to a random point within +-50 px (Cocos offset, y up)
func jump(delay: float, callback: Callable = Callable()) -> void:
	_zoomIn(_ccs, 0.2, 0.2, delay)
	_jumpBy(Vector2(randi_range(-50, 50), -randi_range(-50, 50)), 50, 0.5, callback)


## pos: Godot position in the parent
func jumpTo(pos: Vector2, delay: float, callback: Callable = Callable()) -> void:
	_zoomIn(_ccs, 0.2, 0.2, delay)
	_jumpBy(pos - position, 150, 0.5, callback)


func getId() -> int: return _id
func getID() -> int: return _id
func getAmount() -> float: return _amount
func enableOutline(color: Color, s: int) -> void: LabelStyle.enableOutline(_txtAmount, color, s)
func setString(s: String) -> void: _txtAmount.text = s


# ──────────────────────── EffectLight ────────────────────────

## a pulsing glow and two counter-rotating ray images (additive)
class EffectLight extends Node2D:
	const FPS := 30.0
	var lightCircle: Sprite2D
	var imageLight1: Sprite2D
	var imageLight2: Sprite2D

	func _init() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		lightCircle = _sprite("wheel_eff_congrate.png", mat)
		imageLight1 = _sprite("wheel_eff_congrate2.png", mat)
		imageLight2 = _sprite("wheel_eff_congrate2.png", mat)

	func _sprite(frame: String, mat: Material) -> Sprite2D:
		var s := Sprite2D.new()
		s.texture = ResMgr.getTexture(frame)
		s.material = mat
		add_child(s)
		return s

	func run() -> void:
		for s in [lightCircle, imageLight1, imageLight2]:
			s.modulate.a = 0
		var f := lightCircle.create_tween().set_loops()
		f.tween_property(lightCircle, "modulate:a", 0.5, 120 / FPS)
		f.tween_property(lightCircle, "modulate:a", 0.0, 120 / FPS)
		for pair in [[imageLight1, 180.0], [imageLight2, -180.0]]:
			var s: Sprite2D = pair[0]
			var r := s.create_tween().set_loops()
			r.tween_property(s, "rotation_degrees", pair[1], 240 / FPS).as_relative()
			s.create_tween().tween_property(s, "modulate:a", 0.75, 0.2)
