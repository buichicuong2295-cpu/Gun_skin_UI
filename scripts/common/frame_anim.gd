## FrameAnim — cc.Animate of sprite frames (ActionUtils.frameByFrame / spriteFramesAnim) on a Sprite2D.
## loops <= 0 repeats forever; the callback runs when the last loop ends (frame stays on the last image like Cocos).
class_name FrameAnim
extends Node

var _sprite: Sprite2D
var _frames: Array[Texture2D] = []
var _delay := 1.0 / 30
var _loops := 1
var _time := 0.0
var _onDone := Callable()


## frameByFrame(name, frames, delay, repeat) on sprite; frames missing from the cache are skipped like the JS
static func play(sprite: Sprite2D, frameNames: Array, delay: float, loops: int = 1, onDone: Callable = Callable()) -> FrameAnim:
	var a := FrameAnim.new()
	a.name = "FrameAnim"
	a._sprite = sprite
	for f in frameNames:
		var t := ResMgr.getFrame(f)
		if t:
			a._frames.append(t)
	a._delay = maxf(delay, 0.0001)
	a._loops = loops
	a._onDone = onDone
	var old := sprite.get_node_or_null("FrameAnim")
	if old:
		old.free()
	sprite.add_child(a)
	if not a._frames.is_empty():
		sprite.texture = a._frames[0]
	return a


## spriteFramesAnim(prefix, nFrames, step, nDigits, delay, startIndex): prefix + zero-padded index + ".png"
static func names(prefix: String, nFrames: int, step: int = 1, nDigits: int = 1, startIndex: int = 0) -> Array:
	var out := []
	var i := startIndex
	while i < nFrames:
		out.append(prefix + str(i).pad_zeros(nDigits) + ".png")
		i += step
	return out


func _process(dt: float) -> void:
	if _frames.is_empty():
		return
	_time += dt
	var idx := int(_time / _delay)
	var n := _frames.size()
	if _loops > 0 and idx >= n * _loops:
		_sprite.texture = _frames[n - 1]
		var cb := _onDone
		queue_free()
		if cb.is_valid():
			cb.call()
		return
	_sprite.texture = _frames[idx % n]
