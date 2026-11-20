extends CanvasLayer

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const BOARD_NAMES := ["Đại Dương", "Thiên Nhiên", "Hỏa Ngục", "Thiên Lôi"]
const PAPER := preload("res://assets/markets/vn/texture/sheet/frames/card-collection/card_collection_popup_1.png.tres")
const BOARD_FRAME := preload("res://assets/markets/vn/texture/sheet/frames/card-collection/card_collection_papers_frame.png.tres")
const RIBBON := preload("res://assets/markets/vn/texture/sheet/frames/card-collection/card_collection_title_bar_gradient.png.tres")
const RED_TAB := preload("res://assets/markets/vn/texture/sheet/frames/card-collection/card_collection_tab_red.png.tres")
const TAB_IDLE := preload("res://assets/markets/vn/texture/sheet/frames/card-collection/card_collection_bg_color_1.png.tres")
const CARD_BACK := preload("res://assets/markets/vn/texture/sheet/frames/card-collection/card_collection_back.png.tres")
const CHEST := preload("res://assets/markets/vn/texture/sheet/frames/card-collection/card_collection_icon_chest.png.tres")
const ALBUM := preload("res://assets/markets/vn/texture/sheet/frames/icon/record_album_small_1.png.tres")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")
const GREEN := preload("res://assets/markets/vn/texture/sheet/frames/button/common_btn_green.png.tres")
const ORANGE := preload("res://assets/markets/vn/texture/sheet/frames/button/common_btn_orange.png.tres")
const GRAY := preload("res://assets/markets/vn/texture/sheet/frames/button/common_btn_orange_disabled.png.tres")
const CLOSE := preload("res://assets/markets/vn/texture/sheet/frames/button/common_btn_close.png.tres")
const INK := Color("#533856")
const ACCENT := Color("#79538a")

@export var skin_art: Array[Texture2D] = []
@export var base_art: Texture2D
@export var prestige_art: Texture2D

var save_path: String = Progress.SAVE_PATH
var room_progress: Progress
var _progress: Progress
var _board: int = 0
var _tabs: Array[Button] = []
var _tiles: Array[TextureButton] = []
var _status: Label
var _feedback: Label
var _claim: Button
var _prestige: Button
var _preview: AcceptDialog
var _preview_image: TextureRect
var _purchase: ConfirmationDialog
var _reset: ConfirmationDialog


func _ready() -> void:
	_progress = room_progress if room_progress else Progress.new(save_path)
	_build_screen()
	_progress.changed.connect(_refresh)
	_refresh()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _purchase.visible and not _reset.visible and not _preview.visible:
		get_viewport().set_input_as_handled()
		queue_free()


