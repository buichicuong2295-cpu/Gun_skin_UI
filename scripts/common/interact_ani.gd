## InteractAni — ported subset of src/game/room/logic/interact/InteractAni.js (+ labelGoldPlusPool, poolIngame.js)
## createEffectReceivedGold: "+gold" yellow label with the small gold icon that pops, floats and fades.
## pos is a Cocos point (y up) in parent's space. Labels are created per call (no pool needed in Godot).
## TODO(GĐ2): rose / heart interaction effects (createEffectRoseMove ...) with the room interact port
class_name InteractAni
extends RefCounted


## labelGoldPlusPool.get(num) + reset: TextWithIcon "+num", default font 40, yellow, icon x1.2, black shadow (2, -2)
static func _createGoldLabel(num: float) -> TextWithIcon:
	var label := TextWithIcon.create(("" if num < 0 else "+") + MeowUtils.numberToStringWithComma(num),
		Utility.getDefaultFont(), 40, "common_small_gold.png")
	label.setColor(Color.YELLOW)
	label.setIconScale(1.2)
	var s := Utility._settings(label._text)
	s.shadow_color = Color.BLACK
	s.shadow_offset = Vector2(2, 2)
	s.shadow_size = 0
	return label


## createEffectReceivedGold(parent, gold, pos, rotate, func, scale): returns the label (TextWithIcon) so callers can
## recolor it (setColor / enableOutline) like the JS code does
static func createEffectReceivedGold(parent: Node, gold: float, pos: Vector2, rotate: float = 0.0,
		callback: Callable = Callable(), scale: float = 1.0) -> TextWithIcon:
	if not is_instance_valid(parent):
		return null
	if scale == 0:
		scale = 1.0
	var label := _createGoldLabel(gold)
	label.name = "gold"
	label.z_index = 111
	parent.add_child(label)
	label.position = UIUtils.cocosToLocal(parent, pos)
	label.rotation_degrees = rotate
	label.modulate.a = 0.0  # fadeIn from the pool's reset opacity: Cocos starts it visible then fades in
	var dmove := 50.0 if rotate == 0 else -50.0
	# EaseQuadraticActionOut(moveBy(0.7, (-5, dmove)))  (Cocos y up -> Godot -dmove)
	var m := label.create_tween()
	m.tween_property(label, "position", label.position + Vector2(-5, -dmove), 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var t := label.create_tween()
	t.tween_property(label, "scale", Vector2.ONE * 1.25 * scale, 0.2)
	t.parallel().tween_property(label, "modulate:a", 1.0, 0.2)
	t.tween_interval(0.3)
	if callback.is_valid():
		t.tween_callback(callback)
	t.tween_property(label, "scale", Vector2.ONE * scale, 0.3)
	t.parallel().tween_property(label, "modulate:a", 0.0, 0.2)
	t.tween_callback(label.queue_free)
	return label
