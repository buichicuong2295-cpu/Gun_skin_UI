## The per-frame / per-tick costs of the jelly boss (Megalot) board: the gold counter (HtmlText.setString every frame
## while it counts), the random avatar pool read (AvatarModule.getListStorageAvatar, 200 urls), a 200 px avatar
## picture decode (AsyncSprite._decode) and a circle avatar build.
## Before the ResMgr texture cache the counter's <img> gold icon was loaded from disk on every setString (2.9 ms on PC,
## the jelly boss lag on a Galaxy A10); the pool was parsed from JSON on every pick (0.45 ms).
## godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_megalot_perf.gd
extends Node

const N := 200

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _ms(t0: int, n: int) -> float:
	return (Time.get_ticks_usec() - t0) / 1000.0 / n


func run() -> int:
	var txt := HtmlText.new()
	add_child(txt)
	var t0 := Time.get_ticks_usec()
	for i in N:
		txt.setString(Megalot.TXT_GOLD.replace("{value}", MeowUtils.formatNumber(123456789 + i * 1234, 13, true)))
	var setStringMs := _ms(t0, N)
	print("gold setString        %.3f ms" % setStringMs)
	_check("gold counter setString < 0.5 ms", setStringMs < 0.5)
	t0 = Time.get_ticks_usec()
	for i in N:
		ResMgr.getTexture("common_small_gold.png")  # nothing holds it between the calls
	var texMs := _ms(t0, N)
	print("getTexture            %.3f ms" % texMs)
	_check("getTexture of an unheld frame < 0.1 ms", texMs < 0.1)
	# the url pool as the phone has it: 200 entries
	var list := []
	for i in AvatarModule.AVATAR_LIST_MAX:
		list.append({"userId": 1000 + i, "url": "https://platform-lookaside.fbsbx.com/platform/profilepic/?asid=%d&height=200&width=200&ext=1700000000&hash=AbCdEfGh" % (100000000 + i)})
	var saved := UserData.getStringFromKey(AvatarModule.AVATAR_LIST_KEY, "[]")
	UserData.setStringFromKey(AvatarModule.AVATAR_LIST_KEY, JSON.stringify(list))
	t0 = Time.get_ticks_usec()
	for i in N:
		AvatarModule.getInstance().getListStorageAvatar()
	var poolMs := _ms(t0, N)
	print("getListStorageAvatar  %.3f ms" % poolMs)
	_check("pool read < 0.1 ms", poolMs < 0.1)
	_check("pool has the 200 urls", AvatarModule.getInstance().getListStorageAvatar().size() == AvatarModule.AVATAR_LIST_MAX)
	AvatarModule.getInstance().cacheAvatarUrl(5, "https://x/new.jpg")
	_check("pool follows a new url", AvatarModule.getInstance().getListStorageAvatar().has("https://x/new.jpg"))
	t0 = Time.get_ticks_usec()
	for i in N:
		Megalot._pickUnused({})
	print("_pickUnused           %.3f ms" % _ms(t0, N))
	UserData.setStringFromKey(AvatarModule.AVATAR_LIST_KEY, saved)
	# a 200 x 200 jpg like the avatar cache
	var img := Image.create(200, 200, false, Image.FORMAT_RGB8)
	for y in 200:
		for x in 200:
			img.set_pixel(x, y, Color(randf(), float(x) / 200, float(y) / 200))
	var jpg := img.save_jpg_to_buffer(0.85)
	t0 = Time.get_ticks_usec()
	for i in 50:
		AsyncSprite._decode(jpg)
	print("decode 200px jpg      %.3f ms (%d bytes)" % [_ms(t0, 50), jpg.size()])
	t0 = Time.get_ticks_usec()
	var avatars := []
	for i in 50:
		var a := Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
		a.adaptWithSize(40, 40)
		add_child(a)
		avatars.append(a)
	print("Avatar.create circle  %.3f ms" % _ms(t0, 50))
	for a in avatars:
		a.queue_free()
	txt.queue_free()
	return _fail
