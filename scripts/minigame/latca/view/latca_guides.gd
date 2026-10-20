## LatCaGuides — ported from src/game/mini-game/menu/LatCa/ui/EffectGuide.js and LatCaGuideOpenCard.js
## (+ _ccs.LatCaGuideOpenCard in src/game/_ccs/minigames/latca/latca-billiard.js)
## EffectGuide: pulsing circles + tapping hand over the bet button ("chạm để đặt"); GuideShowCard adds a text.
## OpenCard: arrow + "chạm để mở" bubble over my ball, bobbing once.
## Both are Node2D with Cocos coordinates flipped (x, -y).
class_name LatCaGuides
extends RefCounted

## EffectGuideType
const GuideBet := 0
const GuideShowCard := 1


static func _sprite(frame: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ResMgr.getTexture(frame)
	return s


## new EffectGuide(type)
static func createEffectGuide(type: int) -> EffectGuide:
	var g := EffectGuide.new()
	g.name = "EffectGuide"
	g.type = type
	g._build()
	return g


static func createOpenCard() -> OpenCard:
	var g := OpenCard.new()
	g.name = "LatCaGuideOpenCard"
	g._build()
	return g


class EffectGuide extends Node2D:
	const P1 := Vector2(-1.30, 18.47)
	const HAND := Vector2(143.17, 245.56)
	const HAND2 := Vector2(123.17, 225.56)
	var type := 0
	var effect1: Sprite2D
	var effect2: Sprite2D
	var hand: Sprite2D
	var _tweens: Array = []

	func _build() -> void:
		effect1 = LatCaGuides._sprite("latca/Chamdedat_Effect.png")
		effect1.position = P1
		effect1.modulate.a = 0
		effect1.scale = Vector2.ONE * 1.4
		add_child(effect1)
		effect2 = LatCaGuides._sprite("latca/Chamdedat_Effect.png")
		effect2.position = P1
		effect2.scale = Vector2.ONE * 0.4
		add_child(effect2)
		hand = LatCaGuides._sprite("hand_1.png")
		hand.position = HAND
		hand.rotation_degrees = -45
		add_child(hand)
		if type == LatCaGuides.GuideShowCard:
			var label := Utility.createText(Localization.text("TXT_LATCA_GUIDE_OPEN"), 50)
			Utility.setOutline(label, Color8(128, 0, 128), 3)
			add_child(label)
			label.size = label.get_combined_minimum_size()
			label.position = P1 - label.size * 0.5

	func _loop(n: Node) -> Tween:
		var t := n.create_tween().set_loops()
		_tweens.append(t)
		return t

	func show_guide() -> void:
		for t in _tweens:
			t.kill()
		_tweens = []
		effect1.modulate.a = 0
		effect1.scale = Vector2.ONE * 1.4
		var a := _loop(effect1)
		a.tween_property(effect1, "modulate:a", 76.5 / 255, 0.4)
		a.tween_property(effect1, "modulate:a", 1.0, 0.27)
		a.tween_property(effect1, "modulate:a", 0.0, 0.67)
		var b := _loop(effect1)
		b.tween_property(effect1, "scale", Vector2.ONE, 0.67)
		b.tween_property(effect1, "scale", Vector2.ONE * 1.1, 0.67)
		b.tween_callback(func(): effect1.scale = Vector2.ONE * 1.4)
		effect2.modulate.a = 0
		effect2.scale = Vector2.ONE * 0.4
		var c := _loop(effect2)
		c.tween_interval(0.23)
		c.tween_property(effect2, "modulate:a", 178.5 / 255, 0.53)
		c.tween_property(effect2, "modulate:a", 0.0, 0.4)
		c.tween_interval(0.167)
		var d := _loop(effect2)
		d.tween_interval(0.10)
		d.tween_property(effect2, "scale", Vector2.ONE, 0.67)
		d.tween_property(effect2, "scale", Vector2.ONE * 1.2, 0.4)
		d.tween_interval(0.167)
		d.tween_callback(func(): effect2.scale = Vector2.ONE * 0.4)
		hand.position = HAND
		hand.scale = Vector2.ONE
		var e := _loop(hand)
		e.tween_interval(0.5)
		e.tween_property(hand, "scale", Vector2.ONE * 0.95, 0.167)
		e.tween_property(hand, "scale", Vector2.ONE, 0.33)
		e.tween_interval(0.33)
		var f := _loop(hand)
		f.tween_property(hand, "position", HAND2, 0.67)
		f.tween_property(hand, "position", HAND, 0.67)


class OpenCard extends Node2D:
	var root: Node2D
	var textGlow: Sprite2D

	func _build() -> void:
		root = Node2D.new()
		root.position = Vector2(0, -15)
		add_child(root)
		var arrow := LatCaGuides._sprite("latca/arrow.png")
		arrow.centered = false
		var asz := arrow.texture.get_size() if arrow.texture else Vector2(54, 55)
		arrow.offset = Vector2(-asz.x * 0.5, -asz.y * (1 - 0.17))  # anchor (0.5, 0.17)
		root.add_child(arrow)
		var nodeText := Node2D.new()
		nodeText.position = Vector2(0, -68.7)
		root.add_child(nodeText)
		textGlow = LatCaGuides._sprite("latca/bg_text.png")
		textGlow.modulate.a = 178.0 / 255
		nodeText.add_child(textGlow)
		var txt := Utility.createText(Localization.text("txt_LatCa_touch_to_open"), 22)
		nodeText.add_child(txt)
		txt.size = txt.get_combined_minimum_size()
		txt.position = -txt.size * 0.5

	## show(): playCCSAnimIdle() once — glow 178 -> 255, root bobs 15 px (25 fps)
	func show_guide() -> void:
		textGlow.modulate.a = 1.0
		root.position = Vector2.ZERO
		var g := textGlow.create_tween()
		g.tween_property(textGlow, "modulate:a", 178.0 / 255, 15.0 / 25)
		g.tween_property(textGlow, "modulate:a", 1.0, 15.0 / 25)
		var r := root.create_tween()
		r.tween_property(root, "position", Vector2(0, -15), 15.0 / 25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		r.tween_property(root, "position", Vector2.ZERO, 15.0 / 25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
