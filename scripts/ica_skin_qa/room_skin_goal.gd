extends CanvasLayer

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")
var _stage: Control
var _button: Button
var _progress: RefCounted

func _ready() -> void:
	name = "RoomSkinGoal"
	layer = 80
	_stage = Control.new()
	_stage.size = Vector2(640, 1136)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_button = Button.new()
	_button.name = "OpenSkinEvent"
	_button.position = Vector2(140, 22)
	_button.size = Vector2(354, 99)
	_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button.add_theme_font_override("font", FONT)
	_button.add_theme_font_size_override("font_size", 21)
	_button.add_theme_color_override("font_color", Color("ffe39b"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("102849ec")
	style.border_color = Color("75daff")
	style.set_border_width_all(2)
	style.set_corner_radius_all(13)
	style.content_margin_left = 10
	style.content_margin_right = 10
	_button.add_theme_stylebox_override("normal", style)
	_button.pressed.connect(PrototypeQA.open_wardrobe)
	_stage.add_child(_button)
	_progress = Progress.shared()
	_progress.changed.connect(_refresh)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_refresh()

func _fit() -> void:
	var available := get_viewport().get_visible_rect().size
	var factor := minf(available.x / 640.0, available.y / 1136.0)
	_stage.scale = Vector2.ONE * factor
	_stage.position = (available - Vector2(640, 1136) * factor) * .5

func _refresh() -> void:
	_button.text = "TRANG PHỤC ĐA SẮC\n%d NGỌC · CHẠM ĐỂ GHÉP SKIN" % _progress.pearl_total()
	_button.tooltip_text = "Hạ boss nhận Ngọc Trai Đen. Mở sự kiện để ghép đủ 9 mảnh và trang bị ngay trong bàn."

func _exit_tree() -> void:
	if _progress and _progress.changed.is_connected(_refresh):
		_progress.changed.disconnect(_refresh)
