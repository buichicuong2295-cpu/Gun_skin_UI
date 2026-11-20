extends CanvasLayer

const PEARL_ICON := preload("res://scenes/event/skin_puzzle_demo/black_pearl.png")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")

var _reward_overlay: Control
var _reward_chip: PanelContainer
var _reward_icon: TextureRect
var _pending_pearls := 0
var _reward_text: Label
var _reward_tween: Tween


static func show_reward(amount: int) -> void:
	var screen := ScreenMgr.getCurrScreen()
	if amount <= 0 or not is_instance_valid(screen) or screen.is_queued_for_deletion():
		return
	var overlay := screen.get_node_or_null("BlackPearlRewards")
	if overlay == null:
		overlay = load("res://scenes/event/skin_puzzle_demo/pearl_reward_overlay.gd").new()
		overlay.name = "BlackPearlRewards"
		screen.add_child(overlay)
	overlay.call("_enqueue", amount)


func _ready() -> void:
	_build_reward_chip()


func _build_reward_chip() -> void:
	layer = 110
	_reward_overlay = Control.new()
	_reward_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reward_overlay)
	_reward_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_reward_chip = PanelContainer.new()
	_reward_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.025, 0.14, 0.75)
	style.border_color = Color("#c49cf1")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 12
	style.content_margin_right = 22
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_reward_chip.add_theme_stylebox_override("panel", style)
	_reward_overlay.add_child(_reward_chip)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	_reward_chip.add_child(row)
	_reward_icon = _create_reward_icon()
	row.add_child(_reward_icon)
	_reward_text = Label.new()
	_reward_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_text.add_theme_font_override("font", FONT)
	_reward_text.add_theme_font_size_override("font_size", 25)
	_reward_text.add_theme_color_override("font_color", Color("#fff2ff"))
	_reward_text.add_theme_color_override("font_outline_color", Color("#140923"))
	_reward_text.add_theme_constant_override("outline_size", 8)
	row.add_child(_reward_text)
	_reward_chip.hide()


func _create_reward_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = PEARL_ICON
	icon.custom_minimum_size = Vector2(84, 70) * 1.3
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color("#e4a4ff"), Color("#9b4dffac"), Color("#7a28f400")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 96
	texture.height = 96
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var glow := TextureRect.new()
	glow.name = "PearlGlow"
	glow.texture = texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.show_behind_parent = true
	icon.add_child(glow)
	glow.set_anchors_preset(Control.PRESET_CENTER)
	glow.offset_left = -43.0
	glow.offset_top = -43.0
	glow.offset_right = 43.0
	glow.offset_bottom = 43.0
	return icon


func _enqueue(amount: int) -> void:
	_pending_pearls += amount
	if _reward_tween and _reward_tween.is_running():
		return
	_play_pearl_reward()


func _play_pearl_reward() -> void:
	var amount := _pending_pearls
	_pending_pearls = 0
	_reward_text.text = "+%d Ngọc Trai Đen" % amount
	_reward_icon.show()
	_reward_chip.show()
	_reward_chip.reset_size()
	_reward_chip.position = _reward_overlay.size * Vector2(0.5, 0.36) - _reward_chip.size * 0.5
	_reward_chip.modulate.a = 0.0
	_reward_tween = create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reward_tween.tween_property(_reward_chip, "modulate:a", 1.0, 0.20)
	var glow := _reward_icon.get_node("PearlGlow") as TextureRect
	glow.modulate.a = 0.7
	_reward_tween.parallel().tween_property(glow, "modulate:a", 1.0, 0.36)
	_reward_tween.tween_property(glow, "modulate:a", 0.74, 0.38)
	_reward_tween.tween_interval(0.58)
	_reward_tween.tween_callback(_fly_pearl_to_player)


func _fly_pearl_to_player() -> void:
	var pearl := _create_reward_icon()
	pearl.name = "FlyingBlackPearl"
	_reward_overlay.add_child(pearl)
	pearl.size = _reward_icon.size
	pearl.pivot_offset = pearl.size * 0.5
	var to_overlay := _reward_overlay.get_global_transform_with_canvas().affine_inverse()
	var start := to_overlay * (_reward_icon.get_global_transform_with_canvas() * (_reward_icon.size * 0.5))
	pearl.position = start - pearl.pivot_offset
	# Keep the icon's slot while the panel fades, so the text stays in place.
	_reward_icon.modulate.a = 0.0
	var screen := get_parent()
	var target := _reward_overlay.size * Vector2(0.10, 0.10)
	if screen is RoomScene and is_instance_valid(screen.myGun) and is_instance_valid(screen.myGun.avatar):
		target = to_overlay * screen.myGun.avatar.get_global_transform_with_canvas().origin
	elif screen is LobbyLayer:
		var avatar: Control = screen.ui("_imgAvatar")
		if is_instance_valid(avatar):
			target = to_overlay * (avatar.get_global_transform_with_canvas() * (avatar.size * 0.5))
	var bend := (start + target) * 0.5 + Vector2(85, -54)
	_reward_tween = create_tween().bind_node(pearl).set_ignore_time_scale().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_reward_tween.tween_property(_reward_chip, "modulate:a", 0.0, 0.23)
	_reward_tween.tween_method(func(t: float):
		pearl.position = start.bezier_interpolate(bend, bend, target, t) - pearl.pivot_offset, 0.0, 1.0, 0.62)
	_reward_tween.tween_property(pearl, "scale", Vector2.ONE * 0.42, 0.62)
	_reward_tween.chain().tween_property(pearl, "modulate:a", 0.0, 0.13)
	_reward_tween.chain().tween_callback(func():
		pearl.queue_free()
		_reward_chip.hide()
		_reward_icon.modulate.a = 1.0
		_reward_tween = null
		if _pending_pearls > 0:
			_play_pearl_reward())
