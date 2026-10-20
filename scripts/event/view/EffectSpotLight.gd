## EffectSpotLight — ported from src/game/effect/EffectSpotLight.js: 4 coloured additive spot lights sweeping for
## 5 s, then fading out and removed. Node2D: origin = the Cocos position; setY() moves the lights' feet (y up).
class_name EffectSpotLight
extends Node2D

const FPS := 30.0

var listSpriteLight: Array = []  # Sprite2D


static func create() -> EffectSpotLight:
	var e := EffectSpotLight.new()
	e._addLight()
	return e


func _addLight() -> void:
	var tex := ResMgr.getFrame("Spot_Light.png")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD  # setBlendFunc(SRC_ALPHA, ONE)
	for i in 4:
		var s := Sprite2D.new()
		s.texture = tex
		s.material = mat
		s.modulate.a = 0
		s.centered = false
		if tex:
			s.offset = Vector2(-tex.get_size().x * 0.5, -tex.get_size().y)  # anchor (0.5, 0)
		add_child(s)
		listSpriteLight.append(s)
	_setup(0, 6, Vector2(-45, -30), Color8(255, 218, 79))
	_setup(1, -6, Vector2(45, -30), Color8(255, 218, 79))
	_setup(2, 6, Vector2(-115, -40), Color8(116, 221, 255))
	_setup(3, -6, Vector2(115, -40), Color8(255, 116, 217))


func _setup(i: int, rot: float, p: Vector2, c: Color) -> void:
	var s: Sprite2D = listSpriteLight[i]
	s.rotation_degrees = rot
	s.position = Vector2(p.x, -p.y)
	s.modulate = Color(c, 0)


func _rotSeq(s: Sprite2D, delay: float, steps: Array) -> void:
	var t := s.create_tween()
	t.tween_interval(delay / FPS)
	for st in steps:
		t.tween_property(s, "rotation_degrees", float(st[1]), st[0] / FPS)


func run() -> void:
	for i in [0, 1]:
		var t: Tween = listSpriteLight[i].create_tween()
		t.tween_interval(3 / FPS)
		t.tween_property(listSpriteLight[i], "modulate:a", 0.85, 6 / FPS)
	for i in [2, 3]:
		listSpriteLight[i].create_tween().tween_property(listSpriteLight[i], "modulate:a", 0.8, 5 / FPS)
	_rotSeq(listSpriteLight[0], 10, [[49, -11], [36, -21.44], [28, 6], [49, -11], [68, -18]])
	_rotSeq(listSpriteLight[1], 10, [[49, 20], [36, 34], [28, -6], [49, 20], [36, 34], [32, 12]])
	_rotSeq(listSpriteLight[2], 10, [[41, -41], [36, 34], [69, 0.89], [41, -41], [79, -27]])
	_rotSeq(listSpriteLight[3], 5, [[5, -0.89], [41, 41], [69, -0.89], [41, 41], [79, 27]])
	var h := create_tween()  # scheduleOnce(hide, 150 / fps)
	h.tween_interval(150 / FPS)
	h.tween_callback(hide_light)


func setY(y: float) -> void:
	for s in listSpriteLight:
		s.position.y = -y


func hide_light() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 1)
	t.tween_callback(queue_free)
