## Event22EffectBoom — ported from src/game/event/event22/view/Event22EffectBoom.js (layout Ccs.Event22Effect):
## quick-play bomb falls ("fall" timeline), explodes (spine), then the callback shows the rewards.
## TODO: the smoke trail (TimelineFx "fx_smoke_boom", timeline fx not ported).
class_name Event22EffectBoom
extends BaseNode

var _boomFallCallback: Callable
var _explosionCallback: Callable
var _spineBoom: EventSpine
var _spineExplosion: EventSpine
var _holderBoom: Control
var _holderExplosion: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	syncAllChild(Ccs.Event22Effect)
	_holderBoom = ui("_spineBoom")
	_holderExplosion = ui("_spineExplosion")
	_spineBoom = EventSpine.attach(_holderBoom, Res.spine_event22_boom, "animation", true)
	_spineExplosion = EventSpine.attach(_holderExplosion, Res.spine_event22_explosion, "animation", true)


func setBoomFallCallback(cb: Callable) -> void: _boomFallCallback = cb
func setExplosionCallback(cb: Callable) -> void: _explosionCallback = cb


func play() -> void:
	var eventPopup = Event22Module.getInstance().getPopup()
	modulate.a = 0  # playShowAnimation: fade in 0.2
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	var onFall := func():
		if _boomFallCallback.is_valid():
			_boomFallCallback.call()
		_holderExplosion.visible = true
		_spineExplosion.setAnimation(0, "animation", false)
		_holderBoom.visible = false
		if eventPopup:
			eventPopup.setBarrelVisible(false)
	if _action and _action.has_animation("fall"):
		_action.play("fall")
		_action.animation_finished.connect(func(_n): onFall.call(), CONNECT_ONE_SHOT)
	else:
		onFall.call()
	_spineExplosion.setCompleteListener(func(anim: String):
		if anim == "" or anim == "animation":
			_spineExplosion.setCompleteListener(Callable())
			get_tree().create_timer(1.0).timeout.connect(func():
				if not is_instance_valid(self):
					return
				if _explosionCallback.is_valid():
					_explosionCallback.call()
				var t := create_tween()  # hide(): fade out 0.2
				t.tween_property(self, "modulate:a", 0.0, 0.2)
				t.tween_callback(queue_free)
				if is_instance_valid(eventPopup):
					eventPopup.setBarrelVisible(true)))
