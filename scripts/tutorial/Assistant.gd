## Assistant — ported from src/game/tutorial/Assistant.js
## The lobby helper pet (level <= 100, not reborn): it floats and blinks (pet_idle_0..6), its "!" bubble pops in;
## tap = the fish library on the guide tab.
## Zero-size node, origin = the pet centre (lobby content 80 x 110).
class_name Assistant
extends Control

const N_FRAMES_PET_ANIM := 7
const SIZE := Vector2(80, 110)

var _pet: TextureRect = null
var _callout: TextureRect = null
var _frame := 0


static func create() -> Assistant:
	var a := Assistant.new()
	a.name = "assistant"
	a._build()
	return a


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet = TextureRect.new()
	_pet.name = "_pet"
	_pet.texture = ResMgr.getFrame("pet_idle_0.png")
	if _pet.texture:
		_pet.size = _pet.texture.get_size()
	_pet.pivot_offset = _pet.size * 0.5
	_pet.position = -_pet.pivot_offset
	_pet.mouse_filter = Control.MOUSE_FILTER_STOP
	_pet.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_onPetClicked())
	add_child(_pet)
	_callout = TextureRect.new()
	_callout.name = "_callout"
	_callout.texture = ResMgr.getFrame("chat_info.png")
	_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _callout.texture:
		_callout.size = _callout.texture.get_size()
	# anchor (0.15, 0.1) at (pet w * 0.85, pet h * 0.55), y up
	_callout.pivot_offset = Vector2(_callout.size.x * 0.15, _callout.size.y * 0.9)
	_callout.position = Vector2(_pet.size.x * 0.85, _pet.size.y * 0.45) - _callout.pivot_offset
	_callout.visible = false
	_pet.add_child(_callout)
	idle()


func _ready() -> void:
	scale = Vector2.ZERO
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(_showCallout)


## floats 15 px, squashes, flips its 7 frames every 4/30 s
func idle() -> void:
	var y := _pet.position.y
	var m := _pet.create_tween().set_loops()
	m.tween_property(_pet, "position:y", y - 15, 1.0)
	m.tween_property(_pet, "position:y", y, 1.0)
	_pet.scale = Vector2(1.1, 0.9)
	var s := _pet.create_tween().set_loops()
	s.tween_property(_pet, "scale", Vector2.ONE, 1.0)
	s.tween_property(_pet, "scale", Vector2(1.1, 0.9), 1.0)
	var a := _pet.create_tween().set_loops()
	a.tween_callback(_updatePetAnim)
	a.tween_interval(4 / 30.0)


func _updatePetAnim() -> void:
	var tex := ResMgr.getFrame("pet_idle_%d.png" % _frame)
	if tex:
		_pet.texture = tex
	_frame = (_frame + 1) % N_FRAMES_PET_ANIM


func _showCallout() -> void:
	_callout.modulate.a = 0
	_callout.scale = Vector2.ONE * 0.5
	_callout.visible = true
	var t := _callout.create_tween()
	t.tween_property(_callout, "scale", Vector2.ONE * 0.65, 0.15)
	t.parallel().tween_property(_callout, "modulate:a", 1.0, 0.2)
	t.tween_property(_callout, "scale", Vector2.ONE * 0.55, 0.15)


func _onPetClicked() -> void:
	FishLibLayer.showLayer(null, FishConstant.FishLibTabIndex["Tutorial"])
	UserData.setBoolFromKey("TUTORIAL_ASSISTANT" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)), true)


func hide_() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)
