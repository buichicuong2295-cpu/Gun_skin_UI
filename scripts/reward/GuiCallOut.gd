## GuiCallOut — ported from src/game/ui/GuiCallOut.js
## Speech bubble (9-slice "common_chat_speed.png", anchor (0.15, 0), scale 0.75, flipped by type) with a wrapped
## text. Node2D: position = the Cocos position of the bubble tail (y down in Godot, so set it from Cocos points with
## UIUtils.cocosToLocal).
class_name GuiCallOut
extends Node2D

const TYPE_TOP_LEFT := 1
const TYPE_TOP_RIGHT := 2
const TYPE_BOT_LEFT := 3
const TYPE_BOT_RIGHT := 4
const OPACITY := 150
const SCALE := 0.75
const THEME := {NORMAL = 0, TET_HOLIDAYS = 1}
const ANCHOR_X := 0.15

var type: int = TYPE_TOP_LEFT
var frame: NinePatchRect
var text: Label
var _tween: Tween = null


static func create(t: String = "", ty: int = TYPE_TOP_LEFT, color = null) -> GuiCallOut:
	var c := GuiCallOut.new()
	c._ctor(t, ty, color)
	return c


func _ctor(t: String, ty: int, color) -> void:
	frame = NinePatchRect.new()
	frame.name = "frame"
	frame.texture = ResMgr.getTexture("common_chat_speed.png")
	# cc.rect(50, 40, 215, 60) cap insets
	frame.patch_margin_left = 50
	frame.patch_margin_top = 40
	if frame.texture:
		var ts := frame.texture.get_size()
		frame.patch_margin_right = int(max(0, ts.x - 50 - 215))
		frame.patch_margin_bottom = int(max(0, ts.y - 40 - 60))
		frame.size = ts
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.modulate.a = OPACITY / 255.0
	add_child(frame)
	if t.length() > 90:
		t = t.substr(0, 90) + "..."
	text = Utility.createText("", 25)
	text.name = "text"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if color is Color:
		LabelStyle.setTextColor(text, color)
		LabelStyle.enableOutline(text, Color.BLACK, 2)
		LabelStyle.enableShadow(text, Color.BLACK, Vector2(1, -1), 0)
	if GC.DEFAULT_LANGUAGE == LangsConfig.MM:
		LabelStyle.setFontSize(text, 18)
	elif GC.DEFAULT_LANGUAGE == LangsConfig.TH:
		LabelStyle.setFontSize(text, 19)
	add_child(text)
	# a Label off the tree keeps its 1 px width: a callout built before add_child wraps its text once in the tree
	text.resized.connect(_onTextResized, CONNECT_DEFERRED)
	setType(ty)
	setString(t)


## refits the frame height (and the text y) to the text wrapped at its real width
func _onTextResized() -> void:
	if not is_equal_approx(frame.size.y, max(text.size.y * 1.5 + 50, 150)):
		_updateHeight()


func _frameScale() -> Vector2:
	return Vector2(SCALE, SCALE)


func _layoutFrame(flipX: bool, flipY: bool) -> void:
	var s := _frameScale()
	frame.pivot_offset = Vector2(ANCHOR_X * frame.size.x, frame.size.y)  # anchor (0.15, 0)
	frame.position = -frame.pivot_offset
	frame.scale = Vector2(-s.x if flipX else s.x, -s.y if flipY else s.y)


func setPos(p: Vector2) -> void:
	position = p
	updateTypeByPosition(p)


## p in Godot coords of the parent; the quadrant is taken on the window
func updateTypeByPosition(_p: Vector2) -> void:
	if not is_inside_tree():  # placed while its popup is built (Cocos convertToWorldSpace works off the scene)
		if not tree_entered.is_connected(_updateTypeOnEnter):
			tree_entered.connect(_updateTypeOnEnter, CONNECT_ONE_SHOT)
		return
	var g := get_global_transform_with_canvas().origin
	var win := get_viewport_rect().size
	var left := g.x <= win.x * 0.5
	var low := g.y >= win.y * 0.5  # Cocos y <= centre
	if left and low:
		setType(TYPE_TOP_RIGHT)
	elif not left and low:
		setType(TYPE_TOP_LEFT)
	elif left:
		setType(TYPE_BOT_RIGHT)
	else:
		setType(TYPE_BOT_LEFT)


func _updateTypeOnEnter() -> void:
	updateTypeByPosition.call_deferred(position)  # once the popup is laid out on screen


func setType(ty: int) -> void:
	type = ty
	var flippedX := ty == TYPE_TOP_LEFT or ty == TYPE_BOT_LEFT
	var flippedY := ty == TYPE_BOT_LEFT or ty == TYPE_BOT_RIGHT
	_layoutFrame(flippedX, flippedY)
	var frameWidth := frame.size.x * SCALE
	text.custom_minimum_size.x = frameWidth - 20
	_setXOfText()
	_setYOfText()


func setString(s: String) -> void:
	text.text = s
	_updateHeight()


func _textCenter() -> Vector2:
	return text.get_meta(&"_c", Vector2.ZERO)


func _setTextCenter(c: Vector2) -> void:
	text.set_meta(&"_c", c)
	text.size = Vector2(text.custom_minimum_size.x, 0)
	text.size = text.get_combined_minimum_size()
	text.position = c - text.size * 0.5


func _setXOfText() -> void:
	var dx := frame.size.x * SCALE * (0.5 - ANCHOR_X)
	var x := -dx if type == TYPE_TOP_LEFT or type == TYPE_BOT_LEFT else dx
	_setTextCenter(Vector2(x, _textCenter().y))


func _setYOfText() -> void:
	var extraHeight := 40.0
	var dy := (frame.size.y / 2 + extraHeight / 2) * SCALE
	var y := dy if type == TYPE_TOP_LEFT or type == TYPE_TOP_RIGHT else -dy
	_setTextCenter(Vector2(_textCenter().x, -y))  # Cocos y up


func show_callout(autoHideTime: float = -1, onShow: Callable = Callable(), onHide: Callable = Callable()) -> void:
	visible = true
	modulate.a = 0
	scale = Vector2(0.7, 0.7)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2(1.1, 1.1), 0.15)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.15).set_delay(0.15)
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_tween.chain().tween_callback(func():
		if onShow.is_valid():
			onShow.call())
	if autoHideTime > 0:
		_tween.chain().tween_interval(autoHideTime)
		_tween.chain().tween_callback(func(): hide_callout(onHide))


func hide_callout(callback: Callable = Callable()) -> float:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2(1.1, 1.1), 0.15)
	_tween.tween_property(self, "scale", Vector2(0.7, 0.7), 0.15).set_delay(0.15)
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.chain().tween_callback(func():
		visible = false
		if callback.is_valid():
			callback.call())
	return 0.3


func toggle(autoHideTime: float = -1, onShow: Callable = Callable(), onHide: Callable = Callable()) -> void:
	if visible:
		hide_callout(onHide)
	else:
		show_callout(autoHideTime, onShow, onHide)


func setFontSize(fontSize: int = 25) -> void:
	LabelStyle.setFontSize(text, fontSize)
	_updateHeight()


func setFrameOpacity(opacity: int) -> void:
	frame.modulate.a = opacity / 255.0


func _updateHeight() -> void:
	_setTextCenter(_textCenter())
	var textHeight := text.size.y
	var frameHeight: float = max(textHeight * 1.5 + 50, 150)
	frame.size.y = frameHeight
	_layoutFrame(frame.scale.x < 0, frame.scale.y < 0)
	_setYOfText()