func _build_screen() -> void:
	var background := Panel.new()
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background.theme = _theme()
	background.add_theme_stylebox_override("panel", _skin(PAPER, 30, 24))
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	background.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	margin.add_child(body)

	var header_frame := PanelContainer.new()
	header_frame.add_theme_stylebox_override("panel", _skin(RIBBON, 36, 10))
	header_frame.custom_minimum_size.y = 64
	body.add_child(header_frame)
	var header := HBoxContainer.new()
	header_frame.add_child(header)
	var album := TextureRect.new()
	album.texture = ALBUM
	album.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	album.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	album.custom_minimum_size = Vector2(46, 46)
	header.add_child(album)
	var title := _label(header, "SƯU TẬP MẢNH GHÉP", 27, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color("#66365d"))
	title.add_theme_constant_override("outline_size", 4)
	var close := TextureButton.new()
	close.texture_normal = CLOSE
	close.ignore_texture_size = true
	close.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close.custom_minimum_size = Vector2(46, 46)
	close.tooltip_text = "Quay lại"
	close.pressed.connect(queue_free)
	header.add_child(close)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for board in Progress.BOARD_COUNT:
		var tab := _button(tabs, "", 61, _select_board.bind(board))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.theme_type_variation = &"AlbumTab"
		tab.add_theme_font_size_override("font_size", 17)
		_tabs.append(tab)

	_status = _label(body, "", 20, ACCENT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var album_row := HBoxContainer.new()
	album_row.alignment = BoxContainer.ALIGNMENT_CENTER
	album_row.add_theme_constant_override("separation", 10)
	body.add_child(album_row)
	_skin_thumbnail(album_row, "Rồng Gốc", base_art)

	var board_frame := PanelContainer.new()
	board_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame := _skin(BOARD_FRAME, 24, 24)
	frame.set_content_margin_all(12)
	board_frame.add_theme_stylebox_override("panel", frame)
	album_row.add_child(board_frame)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	board_frame.add_child(grid)
	for piece in Progress.PIECE_COUNT:
		var tile := TextureButton.new()
		tile.custom_minimum_size = Vector2(96, 96)
		tile.ignore_texture_size = true
		tile.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		grid.add_child(tile)
		_tiles.append(tile)
	_skin_thumbnail(album_row, "Bạch Kim", prestige_art)

	_claim = _button(body, "", 51, _on_claim_pressed)
	_feedback = _label(body, "Săn đúng boss để tích Ngọc Trai Đen rồi ghép mảnh.", 18, INK)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.custom_minimum_size.y = 28

	_button(body, "Về bàn ghép Ngọc Trai Đen", 48, queue_free)
	_prestige = _button(body, "", 56, _on_prestige_pressed)
	_prestige.theme_type_variation = &"AlbumGold"
	_prestige.icon = CHEST
	_prestige.expand_icon = true
	_prestige.add_theme_constant_override("icon_max_width", 44)
	var reset_button := _button(body, "Đặt lại demo", 36, _on_reset_pressed)
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset_button.flat = true
	reset_button.add_theme_color_override("font_color", INK)
	reset_button.add_theme_color_override("font_hover_color", ACCENT)
	reset_button.add_theme_constant_override("outline_size", 0)
	reset_button.add_theme_font_size_override("font_size", 17)

	_preview = AcceptDialog.new()
	_preview.ok_button_text = "Đóng"
	_preview_image = TextureRect.new()
	_preview_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_preview_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_image.custom_minimum_size = Vector2(360, 270)
	_preview.add_child(_preview_image)
	background.add_child(_preview)

	_purchase = ConfirmationDialog.new()
	_purchase.title = "Mua skin gốc"
	_purchase.dialog_text = "Mô phỏng sở hữu skin gốc. Không trừ tiền hoặc vật phẩm."
	_purchase.ok_button_text = "Mô phỏng mua"
	_purchase.confirmed.connect(_acquire_base)
	background.add_child(_purchase)

	_reset = ConfirmationDialog.new()
	_reset.title = "Đặt lại tiến độ demo"
	_reset.dialog_text = "Xóa mảnh ghép và phần thưởng mô phỏng của bản demo?"
	_reset.ok_button_text = "Đặt lại"
	_reset.confirmed.connect(_reset_progress)
	background.add_child(_reset)


func _refresh() -> void:
	for board in Progress.BOARD_COUNT:
		_tabs[board].text = "%s\n%d/9" % [BOARD_NAMES[board], _progress.count_pieces(board)]
		_tabs[board].set_pressed_no_signal(board == _board)

	var art := skin_art[_board]
	var tile_size := art.get_size() / 3.0
	for piece in Progress.PIECE_COUNT:
		var texture := AtlasTexture.new()
		texture.atlas = art
		texture.region = Rect2(Vector2(piece % 3, floori(piece / 3.0)) * tile_size, tile_size)
		texture.filter_clip = true
		var tile := _tiles[piece]
		var owned := _progress.has_piece(_board, piece)
		var face: Texture2D = texture if owned else CARD_BACK
		tile.texture_normal = face
		tile.texture_disabled = face
		tile.tooltip_text = "Mảnh %02d · %s" % [piece + 1, "Đã có" if owned else "Chưa có"]

	var base_status := "Đã có skin gốc" if _progress.owns_base else "Chưa có skin gốc"
	_status.text = "%d/9 mảnh  ·  %s" % [_progress.count_pieces(_board), base_status]
	_claim.disabled = not _progress.is_complete(_board) or _progress.is_claimed(_board)
	if _progress.is_claimed(_board):
		_claim.text = "Đã nhận skin đa sắc"
	elif not _progress.is_complete(_board):
		_claim.text = "Thu thập đủ 9 mảnh để mở thưởng"
	else:
		_claim.text = "Nhận skin đa sắc" if _progress.owns_base else "Mua skin gốc · Giữ nguyên 9/9"

	var claimed := _progress.count_claimed()
	_prestige.disabled = claimed != Progress.BOARD_COUNT or _progress.claimed_prestige
	_prestige.text = "Đã nhận Rồng Bạch Kim" if _progress.claimed_prestige else "Rồng Bạch Kim · %d/4" % claimed
	if not _prestige.disabled:
		_prestige.text = "Nhận Rồng Bạch Kim · 4/4"


func _select_board(board: int) -> void:
	_board = board
	_feedback.text = "Săn đúng boss để tích Ngọc Trai Đen rồi ghép mảnh."
	_refresh()


func _on_claim_pressed() -> void:
	if _progress.is_complete(_board) and not _progress.owns_base:
		_purchase.popup_centered()
	elif _progress.claim_skin(_board):
		_feedback.text = "Đã nhận skin đa sắc %s!" % BOARD_NAMES[_board]


func _acquire_base() -> void:
	_progress.acquire_base()
	_feedback.text = "Đã có skin gốc. Bạn có thể nhận skin đã ghép."


func _on_prestige_pressed() -> void:
	if _progress.claim_prestige():
		_feedback.text = "Hoàn thành bộ sưu tập! Đã nhận Rồng Bạch Kim."
		_show_skin_preview("Rồng Bạch Kim", prestige_art)


func _on_reset_pressed() -> void:
	_reset.popup_centered()


func _reset_progress() -> void:
	_progress.reset()
	_select_board(0)


func _skin_thumbnail(parent: Control, title: String, texture: Texture2D) -> void:
	var column := VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(column)
	var button := TextureButton.new()
	button.texture_normal = texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2(88, 76)
	button.tooltip_text = "Xem " + title
	button.pressed.connect(_show_skin_preview.bind(title, texture))
	column.add_child(button)
	var name_label := _label(column, title, 16, INK)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _show_skin_preview(title: String, texture: Texture2D) -> void:
	_preview.title = title
	_preview_image.texture = texture
	_preview.popup_centered()


func _button(parent: Control, text: String, height: int, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = height
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 20
	theme.set_color("font_outline_color", "Button", Color("#4b392d"))
	theme.set_color("font_disabled_color", "Button", Color.WHITE)
	theme.set_constant("outline_size", "Button", 4)
	theme.set_stylebox("normal", "Button", _skin(GREEN, 35, 16))
	theme.set_stylebox("hover", "Button", _skin(ORANGE, 35, 16))
	theme.set_stylebox("pressed", "Button", _skin(ORANGE, 35, 16))
	theme.set_stylebox("disabled", "Button", _skin(GRAY, 35, 16))
	theme.set_type_variation("AlbumTab", "Button")
	theme.set_stylebox("normal", "AlbumTab", _skin(TAB_IDLE, 24, 14))
	theme.set_stylebox("hover", "AlbumTab", _skin(TAB_IDLE, 24, 14))
	theme.set_stylebox("hover_pressed", "AlbumTab", _skin(RED_TAB, 24, 14))
	theme.set_color("font_color", "AlbumTab", INK)
	theme.set_color("font_hover_color", "AlbumTab", ACCENT)
	theme.set_color("font_pressed_color", "AlbumTab", Color.WHITE)
	theme.set_constant("outline_size", "AlbumTab", 0)
	theme.set_stylebox("pressed", "AlbumTab", _skin(RED_TAB, 24, 14))
	theme.set_type_variation("AlbumGold", "Button")
	theme.set_stylebox("normal", "AlbumGold", _skin(ORANGE, 35, 16))
	theme.set_stylebox("hover", "AlbumGold", _skin(GREEN, 35, 16))
	return theme


func _skin(texture: Texture2D, horizontal: int, vertical: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin(SIDE_LEFT, horizontal)
	style.set_texture_margin(SIDE_RIGHT, horizontal)
	style.set_texture_margin(SIDE_TOP, vertical)
	style.set_texture_margin(SIDE_BOTTOM, vertical)
	style.set_content_margin(SIDE_LEFT, 12)
	style.set_content_margin(SIDE_RIGHT, 12)
	style.set_content_margin(SIDE_TOP, 2)
	style.set_content_margin(SIDE_BOTTOM, 2)
	return style
