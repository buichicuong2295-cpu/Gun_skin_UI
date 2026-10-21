## EndlessBossSpine — the ck.Spine calls of the boss mode play on an EventSpine (which has setAnimation with the mixes,
## setMix, setTimeScale, clearTracks): pause / resume, setAnimationsMix, callbacks per animation, runAnimation,
## changeSkin, jumpToAnimationPercent.
class_name EndlessBossSpine
extends EventSpine

## animation name -> Callable (ck.Spine.setAnimationCallback)
var _animCallbacks := {}
var _timeScale := 1.0
var _paused := false


static func make(atlas: String, anim: String = "", loop: bool = true) -> EndlessBossSpine:
	var s := EndlessBossSpine.new()
	s._sprite = SpineUtils.createFromAtlas(atlas)
	if s._sprite:
		s.add_child(s._sprite)
		s._sprite.animation_completed.connect(s._onCompleted)
		if anim != "":
			s.setAnimation(0, anim, loop)
	return s


func _state() -> SpineAnimationState:
	return _sprite.get_animation_state() if _sprite else null


func _hasAnim(anim: String) -> bool:
	return _sprite != null and _sprite.skeleton_data_res != null and _sprite.skeleton_data_res.find_animation(anim) != null


## ck.Spine.runAnimation(name, loop = false)
func runAnimation(anim: String, loop: bool = false) -> void:
	setAnimation(0, anim, loop)


func changeSkin(skin: String) -> void:
	setSkin(skin)


## ck.Spine.setAnimationsMix(from (name or names), to (name or names), duration)
func setAnimationsMix(from, to, duration: float) -> void:
	var froms: Array = from if from is Array else [from]
	var tos: Array = to if to is Array else [to]
	for f in froms:
		for t in tos:
			setMix(f, t, duration)


func setAnimationCallback(anim: String, callback: Callable) -> void:
	_animCallbacks[anim] = callback


func setTimeScale(ts: float) -> void:
	_timeScale = ts
	var st := _state()
	if st:
		st.set_time_scale(0.0 if _paused else ts)


func pauseAnimation() -> void:
	_paused = true
	setTimeScale(_timeScale)


func resumeAnimation() -> void:
	_paused = false
	setTimeScale(_timeScale)


## seconds of the animation on track 0
func getCurrentAnimationDuration() -> float:
	var st := _state()
	if not st:
		return 0
	var e = st.get_current(0)
	return e.get_animation().get_duration() if e and e.get_animation() else 0.0


func jumpToAnimationPercent(percent: float) -> void:
	var st := _state()
	if not st:
		return
	var e = st.get_current(0)
	if e and e.get_animation():
		e.set_track_time(e.get_animation().get_duration() * percent / 100.0)


func _onCompleted(s, state, entry) -> void:
	super(s, state, entry)
	var anim = entry.get_animation() if entry else null
	var n: String = anim.get_name() if anim else ""
	var cb: Callable = _animCallbacks.get(n, Callable())
	if cb.is_valid():
		cb.call()
