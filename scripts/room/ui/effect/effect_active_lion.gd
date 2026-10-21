## EffectActiveLion.js: the lion skill lands on the seat. Dark board (mine), the aura + "lion skill" title zoom in
## from 3x (0.35 s) with a shake, the aura spins 540 degrees (1.85 s ease-in), then everything shrinks into the extra
## gun slot; the seat shows the LION_AOE skill and the lion starts.
class_name EffectActiveLion
extends RoomSkillEffect

var _root: Node2D
var _bgr: ColorRect
var _aura: Sprite2D
var _icon: Sprite2D
var _callback := Callable()


static func create(p_room: RoomScene, p_user: GuiUserInRoom, callback: Callable = Callable()) -> EffectActiveLion:
	var e := EffectActiveLion.new(p_room, p_user)
	e.name = "EffectActiveLion"
	e._callback = callback
	p_room.addSkillEffect(e)
	e._setup()
	return e


func _setup() -> void:
	var isMe := user.isMine
	_root = addRoot(effectPos(), 1.0 if isMe else 0.6)
	_root.name = "_rootNode"
	_root.visible = false
	_bgr = addBlackLayer(120)
	_bgr.visible = isMe
	_aura = sprite("lion_effect_aura.png", _root)
	_aura.name = "_aura"
	_icon = sprite("text_lion_skill.png", _root, Vector2(0, 10))
	_icon.name = "_icon"
	later(0.1, _playEffectActive)


func _playEffectActive() -> void:
	var s := _root.scale.x
	_root.scale = Vector2.ONE * s * 3
	_root.visible = true
	_root.modulate.a = 0
	var t := _root.create_tween()
	t.tween_property(_root, "scale", Vector2.ONE * s, 0.35)
	t.parallel().tween_property(_root, "modulate:a", 1.0, 0.35)
	t.tween_callback(_rotateAura)
	# createHorizontalShake(5, 0.005, 0.015, 5) twice
	var base := _root.position
	var sh := create_tween()
	for i in 10:
		sh.tween_property(_root, "position", base + screenOffset(Vector2(5, 0)), 0.015)
		sh.tween_property(_root, "position", base, 0.015)
		sh.tween_property(_root, "position", base + screenOffset(Vector2(-5, 0)), 0.015)
		sh.tween_property(_root, "position", base, 0.015)
		sh.tween_interval(0.005)


func _rotateAura() -> void:
	var t := _aura.create_tween()
	t.tween_property(_aura, "rotation_degrees", _aura.rotation_degrees + 540, 1.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_moveAuraToCannon)


## into the extra gun slot (getExtraGunPosition)
func _moveAuraToCannon() -> void:
	var t := _root.create_tween()
	t.tween_property(_root, "position", room.toView(user.getExtraGunPosition()), 0.27)
	t.parallel().tween_property(_root, "scale", Vector2.ZERO, 0.25)
	t.tween_callback(func():
		if is_instance_valid(user):
			user.showSkill(RoomConstants.BuffId.LION_AOE)
		if _callback.is_valid():
			_callback.call()
		queue_free())
	if _bgr.visible:
		_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)
