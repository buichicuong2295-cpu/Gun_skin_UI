## Avatar NonBorder (PopupBigAvatar): the picture fills all of the adapted size; upgradeUrlResolution asks the social
## hosts for a bigger picture.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_avatar_big.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var a := Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	a.setBoxSizing(Avatar.BoxSizing.NonBorder)
	a.adaptWithSize(462, 462)
	add_child(a)
	var shown := a.avatar.size * a.scale
	_check("NonBorder picture fills 462 px (%s)" % shown, shown.is_equal_approx(Vector2(462, 462)))
	_check("NonBorder picture centred", (a._holder.position + a._holder.size * 0.5).is_zero_approx())
	_check("NonBorder no border", not a.border.visible)
	a.queue_free()

	var up := Avatar.upgradeUrlResolution
	_check("google =s96-c", up.call("https://lh3.googleusercontent.com/a/x=s96-c", 512) == "https://lh3.googleusercontent.com/a/x=s512-c")
	_check("google =s96", up.call("https://lh3.googleusercontent.com/a/x=s96", 512) == "https://lh3.googleusercontent.com/a/x=s512")
	_check("google =w96-h96", up.call("https://lh3.googleusercontent.com/a/x=w96-h96-c", 512) == "https://lh3.googleusercontent.com/a/x=s512-c")
	_check("google no suffix", up.call("https://lh3.googleusercontent.com/a/x", 512) == "https://lh3.googleusercontent.com/a/x=s512-c")
	_check("facebook type", up.call("https://graph.facebook.com/1/picture?type=normal", 512) == "https://graph.facebook.com/1/picture?width=512&height=512")
	_check("facebook height", up.call("https://graph.facebook.com/1/picture?height=240&redirect=false", 512) == "https://graph.facebook.com/1/picture?height=512&redirect=false")
	_check("facebook no size", up.call("https://graph.facebook.com/1/picture", 512) == "https://graph.facebook.com/1/picture?width=512&height=512")
	_check("other host unchanged", up.call("https://cdn.example.com/a.png", 512) == "https://cdn.example.com/a.png")
	_check("custom unchanged", up.call("custom_2_3", 512) == "custom_2_3")
	await get_tree().process_frame
	return _fail
