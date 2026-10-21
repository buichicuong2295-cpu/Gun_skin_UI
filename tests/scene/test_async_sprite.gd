## AsyncSprite: a url set before the node is in the tree waits for it (an HTTPRequest needs the tree), only the latest
## url loads. Offline: the request itself may fail, only the start is checked.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_async_sprite.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var s := AsyncSprite.create(Vector2(64, 64))
	s.updatePath("http://127.0.0.1:9/a_%d.png" % Time.get_ticks_usec())
	var url2 := "http://127.0.0.1:9/b_%d.png" % Time.get_ticks_usec()
	s.updatePath(url2)
	_check("no request outside the tree", s._http == null)
	add_child(s)
	await get_tree().process_frame
	_check("request once in the tree", s._http != null and s._url == url2)
	s.queue_free()
	await get_tree().process_frame
	return _fail
