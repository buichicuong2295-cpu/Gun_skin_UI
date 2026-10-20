## FoxEffectLayer (EffectEatFox.js) and EffectEatPiranha (EffectEatPiranha.js): a big title + aura drops from 3x to
## its size where the effect plays, (fox: the aura spins 540 degrees), then shrinks into the cannon and the skill
## shows on the seat.
class_name EffectEatAura
extends RoomSkillEffect

var _isFox := true
var _root: Node2D
var _aura: Node2D


static func fox(p_room: RoomScene, p_user: GuiUserInRoom) -> EffectEatAura:
	var e := EffectEatAura.new(p_room, p_user)
	e.name = "FoxEffectLayer"
	e._isFox = true
	p_room.addSkillEffect(e)
	e.later(35 / 30.0, e._addAura)
	return e


static func piranha(p_room: RoomScene, p_user: GuiUserInRoom) -> EffectEatAura:
	var e := EffectEatAura.new(p_room, p_user)
	e.name = "EffectEatPiranha"
	e._isFox = false
	p_room.addSkillEffect(e)
	e.later(0.5, e._addAura)
	return e


func _addAura() -> void:
	var dcale := (1.0 if _isFox else 1.25) if user.isMine else 0.65
	_root = addRoot(effectPos(), 3.0 * dcale)
	if _isFox:
		_aura = sprite("fox_effect_aura.png", _root)
		_aura.scale = Vector2.ONE / 0.6
	else:
		var sp := SpineUtils.createFromAtlas(Res.spine_Piranha_atlas)
		if sp:
			sp.name = "spine"
			sp.scale = Vector2.ONE * 1.55
			_root.add_child(sp)
			sp.get_animation_state().set_animation("skill", false, 0)
	sprite("title_fox_effect.png" if _isFox else "title_piranha_effect.png", _root)
	var t := _root.create_tween()
	t.tween_property(_root, "scale", Vector2.ONE * dcale, 0.35)
	if _isFox:
		t.tween_callback(_rotateAura)
	else:
		t.tween_interval(0.75)
		t.tween_callback(_moveAuraToCannon)


## EaseSineIn(rotateBy(1.85, 540))
func _rotateAura() -> void:
	var t := _aura.create_tween()
	t.tween_property(_aura, "rotation_degrees", _aura.rotation_degrees + 540, 1.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_moveAuraToCannon)


func _moveAuraToCannon() -> void:
	moveRootToCannon(_root, func():
		if is_instance_valid(user):
			user.showSkill(RoomConstants.BuffId.FOX if _isFox else RoomConstants.BuffId.PIRANHA)
			showMyBuffGoldBoard()
		queue_free())
