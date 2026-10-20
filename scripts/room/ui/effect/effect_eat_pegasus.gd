## EffectEatPegasus.js: dark board (mine), the PegasusSkillEffect_<level> timeline with its arrow particles and the
## "+n% attack speed" text, then it shrinks away; the skill shows on the seat and my pegasus gold board comes up.
class_name EffectEatPegasus
extends RoomSkillEffect

const LAYOUTS := [Ccs.PegasusSkillEffect_1, Ccs.PegasusSkillEffect_2, Ccs.PegasusSkillEffect_3]
const PARTICLES := [Res.particle_arrow_1, Res.particle_arrow_2, Res.particle_arrow_3]

var _root: Node2D
var _bgr: ColorRect
var _effect: Control
var _level := 1
var _callback := Callable()


static func create(p_room: RoomScene, p_user: GuiUserInRoom, callback: Callable, fishType: int) -> EffectEatPegasus:
	var e := EffectEatPegasus.new(p_room, p_user)
	e.name = "EffectEatPegasus"
	e._callback = callback
	e._level = fishType - 70
	p_room.addSkillEffect(e)
	e._setup()
	return e


func _setup() -> void:
	var isMe := user.isMine
	_root = addRoot(effectPos(), 1.0 if isMe else 0.5)
	_root.name = "_rootNode"
	_root.visible = false
	_bgr = addBlackLayer(120)
	_bgr.visible = isMe
	later(0.4, _playEffectActive)


func _playEffectActive() -> void:
	var userId: int = user.userInfo["userId"] if user.userInfo else -1
	var info := SkillInfo.getPegasusInfo(userId)
	var level := info.level if info else _level
	var bonus = info.bonusAttackSpeed if info else 10
	var attribute := Localization.text("txt_plus_attack_speed").replace("@n@", _numStr(bonus))
	_effect = createAnim(level)
	_effect.name = "_effect"
	_effect.position = -RoomUtil.WIN_SIZE * 0.5  # (-winSize / 2) around the root
	_root.add_child(_effect)
	for n in ["txt_attribute", "txt_attribute_1", "txt_attribute_2"]:
		var l := _effect.find_child(n, true, false) as Label
		if l:
			l.text = attribute
	_root.visible = true
	later(1.25, func(): later(1.8, _moveAuraToCannon))
	var ap := _effect.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap and ap.has_animation("default"):
		ap.play("default")


## Number.toString: 25 -> "25", 25.5 -> "25.5"
static func _numStr(v) -> String:
	return str(int(v)) if float(v) == floorf(float(v)) else str(v)


## EffectEatPegasus.createAnim(level): the layout + PegasusSkillEffectBehavior.addParticle on both particle nodes
static func createAnim(level: int) -> Control:
	var i := clampi(level, 1, 3) - 1
	if level < 1 or level > 3:
		i = 0
	var effect := (load(LAYOUTS[i]) as PackedScene).instantiate() as Control
	for n in ["node_particle_1", "node_particle_2"]:
		var holder := effect.find_child(n, true, false)
		if holder:
			UIUtils.addParticleEffect(holder, PARTICLES[i], Vector2.ZERO, false)
	return effect


func _moveAuraToCannon() -> void:
	var t := _root.create_tween()
	t.tween_property(_root, "scale", Vector2.ZERO, 0.25)
	t.tween_callback(func():
		if is_instance_valid(user):
			user.showSkill(RoomConstants.BuffId.PEGASUS)
		if _callback.is_valid():
			_callback.call()
		if is_instance_valid(user) and user.isMine and is_instance_valid(room):
			room.setPannelPegasusBuffGold(true)
		queue_free())
	_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)
