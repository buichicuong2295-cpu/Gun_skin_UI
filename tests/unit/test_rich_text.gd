## CustomRichText markup -> BBCode (RichText.js setString port)
## Run: godot --headless --path . -s res://tests/unit/test_rich_text.gd
extends SceneTree

var _fail := 0


func _check(name: String, got: Variant, want: Variant) -> void:
	if got == want:
		print("PASS ", name)
	else:
		_fail += 1
		print("FAIL ", name, "\n  got:  ", got, "\n  want: ", want)


func _initialize() -> void:
	load("res://tests/tools/error_logger.gd").install("test_rich_text")  # env ERROR_LOG=<file>
	var rt := CustomRichText.create("", Vector2(400, 0), null, 20, Color.WHITE)
	rt.setString("Need <color = #FFC800>500</color> gold")
	_check("color span", rt.text, "Need [color=#ffc800]500[/color] gold")
	_check("inner string", rt.getInnerString(), "Need 500 gold")

	rt.setString("<size = 24>Big</size>")
	_check("size span", rt.text, "[font_size=24]Big[/font_size]")

	rt.setString("<stroke = 2;#000000>S</stroke>")
	_check("stroke span", rt.text, "[outline_size=6][outline_color=#000000]S[/outline_color][/outline_size]")

	# nested tags merge, only the last segment is drawn (JS behaviour)
	rt.setString("<color=#FF0000>a<size=30>b</size></color>")
	_check("nested merge quirk", rt.text, "[color=#ff0000][font_size=30]b[/font_size][/color]")

	rt.setString("1 @_lower@ 2 [x]")
	_check("escapes", rt.text, "1 < 2 [lb]x]")

	rt.setString("Get <image = emo_11.png>0.5</image> now")
	var tex := ResMgr.getTexture("emo_11.png")
	var want := "Get [img width=%d height=%d]%s[/img] now" % [int(tex.get_width() * 0.5), int(tex.get_height() * 0.5), ResMgr.getTexturePath("emo_11.png")]
	_check("image with scale", rt.text, want)
	_check("auto height", rt.fit_content, true)

	print("RESULT ", "OK" if _fail == 0 else "%d FAILED" % _fail)
	quit(_fail)
