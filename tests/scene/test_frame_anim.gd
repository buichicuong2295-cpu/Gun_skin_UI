## FrameAnim chained on the same sprite (RoomScene.showGoldDrop: the coin's spin ends, its onDone plays the loop):
## the ending anim must not be freed while its _process runs (the engine reads the node again after the script
## returns: use after free, the iOS crash in Object::_notification_forward). It is detached and queued instead.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_frame_anim.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _frames(sprite: Sprite2D, a: FrameAnim) -> void:
	var tex := PlaceholderTexture2D.new()
	a._frames = [tex, tex, tex]
	sprite.texture = tex


func run() -> int:
	var sprite := Sprite2D.new()
	add_child(sprite)
	var state := {"first": null, "firstValid": false, "second": null}  # lambdas capture by value: shared through a dict
	var first := FrameAnim.play(sprite, [], 1.0 / 60, 1, func():
		var second := FrameAnim.play(sprite, [], 1.0 / 60, 0)
		_frames(sprite, second)
		state["second"] = second
		state["firstValid"] = is_instance_valid(state["first"]))
	state["first"] = first
	_frames(sprite, first)
	for i in 10:
		await get_tree().process_frame
	_check("the next anim is played", state["second"] != null and is_instance_valid(state["second"]))
	_check("the ending anim was not freed inside its own _process", state["firstValid"])
	_check("the ending anim is gone after the frame", not is_instance_valid(first))
	var anims := sprite.get_children().filter(func(c): return c is FrameAnim)
	_check("one anim on the sprite", anims.size() == 1 and anims[0] == state["second"])
	sprite.queue_free()
	return _fail
