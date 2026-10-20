## EffectEatPhoenix.js: two fire bursts where the phoenix died (+ "add 30s" flying to the cannon when the skill was
## already on), else the "bảo đan" aura drops in, shakes, spins and shrinks into the cannon.
class_name EffectEatPhoenix
extends RoomSkillEffect

const POS_AURA := [Vector2(1, -7), Vector2(3, 0), Vector2(7, 0), Vector2(-7, 0), Vector2(-7, 7), Vector2(0, 0)]

var _p := Vector2.ZERO  # fish position (local)
var _isPlusTime := false
var _content: Node2D
var _aura: Sprite2D


## EffectUtils.showExplosion(user, room, position): position = the fish (Cocos)
static func create(p_room: RoomScene, p_user: GuiUserInRoom, fishPos: Vector2, plusTime: bool) -> EffectEatPhoenix:
	var e := EffectEatPhoenix.new(p_room, p_user)
	e.name = "EffectEatPhoenix"
	e._p = p_room.toView(fishPos)
	e._isPlusTime = plusTime
	p_room.addSkillEffect(e)
	e._step0()
	p_room.shakedByPhoenix()
	return e


func _step0() -> void:
	_createAnim(70, false)
	later(6 / 30.0, func():
		_createAnim(0, true)
		Sound.playSoundEffect(SoundEffects.explosion_phoenix))


## createAnim1 / createAnim2: phoenix_fire_ frames, scale 0.5 -> 4.5 and fade in 21/30 s
func _createAnim(fadeTo: int, second: bool) -> void:
	var s := Sprite2D.new()
	s.name = "anim2" if second else "anim1"
	s.position = _p
	s.scale = Vector2.ONE * 0.5
	add_child(s)
	FrameAnim.play(s, FrameAnim.names("phoenix_fire_", 6, 1, 2), 0.05)
	var dtime := 21 / 30.0
	var t := s.create_tween()
	t.tween_property(s, "scale", Vector2.ONE * 4.5, dtime)
	t.parallel().tween_property(s, "modulate:a", fadeTo / 255.0, dtime)
	if second:
		t.tween_interval(0.6)
	t.tween_callback(func():
		s.queue_free()
		if second and not _isPlusTime:
			_step1())
	if second and _isPlusTime:
		later(0.5, _createEffectPlus30s)


func _step1() -> void:
	var dcale := 1.0 if user.isMine else 0.65
	_content = addRoot(effectPos(), 3.0 * dcale)
	_content.name = "_content"
	_aura = sprite("phoenix_aura.png", _content)
	sprite("phoenix_text_baodan.png", _content)
	var t := _content.create_tween()
	t.tween_property(_content, "scale", Vector2.ONE * dcale, 0.35)
	t.tween_callback(_step2)


## the aura trembles: 20 steps of 0.025 s through POS_AURA
func _step2() -> void:
	var base := _content.position
	var t := _content.create_tween()
	for i in 20:
		var off: Vector2 = POS_AURA[i % POS_AURA.size()]
		t.tween_callback(func(): _content.position = base + screenOffset(off))
		t.tween_interval(0.025)
	t.tween_callback(_step3)


func _step3() -> void:
	var t := _aura.create_tween()
	t.tween_property(_aura, "rotation_degrees", _aura.rotation_degrees + 540, 1.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_step4)


func _step4() -> void:
	moveRootToCannon(_content, func():
		if is_instance_valid(user):
			user.showSkill(RoomConstants.BuffId.PHOENIX)
			showMyBuffGoldBoard()
		queue_free())


## "+30s" pulses 3 times where the fish died, then flies into the cannon
func _createEffectPlus30s() -> void:
	var s := sprite("add_30s.png", self)
	s.name = "sprite30s"
	s.position = _p
	s.rotation_degrees = room.myRotation
	s.scale = Vector2.ONE * 1.5
	var t := s.create_tween()
	for i in 3:
		t.tween_property(s, "scale", Vector2.ONE * 1.7, 0.25)
		t.tween_property(s, "scale", Vector2.ONE * 1.5, 0.25)
	t.tween_property(s, "position", cannonPos(), 0.35)
	t.parallel().tween_property(s, "scale", Vector2.ZERO, 0.35)
	t.tween_callback(queue_free)
