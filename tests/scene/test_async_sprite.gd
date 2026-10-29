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
	# a disk cache picture: decoded on a worker thread, the texture set a frame or so later; two sprites of one url
	# share the decode, a sprite freed meanwhile is skipped
	var url := "http://127.0.0.1:9/disk_%d.png" % Time.get_ticks_usec()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	DirAccess.make_dir_recursive_absolute(AsyncSprite.CACHE_DIR)
	var f := FileAccess.open(AsyncSprite._cachePath(url), FileAccess.WRITE)
	f.store_buffer(img.save_png_to_buffer())
	f.close()
	var results := []
	var a := AsyncSprite.create(Vector2(32, 32), func(ok): results.append(ok))
	var b := AsyncSprite.create(Vector2(32, 32), func(ok): results.append(ok))
	var gone := AsyncSprite.create(Vector2(32, 32))
	add_child(a)
	add_child(b)
	a.updatePath(url)
	b.updatePath(url)
	gone.updatePath(url)
	gone.free()
	_check("disk decode not on the call", a.texture == null and AsyncSprite._diskPending.has(url))
	for i in 30:
		await get_tree().process_frame
		if results.size() >= 2:
			break
	_check("disk picture set on both sprites", a.texture != null and b.texture == a.texture and results == [true, true])
	_check("disk picture in the memory cache", AsyncSprite._memory.get(url) == a.texture and not AsyncSprite._diskPending.has(url))
	DirAccess.remove_absolute(AsyncSprite._cachePath(url))
	AsyncSprite._memory.erase(url)
	# a stale download (url B finished after the sprite moved on to A): cached under B only, not shown, A untouched
	var urlA := "http://127.0.0.1:9/a_%d.png" % Time.get_ticks_usec()
	var urlB := "http://127.0.0.1:9/b_%d.png" % Time.get_ticks_usec()
	a.updatePath(urlB)
	_check("new url drops the old picture", a.texture == null)
	a._reqUrl = urlB
	a.updatePath(urlA)
	_check("new url cancels the old request", a._reqUrl == "" or a._reqUrl == urlA)
	a._reqUrl = urlB  # as if B's response came anyway
	results.clear()
	a._onCompleted(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), img.save_png_to_buffer())
	_check("stale picture not shown", a.texture == null and results.is_empty())
	_check("stale picture cached under its own url", AsyncSprite._memory.has(urlB) and not AsyncSprite._memory.has(urlA)
		and not FileAccess.file_exists(AsyncSprite._cachePath(urlA)))
	DirAccess.remove_absolute(AsyncSprite._cachePath(urlB))
	AsyncSprite._memory.erase(urlB)
	a.queue_free()
	b.queue_free()
	await get_tree().process_frame
	return _fail
