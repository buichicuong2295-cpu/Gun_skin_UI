## HtmlText markup -> plain text / attributes (src/base/HtmlText.js strings used by the lobby and map saga).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_html_text.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var t := HtmlText.create(22)
	add_child(t)
	t.setString("<font color=#FFE86B>ID: </font><font color=#ffffff> 1234 </font>")
	_check("lobby id plain text", t.getPlainString() == "ID:  1234 ")
	t.setString("Bắt <font outline=#A5613F,2 size=24 color=#ffdd3e> Kim Long</font> để mở")
	_check("bare attrs with comma", t.getPlainString() == "Bắt  Kim Long để mở")
	t.setString("a\nb<br>c<br/>d")
	_check("newlines and br", t.getPlainString() == "a\nb\nc\nd")
	t.setString("x <img src=\"#common_gold.png\" scale=0.5/> y")
	_check("image is not text", t.getPlainString() == "x  y")
	t.setString("<font color='#ff0000'><strike>old</strike> new</font>")
	_check("nested + quoted attr", t.getPlainString() == "old new")
	t.setString("1 &lt; 2 &amp;&amp; <b>bold?</b>")
	_check("entities, unknown tag keeps text", t.getPlainString() == "1 < 2 && bold?")
	var attrs := HtmlText._parseAttrs("color=#ffdd3e outline=#A5613F,2 size='24' style=\"font.ttf\"")
	_check("parse attrs", attrs == {"color": "#ffdd3e", "outline": "#A5613F,2", "size": "24", "style": "font.ttf"})

	var label := Label.new()
	label.text = "<font color=#78ff4e>Lv:</font> 5"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.size = Vector2(200, 30)
	var holder := Control.new()
	add_child(holder)
	holder.add_child(label)
	var ht := HtmlText.createFromText(label)
	_check("createFromText replaces the label", ht.get_parent() == holder and ht.getPlainString() == "Lv: 5" \
		and ht.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT and ht.getMode() == HtmlText.Mode.WRAP_WIDTH)
	return _fail
