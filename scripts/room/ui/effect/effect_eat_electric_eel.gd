## EffectEatElectricEel.js: dark board (mine), ElectricFx spine with the level skin + lightning, the level titles
## pop, then the effect shrinks away and the skill shows on the seat.
class_name EffectEatElectricEel
extends RoomSkillEffect

var _root: Node2D
var _bgr: ColorRect
var _aura: SpineSprite
var _lightning: SpineSprite
var _text1: Sprite2D
var _text2: Sprite2D
var _text3: Sprite2D
var _callback := Callable()


static func create(p_room: RoomScene, p_user: GuiUserInRoom, callback: Callable = Callable()) -> EffectEatElectricEel:
	var e := EffectEatElectricEel.new(p_room, p_user)
	e.name = "EffectEatElectricEel"
	e._callback = callback
	p_room.addSkillEffect(e)
	e._setup()
	return e


static func getSkin(level: int) -> String:
	match level:
		2: return "2LanToaRong"
		3: return "3SieuLanToa"
	return "1BanLanToa"


static func getText(level: int) -> Dictionary:
	var l := level if level in [1, 2, 3] else 1
	return {"text1": "text_electric_skill_1_%d.png" % l, "text2": "text_electric_skill_2_%d.png" % l}


func _setup() -> void:
	var isMe := user.isMine
	var pos := Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.54) if isMe else RoomUtil.getPosEffectFoxPhoenix(user._chair)
	_root = addRoot(pos, 1.0 if isMe else 0.5)
	_root.name = "_rootNode"
	_root.visible = false
	_bgr = addBlackLayer(120)
	_bgr.visible = isMe
	_lightning = _spine(Res.spine_fx_lightning, "_lightning")
	_aura = _spine(Res.spine_fx_electric_fx_atlas, "_aura")
	# the JS reads the level before this.user is set -> level of user -1 (default texts); replaced in playEffectActive
	var textInfo := getText(1)
	_text1 = sprite(textInfo["text2"], _root, Vector2(4, -39.33))
	_text2 = sprite(textInfo["text1"], _root, Vector2(-4.33, 47.67))
	_text3 = sprite(textInfo["text1"], _root, Vector2(-4.33, 47.67))
	for t in [_text1, _text2, _text3]:
		t.visible = false
	later(0.2, _playEffectActive)


func _spine(atlas: String, n: String) -> SpineSprite:
	var s := SpineUtils.createFromAtlas(atlas)
	if s:
		s.name = n
		s.position = Vector2(0, 100)  # y = -100 (Cocos)
		s.get_animation_state().set_time_scale(1.2)
		_root.add_child(s)
	return s


func _userId() -> int:
	return user.userInfo["userId"] if user.userInfo else -1


func _playEffectActive() -> void:
	var level := SkillInfo.getElectricLevel(_userId())
	var textInfo := getText(level)
	_root.visible = true
	if _aura:
		_aura.get_skeleton().set_skin_by_name(getSkin(level))
		_aura.get_skeleton().set_slots_to_setup_pose()
		_aura.get_animation_state().set_animation("start", false, 0)
	if _lightning:
		_lightning.get_animation_state().set_animation("animation", false, 0)
	later(1.25, _finishEffect)
	Sound.playSoundEffect(SoundEffects.electric_popup)
	_text1.texture = ResMgr.getFrame(textInfo["text2"])
	_text2.texture = ResMgr.getFrame(textInfo["text1"])
	_text3.texture = ResMgr.getFrame(textInfo["text2"])


func _finishEffect() -> void:
	later(2.5, _moveAuraToCannon)
	var fps := 30.0
	_text1.visible = true
	_text1.modulate.a = 0
	_text1.scale = Vector2.ONE * 2
	var t1 := _text1.create_tween().set_parallel()
	t1.tween_property(_text1, "scale", Vector2.ONE, 15 / fps)
	t1.tween_property(_text1, "modulate:a", 1.0, 15 / 60.0)
	_text2.visible = true
	_text2.modulate.a = 1
	_text2.scale = Vector2.ONE
	var t2 := _text2.create_tween()
	t2.tween_property(_text2, "scale", Vector2.ONE * 1.6, 6 / fps).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t2.tween_property(_text2, "scale", Vector2.ONE, 6 / fps).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_text3.visible = true
	_text3.modulate.a = 0
	_text3.scale = Vector2.ONE
	var t3 := _text3.create_tween()
	t3.tween_interval(10 / fps)
	t3.tween_callback(func(): _text3.modulate.a = 80 / 255.0)
	t3.tween_property(_text3, "scale", Vector2.ONE * 1.7, 20 / fps)
	t3.parallel().tween_property(_text3, "modulate:a", 0.0, 20 / fps)


func _moveAuraToCannon() -> void:
	var t := _root.create_tween()
	t.tween_property(_root, "scale", Vector2.ZERO, 0.25)
	t.tween_callback(func():
		if is_instance_valid(user):
			user.showSkill(RoomConstants.BuffId.ELECTRIC_EEL)
		if _callback.is_valid():
			_callback.call()
		if is_instance_valid(user):
			showMyBuffGoldBoard()
		queue_free())
	_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)
