## BingoGuideUI — ported from src/game/mini-game/menu/bingo/view/BingoGuideUI.js
## "Tap to bet" guide over the bet button: two pulsing rings ("Chamdedat_Effect.png") and a tapping hand.
## Node2D: origin = guide centre. JS show(isHand) -> showGuide(isHand).
class_name BingoGuideUI
extends Node2D

const HAND_POS := Vector2(143.17, 245.56)  # Cocos (143.17, -245.56)

var _effect1: Sprite2D = null
var _effect2: Sprite2D = null
var _hand: Sprite2D = null
var _tweens: Array = []


func _init() -> void:
	_effect1 = _sprite("Chamdedat_Effect.png", Vector2(-1.30, 0))
	_effect1.modulate.a = 0
	_effect1.scale = Vector2.ONE * 1.4
	_effect2 = _sprite("Chamdedat_Effect.png", Vector2(-1.30, 0))
	_effect2.scale = Vector2.ONE * 0.4
	_hand = _sprite("hand_1.png", HAND_POS)
	_hand.rotation_degrees = -45


func _sprite(frame: String, p: Vector2) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = ResMgr.getTexture(frame)
	sp.position = p
	add_child(sp)
	return sp


func _loop(node: Node) -> Tween:
	var t := node.create_tween().set_loops()
	_tweens.append(t)
	return t


func showGuide(isHand: bool) -> void:
	for t in _tweens:
		t.kill()
	_tweens = []
	_effect1.modulate.a = 0
	_effect1.scale = Vector2.ONE * 1.4
	var a := _loop(_effect1)
	a.tween_property(_effect1, "modulate:a", 76.5 / 255, 0.4)
	a.tween_property(_effect1, "modulate:a", 1.0, 0.27)
	a.tween_property(_effect1, "modulate:a", 0.0, 0.67)
	var b := _loop(_effect1)
	b.tween_property(_effect1, "scale", Vector2.ONE, 0.67)
	b.tween_property(_effect1, "scale", Vector2.ONE * 1.1, 0.67)
	b.tween_callback(func(): _effect1.scale = Vector2.ONE * 1.4)
	_effect2.modulate.a = 0
	_effect2.scale = Vector2.ONE * 0.4
	var c := _loop(_effect2)
	c.tween_interval(0.23)
	c.tween_property(_effect2, "modulate:a", 178.5 / 255, 0.53)
	c.tween_property(_effect2, "modulate:a", 0.0, 0.4)
	c.tween_interval(0.167)
	var d := _loop(_effect2)
	d.tween_interval(0.10)
	d.tween_property(_effect2, "scale", Vector2.ONE, 0.67)
	d.tween_property(_effect2, "scale", Vector2.ONE * 1.2, 0.4)
	d.tween_interval(0.167)
	d.tween_callback(func(): _effect2.scale = Vector2.ONE * 0.4)
	if isHand:
		_hand.position = HAND_POS
		_hand.scale = Vector2.ONE
		var e := _loop(_hand)
		e.tween_interval(0.5)
		e.tween_property(_hand, "scale", Vector2.ONE * 0.95, 0.167)
		e.tween_property(_hand, "scale", Vector2.ONE, 0.33)
		e.tween_interval(0.33)
		var f := _loop(_hand)
		f.tween_property(_hand, "position", Vector2(123.17, 225.56), 0.67)
		f.tween_property(_hand, "position", HAND_POS, 0.67)
	else:
		_hand.visible = false
