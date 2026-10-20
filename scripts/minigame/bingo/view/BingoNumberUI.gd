## BingoNumber — ported from src/game/mini-game/menu/bingo/view/BingoNumberUI.js
## A called number: plate "hotpot_plate.png" with the dish of that number and the number below; it fades in with a
## blink and hops along the row of plates (listPos) as new numbers come. Node2D: origin = plate centre.
class_name BingoNumber
extends Node2D

const FIRST_SCALE := 1.0
const NORMAL_SCALE := 1.0
const NORMAL_OPACITY := 200

var value := 1
var listPos: Array = []
var s := FIRST_SCALE
var nodeNumber: Sprite2D = null
var dish: Sprite2D = null
var txtNumber: Label = null
var _tween: Tween = null


static func create(v: int) -> BingoNumber:
	var n := BingoNumber.new()
	n.value = v if v else 1
	n._initNumber()
	return n


func _initNumber() -> void:
	nodeNumber = Sprite2D.new()
	nodeNumber.texture = ResMgr.getTexture("hotpot_plate.png")
	nodeNumber.scale = Vector2.ONE * s
	add_child(nodeNumber)
	dish = Sprite2D.new()
	dish.texture = ResMgr.getTexture(BingoUtils.getImgDish(value))
	nodeNumber.add_child(dish)
	txtNumber = Label.new()
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = 50
	ls.outline_size = 4
	ls.outline_color = Color.BLACK
	ls.shadow_color = Color.BLACK
	ls.shadow_offset = Vector2(1, 1)
	ls.shadow_size = 1
	txtNumber.label_settings = ls
	txtNumber.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txtNumber.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	txtNumber.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodeNumber.add_child(txtNumber)
	_setText(str(value))


## (w / 2, 15) of the plate, Cocos y up
func _setText(t: String) -> void:
	txtNumber.text = t
	txtNumber.size = txtNumber.get_combined_minimum_size()
	var h := nodeNumber.texture.get_size().y if nodeNumber.texture else 0.0
	txtNumber.position = Vector2(0, h * 0.5 - 15) - txtNumber.size * 0.5


func setValue(v: int) -> void:
	value = v


func appear() -> void:
	showParticle()
	modulate.a = 0
	_play().tween_property(self, "modulate:a", 1.0, BingoScene.TIME_GET_NUMBER * 3 / 5)


func _play() -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	return _tween


## blink particles at the plate centre, gone after 4 s
func showParticle() -> void:
	var p := CCParticleSystem.create(Res.blink_plist)
	p.setAutoRemoveOnFinish(true)
	nodeNumber.add_child(p)
	p.position = Vector2.ZERO
	var t := p.create_tween()
	t.tween_interval(3.5)
	t.tween_property(p, "modulate:a", 0.0, 0.5)
	t.tween_callback(p.queue_free)


func showOnlyDish() -> void:
	dish.visible = false
	txtNumber.visible = false
	nodeNumber.texture = ResMgr.getTexture(BingoUtils.getImgDish(value))


func setStringValue(v: int) -> void:
	value = v
	_setText(str(value))
	nodeNumber.texture = ResMgr.getTexture(BingoUtils.getImgDish(value))


## Godot local positions in the number box
func setListPos(l: Array) -> void:
	listPos = l.duplicate()


## hop (15 px high) to the next plate, or fade out after the last one
func moveToNextPos() -> void:
	if listPos.is_empty():
		_play().tween_property(self, "modulate:a", 0.0, BingoScene.TIME_GET_NUMBER / 6.0)
		return
	var from := position
	var to: Vector2 = listPos.pop_front()
	_play().tween_method(func(k: float):
		position = from.lerp(to, k) + Vector2(0, -15 * 4 * k * (1 - k)), 0.0, 1.0, BingoScene.TIME_GET_NUMBER / 3.0)
