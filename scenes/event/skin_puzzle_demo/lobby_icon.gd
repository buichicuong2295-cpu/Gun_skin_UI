extends EventItem

const DEMO := preload("res://scenes/event/skin_puzzle_demo/card_demo.tscn")
const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const LOBBY_ICON := preload("res://scenes/event/skin_puzzle_demo/icon_skin_lobby_armor.png")
const ROOM_ICON := preload("res://scenes/event/skin_puzzle_demo/icon_skin.png")
const ICON_OUTLINE := preload("res://scenes/event/skin_puzzle_demo/event_icon_outline.gdshader")
const PEARL_ICON := preload("res://scenes/event/skin_puzzle_demo/black_pearl.png")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")

var _room_progress: Progress
var _hunt_started := 0
var _hunt_pearls := 0
var _badge: Label
var _badge_tween: Tween


func _init() -> void:
	super()
	_id = EID.SKIN_PUZZLE_DEMO


func _addBtn() -> void:
	super()
	_btn.texture_normal = LOBBY_ICON
	var outline := ShaderMaterial.new()
	outline.shader = ICON_OUTLINE
	outline.set_shader_parameter("outline_width", 1.0)
	_btn.material = outline
	_btn.size = Vector2(88, 88)
	_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_btn.pivot_offset = _btn.size * 0.5
	_btn.tooltip_text = "Sưu tập mảnh ghép · Demo"
	_place(_btn, size.x * 0.5, size.y * 0.5)


func enable_room_tracker(save_path: String = Progress.SAVE_PATH) -> void:
	_btn.texture_normal = LOBBY_ICON
	(_btn.material as ShaderMaterial).set_shader_parameter("outline_width", 1.0)
	_room_progress = Progress.shared() if save_path == Progress.SAVE_PATH else Progress.new(save_path)
	_hunt_started = Time.get_ticks_msec()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#263658")
	style.border_color = Color("#f6db8a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(2, 62)
	panel.custom_minimum_size.x = 95
	add_child(panel)

	var balance_row := HBoxContainer.new()
	balance_row.alignment = BoxContainer.ALIGNMENT_CENTER
	balance_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance_row.add_theme_constant_override("separation", 1)
	panel.add_child(balance_row)
	var pearl := TextureRect.new()
	pearl.texture = PEARL_ICON
	pearl.custom_minimum_size = Vector2(25, 19)
	pearl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pearl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pearl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance_row.add_child(pearl)

	_badge = Label.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.add_theme_font_override("font", FONT)
	_badge.add_theme_font_size_override("font_size", 16)
	_badge.add_theme_color_override("font_color", Color("#fff0bb"))
	balance_row.add_child(_badge)

	size = Vector2(99, 88)
	pivot_offset = size * 0.5
	_btn.size = Vector2(68, 68)
	_btn.pivot_offset = _btn.size * 0.5
	_place(_btn, size.x * 0.5, size.y - 34.0)
	if PrototypeQA.enabled():
		size = Vector2(136, 140)
		pivot_offset = size * .5
		_btn.size = Vector2(92, 92)
		_btn.pivot_offset = _btn.size * .5
		_place(_btn, size.x * .5, 100)
		panel.position = Vector2(0, 111)
		panel.custom_minimum_size.x = 136
		var caption := Label.new()
		caption.position = Vector2(0, 81)
		caption.size = Vector2(136, 30)
		caption.text = "TRANG PHỤC"
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_theme_font_override("font", FONT)
		caption.add_theme_font_size_override("font_size", 21)
		caption.add_theme_color_override("font_color", Color("ffe39b"))
		add_child(caption)
	_reddot.position = _btn.position + Vector2(_btn.size.x - 17.0, 3.0)
	_reddot.z_index = 2
	_room_progress.changed.connect(_refresh_tracker)
	_refresh_tracker()


func record_boss_catch(fish_type: int, event_id: String, simulated := false) -> void:
	if _room_progress.has_boss_reward(event_id):
		return
	var gained := _room_progress.record_boss_catch(fish_type, event_id, not simulated)
	if gained <= 0:
		return
	if not simulated:
		_hunt_pearls += gained
	if _badge_tween and _badge_tween.is_valid():
		_badge_tween.kill()
	_badge.modulate = Color(1.8, 1.8, 1.0)
	_badge_tween = create_tween()
	_badge_tween.tween_property(_badge, "modulate", Color.WHITE, 0.55)


func hunt_rate_text() -> String:
	var seconds := float(Time.get_ticks_msec() - _hunt_started) / 1000.0
	if seconds < 60.0:
		return "Cần ít nhất 1 phút trong phòng để đo tốc độ săn"
	return "Boss · %d ngọc trong phòng · %.1f ngọc/phút" % [_hunt_pearls, 60.0 * _hunt_pearls / seconds]


func _refresh_tracker() -> void:
	var pieces := _room_progress.count_total_pieces()
	var skins := _room_progress.count_claimed()
	_badge.text = str(_room_progress.pearl_total())
	setRedDotVisible(_room_progress.unseen_pearls() > 0)
	_btn.tooltip_text = "%d/36 mảnh · %d/4 skin nguyên tố\nĐang có %d Ngọc Trai Đen · Hạ boss nhận 1–3 viên." % [
		pieces, skins, _room_progress.pearl_total()]


static func open_collection_shop(progress = null, wardrobe := false) -> void:
	if PrototypeQA.enabled():
		PrototypeQA.open_wardrobe()
		return
	var screen := ScreenMgr.getCurrScreen()
	if not is_instance_valid(screen) or screen.has_node("SkinPuzzleCardDemo") or screen.has_node("SkinPuzzleCatalog"):
		return
	var catalog = DEMO.instantiate()
	catalog.name = "SkinPuzzleCatalog"
	catalog.catalog_only = true
	catalog.wardrobe_only = wardrobe
	catalog.room_progress = progress
	screen.add_child(catalog)


func onBtnClicked(_sender = null) -> void:
	open_collection_shop(_room_progress)
