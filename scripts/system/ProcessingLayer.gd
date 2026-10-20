## ProcessingLayer — ported from src/game/system/ui/ProcessingLayer.js
## Black 50% layer that swallows touches, spinning "system_icon_waiting.png", text with animated dots,
## auto-hides after setShowTime seconds (GAME_CONFIG.PROCESSING_TIMEOUT = 5).
class_name ProcessingLayer
extends CanvasLayer

const PROCESSING_TIMEOUT := 5.0

var _bgr: ColorRect
var _imgProcessing: TextureRect
var _txtProcessing: Label
var _textProcessing := ""
var _isRunning := false
var _showTime := PROCESSING_TIMEOUT
var _cntDot := 0
var _dotTimer := 0.0


func _ready() -> void:
	layer = 100
	_bgr = ColorRect.new()
	_bgr.color = Color(0, 0, 0, 0.5)
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP  # swallow touches while processing
	add_child(_bgr)
	_imgProcessing = TextureRect.new()
	_imgProcessing.texture = ResMgr.getTexture("system_icon_waiting.png")
	_imgProcessing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bgr.add_child(_imgProcessing)
	_txtProcessing = Label.new()
	_txtProcessing.add_theme_font_size_override("font_size", 35)
	_txtProcessing.add_theme_color_override("font_color", Color.WHITE)
	_txtProcessing.add_theme_color_override("font_outline_color", Color.BLACK)
	_txtProcessing.add_theme_constant_override("outline_size", 2 * Utility.OUTLINE_FACTOR)
	var font := ResMgr.getFont("font_default_bold.ttf")
	if font:
		_txtProcessing.add_theme_font_override("font", font)
	_txtProcessing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_txtProcessing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bgr.add_child(_txtProcessing)
	_bgr.resized.connect(_layout)
	visible = false
	setTextProcessing("")
	_layout()


## icon centred, text under it (positions as in _initUI)
func _layout() -> void:
	var s := _bgr.size
	if _imgProcessing.texture:
		var ts := _imgProcessing.texture.get_size()
		_imgProcessing.size = ts
		_imgProcessing.pivot_offset = ts * 0.5
		_imgProcessing.position = s * 0.5 - ts * 0.5
		_txtProcessing.position = Vector2(0, s.y * 0.5 + ts.y * 0.5 + 10)
	_txtProcessing.size.x = s.x


func setTextProcessing(t: String) -> void:
	if t == "":
		t = Localization.text("diable_processing")
	_textProcessing = t
	if not _isRunning:
		_txtProcessing.text = t


func setShowTime(t: float) -> void:
	_showTime = t if t > 0 else PROCESSING_TIMEOUT


func show_layer() -> void:
	if _isRunning:
		return
	_isRunning = true
	visible = true
	_imgProcessing.rotation = 0
	_dotTimer = 0.0


func hide_layer() -> void:
	visible = false
	_isRunning = false
	_imgProcessing.rotation = 0
	setTextProcessing("")


func _process(delta: float) -> void:
	if not _isRunning:
		return
	_imgProcessing.rotation += TAU * delta  # ActionUtils.rotateForever(img, 1): one turn per second
	_dotTimer += delta
	if _dotTimer >= 0.1:
		_dotTimer = 0.0
		_cntDot = (_cntDot + 1) % 4
		_txtProcessing.text = _textProcessing + ".".repeat(_cntDot)
	_showTime -= delta
	if _showTime <= 0:
		_showTime = 0
		hide_layer()
