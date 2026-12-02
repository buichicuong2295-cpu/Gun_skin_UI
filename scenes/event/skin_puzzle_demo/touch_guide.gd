extends Control

const Art := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")
const HAND := preload("res://assets/markets/vn/texture/sheet/frames/ui/hand_1.png.tres")
const SIZE := Vector2(640, 1136)
static var _sessions := {}

class Journey extends RefCounted:
	var active := true
	var intro_seen := false
	var collection := "carrot"
	var variant := 0
	var claimed_collection := ""
	var claimed_variant := -1
	var equipped := false
	var attempts := 0
	var save_path := ""

var view: CanvasLayer
var journey: Journey
var target: Control
var step := ""
var focus_rect := Rect2()
var bubble: PanelContainer
var heading: Label
var detail: Label
var action: Button
var skip: Button
var pointer: TextureRect
var rim: Panel
var shades: Array[ColorRect] = []
var intro: PanelContainer
var _intro_started := 0
var _intro_base: TextureRect
var _intro_skin: TextureRect
var _tick := 0.0
var _clock := 0.0
var _action := Callable()
var _text_key := ""

static func session(progress) -> Journey:
	var key: String = progress._save_path
	if not _sessions.has(key):
		var state := Journey.new()
		state.save_path = key + ".touch-guide-v1.cfg"
		var saved := ConfigFile.new()
		if saved.load(state.save_path) == OK:
			state.active = not bool(saved.get_value("guide", "finished", false))
		_sessions[key] = state
	return _sessions[key]

## Off: the bubbles and the pointing hand are no longer shown. The first-time how-to guide of card_demo.gd
## (opened by itself on the first visit, and by the "?" button) replaces them. Set to true to bring them back.
const ENABLED := false

static func attach(owner_view: CanvasLayer) -> void:
	if not ENABLED or not PrototypeQA.enabled() or owner_view.intro_only or owner_view.wardrobe_only:
		return
	var guide = load("res://scenes/event/skin_puzzle_demo/touch_guide.gd").new()
	guide.view = owner_view
	guide.journey = session(owner_view._progress)
	owner_view._touch_guide = guide
	owner_view._stage.add_child(guide)

static func event(owner_view: CanvasLayer, kind: String, collection := "", variant := -1) -> void:
	if not PrototypeQA.enabled():
		return
	var state := session(owner_view._progress)
	if not collection.is_empty():
		state.collection = collection
	if variant >= 0:
		state.variant = variant
	if kind in ["collection", "board"]:
		state.equipped = false
		state.claimed_collection = ""
	elif kind == "claim":
		state.claimed_collection = collection
		state.claimed_variant = variant
	elif kind == "equip":
		state.equipped = true
	elif kind == "unequip":
		state.equipped = false
	elif kind == "forge":
		state.attempts += 1

static func restart(owner_view: CanvasLayer, show_intro := false) -> void:
	var state := session(owner_view._progress)
	state.active = true
	state.intro_seen = not show_intro
	state.equipped = false
	state.claimed_collection = ""
	if is_instance_valid(owner_view._entry_guide):
		owner_view._entry_guide.queue_free()
	if is_instance_valid(owner_view._touch_guide):
		owner_view._touch_guide.refresh()

func _ready() -> void:
	name = "SkinTouchGuide"
	size = SIZE
	z_index = 60
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font", FONT)
	for i in 4:
		var shade := ColorRect.new()
		shade.color = Color("#020b184d")
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)
		shades.append(shade)
	rim = Panel.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.add_theme_stylebox_override("panel", _style(Color.TRANSPARENT, Color("#ffdc63"), 14))
	add_child(rim)
	pointer = _image(self, HAND)
	pointer.size = Vector2(57, 74) * 1.15  # 15% larger than the first version
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # the art is 3x larger: smooth, not jagged
	# a dark outline behind the hand (copies of it shifted all around), so its shape stays crisp on any background
	for step in 8:
		var outline := _image(pointer, HAND)
		outline.size = pointer.size
		outline.position = Vector2.from_angle(TAU * step / 8.0) * 2.5
		outline.show_behind_parent = true
		outline.self_modulate = Color("#0c1c3a")
		outline.texture_filter = pointer.texture_filter
	bubble = PanelContainer.new()
	bubble.name = "TouchGuideBubble"
	bubble.size = Vector2(544, 0)
	bubble.add_theme_stylebox_override("panel", _style(Color("#0b2549f5"), Color("#ffdc63"), 18))
	add_child(bubble)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	bubble.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	heading = _label(column, "", 26, Color("#ffe07a"))
	detail = _label(column, "", 20, Color("#eff8ff"))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	column.add_child(footer)
	action = _button(footer, "", _activate)
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip = _button(footer, "BỎ QUA", finish)
	skip.custom_minimum_size = Vector2(136, 76)
	refresh.call_deferred()

func _process(delta: float) -> void:
	_clock += delta
	_tick -= delta
	if _tick <= 0:
		_tick = .1
		refresh()
	if not visible:
		return
	if is_instance_valid(intro) and intro.visible:
		var age := (Time.get_ticks_msec() - _intro_started) / 1000.0
		var blend := smoothstep(.7, 1.7, age)
		_intro_base.modulate.a = 1.0 - blend
		_intro_skin.modulate.a = blend
		_intro_skin.scale = Vector2.ONE * lerpf(.90, 1.0, blend)
		if age >= 3.0:
			finish_intro()
	else:
		rim.modulate.a = .75 + .25 * sin(_clock * 4.0)
		pointer.position.y = clampf(focus_rect.position.y + focus_rect.size.y * .5 + sin(_clock * 4.0) * 7.0, 4, 1058)

func refresh() -> void:
	if not is_instance_valid(view) or not is_instance_valid(bubble):
		return
	visible = journey.active and view._root.is_visible_in_tree() and not view.is_queued_for_deletion()
	if not visible:
		return
	if is_instance_valid(view._wardrobe) and view._wardrobe.visible:
		hide()
		return
	if is_instance_valid(view._entry_guide):
		hide()
		return
	if view.catalog_only and not journey.intro_seen:
		if not is_instance_valid(intro):
			_build_intro()
		return
	if is_instance_valid(intro):
		intro.hide()
	if view._busy or view._opening_piece >= 0 or view._forge_breaking or is_instance_valid(view._exchange_effect):
		hide()
		return
	if is_instance_valid(view._reward) and view._reward.visible and not view._reward_preview_only:
		# the unlocked-skin screen has its own two buttons: point at "equip" until it is done, then stay out of the way
		if view._reward_equipped:
			hide()
		else:
			_hint("claim", view._reward_equip, "TRANG BỊ SKIN MỚI", "Đủ 9 mảnh! Chạm để mặc skin này cho súng.")
		return
	if is_instance_valid(view._gun_skin_closeup):
		var equip := _find("equip")
		if equip and view._progress.equipped_variant(journey.collection) == journey.variant:
			_hint("ready", null, "SẴN SÀNG THỬ SKIN", "Trang bị xong, quay lại bàn để bắn thử.", "VÀO BÀN CHƠI", _play)
		elif equip:
			_hint("equip", equip, "TRANG BỊ SKIN MỚI", "Mang diện mạo này vào bàn chơi.")
		else:
			_hint("preview", null, "GHÉP ĐỂ NHẬN SKIN", "Chọn ô trên bàn ghép để mở trang phục này.", "ĐẾN BÀN GHÉP", view._open_collection.bind(journey.collection, journey.variant))
		return
	if journey.equipped:
		_hint("ready", null, "ĐÃ TRANG BỊ", "Skin mới sẽ xuất hiện trong bàn chơi.", "VÀO BÀN CHƠI", _play)
		return
	if not journey.claimed_collection.is_empty() and view._progress.owns_variant(journey.claimed_collection, journey.claimed_variant):
		_hint("claimed", null, "SKIN ĐÃ SẴN SÀNG", "Trang bị skin vừa nhận để mang vào bàn.", "XEM & TRANG BỊ", _show_claimed)
		return
	if view.catalog_only:
		if is_instance_valid(view._gun_skin_preview):
			var upgrade := _find("upgrade")
			_hint("upgrade", upgrade, "GHÉP SKIN NÀY", "Chạm Nâng cấp để vào bàn ghép.")
		else:
			_hint("collection", _find("collection"), "CHỌN BỘ SKIN", "Chạm vào bộ trang phục bạn muốn thử.")
		return
	if is_instance_valid(view._entry):
		_hint("entry", _find("entry"), "VÀO BÀN GHÉP", "Ngọc mới đã sẵn sàng để sử dụng.")
		return
	if view._purchase.visible or view._pearl_purchase.visible:
		hide()
		return
	if view._pearl_sources.visible:
		_hint("pearls", _find("hunt"), "SĂN BOSS NHẬN NGỌC", "Hạ boss để có ngọc ghép. Bạn cũng có thể đổi vàng ở đây.")
		return
	if view._reward.visible:
		_hint("claim", view._reward_claim, "NHẬN SKIN MỚI", "Đủ 9 mảnh! Chạm để nhận trang phục.")
		return
	if view._progress.owns_variant(view.selected_collection, view._variant):
		journey.claimed_collection = view.selected_collection
		journey.claimed_variant = view._variant
		_hint("owned", null, "BẠN ĐÃ CÓ SKIN NÀY", "Mở skin để trang bị và thử trong bàn chơi.", "XEM & TRANG BỊ", _show_claimed)
		return
	if view._collect.visible:
		_hint("complete", view._collect, "MỞ SKIN MỚI", "Đủ 9 mảnh! Mở phần thưởng của bạn.")
		return
	if view._base_button.visible:
		_hint("base", view._base_button, "CẦN SÚNG GỐC", "Skin mới được gắn lên súng gốc của bộ này.")
		return
	if view._variant == Progress.BOARD_COUNT:
		_hint("prestige", null, "THU ĐỦ BỘ ĐA SẮC", "Nhận đủ %d skin đa sắc để mở Hàng Hiệu." % view._progress.board_count(), "XEM SKIN CẦN THU", view._continue_hunting)
		return
	if view._forge_panel.visible:
		if view._forge_action.disabled:
			_hint("need_pearls", view._forge_sources_button, "KIẾM THÊM NGỌC", "Chạm để xem cách kiếm hoặc đổi ngọc.")
		else:
			_hint("forge", view._forge_action, "CHẠM ĐỂ GHÉP", "Số ngọc và tỷ lệ nằm ngay trên bảng này.")
		return
	if is_instance_valid(view._seal_board) and view._seal_selected >= 0:
		if view._progress.pearl_total() < view._progress.forge_cost(view._variant,view._seal_selected/3):
			_hint("need_pearls",view._board_sources_button,"KIẾM THÊM NGỌC","Chạm để xem cách kiếm hoặc đổi ngọc.")
		else:
			_hint("forge",view._seal_action,"CHẠM ĐỂ GHÉP","Giá và tỷ lệ nằm ngay phía trên nút này.")
		return
	var unopened: Button
	for i in 9:
		if not view._progress.has_piece(view._variant, i):
			unopened = view._piece_buttons[i]
			break
	if journey.attempts == 0:
		_hint("piece", unopened, "CHỌN MỘT VIÊN NGỌC" if is_instance_valid(view._seal_board) else "CHỌN MỘT Ô TRỐNG", "Mở đủ 9 phong ấn để nhận skin." if is_instance_valid(view._seal_board) else "Ghép đủ 9 mảnh để nhận skin.")
	else:
		_hint("continue", unopened, "GHÉP ĐỦ 9 MẢNH", "Đã có %d/9 mảnh. Tiếp tục chọn ô chưa mở." % view._progress.count_pieces(view._variant))

func _find(role: String) -> Control:
	for node in view._stage.find_children("*", "Control", true, false):
		if node.get_meta("touch_guide", "") == role and node.is_visible_in_tree() and not node.is_queued_for_deletion():
			if node is BaseButton and node.disabled:
				continue
			var rect := _visible_rect(node)
			if rect.size.x >= 35 and rect.size.y >= 35:
				return node
	return null

func _visible_rect(node: Control) -> Rect2:
	var rect := node.get_global_rect()
	var parent := node.get_parent()
	while parent and parent != view._stage:
		if parent is Control and parent.clip_contents:
			rect = rect.intersection(parent.get_global_rect())
		parent = parent.get_parent()
	var inverse := get_global_transform().affine_inverse()
	return Rect2(inverse * rect.position, inverse.basis_xform(rect.size)).intersection(Rect2(Vector2.ZERO, SIZE))

func _hint(id: String, control: Control, title: String, description: String, button_text := "", callback := Callable()) -> void:
	if step != id and OS.is_debug_build():
		print("[SkinTouchGuide] ", id)
	step = id
	target = control
	_action = callback
	var key := title + description + button_text
	if key != _text_key:
		_text_key = key
		heading.text = title
		detail.text = description
		action.text = button_text
		action.visible = not button_text.is_empty()
		bubble.reset_size()
	bubble.show()
	skip.text = "ĐÃ HIỂU" if id == "ready" else "BỎ QUA"
	if is_instance_valid(control):
		focus_rect = _visible_rect(control).grow(5).intersection(Rect2(Vector2(3,3), SIZE - Vector2(6,6)))
	else:
		focus_rect = Rect2(48, 410, 544, 0)
	rim.visible = is_instance_valid(control)
	pointer.visible = rim.visible
	for shade in shades:
		shade.visible = rim.visible
	if rim.visible:
		rim.position = focus_rect.position
		rim.size = focus_rect.size
		_set_rect(shades[0], Rect2(0, 0, 640, focus_rect.position.y))
		_set_rect(shades[1], Rect2(0, focus_rect.end.y, 640, 1136-focus_rect.end.y))
		_set_rect(shades[2], Rect2(0, focus_rect.position.y, focus_rect.position.x, focus_rect.size.y))
		_set_rect(shades[3], Rect2(focus_rect.end.x, focus_rect.position.y, 640-focus_rect.end.x, focus_rect.size.y))
		pointer.position.x = clampf(focus_rect.end.x - 22, 4, 570)
	var height := maxf(bubble.get_combined_minimum_size().y, 130.0)
	var below := focus_rect.end.y + 82.0
	var y := below if below + height < 1118 else focus_rect.position.y - height - 26
	bubble.position = Vector2(48, clampf(y, 14, 1120-height))
	bubble.size = Vector2(544, height)

func _build_intro() -> void:
	print("[SkinTouchGuide] preview")
	for node in [bubble, rim, pointer]:
		node.hide()
	for shade in shades:
		shade.hide()
	var first := _find("collection")
	if first:
		journey.collection = str(first.get_meta("guide_collection", "carrot"))
	intro = PanelContainer.new()
	intro.name = "TouchGuidePreview"
	intro.position = Vector2(44, 288)
	intro.size = Vector2(552, 0)
	intro.add_theme_stylebox_override("panel", _style(Color("#0b2549fa"), Color("#ffe07a"), 24))
	add_child(intro)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_"+side, 20)
	intro.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	_label(column, "MỞ SKIN · ĐỔI DIỆN MẠO", 27, Color("#ffe07a"))
	var display := Control.new()
	display.custom_minimum_size = Vector2(0, 304)
	display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(display)
	_intro_base = _image(display, _art(journey.collection, -1))
	_intro_skin = _image(display, _art(journey.collection, 0))
	for image in [_intro_base, _intro_skin]:
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.pivot_offset = Vector2(256, 152)
	_intro_skin.modulate.a = 0
	_label(column, "Ghép 9 mảnh để nhận skin mới", 23, Color("#eff8ff"))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	_button(buttons, "BẮT ĐẦU", finish_intro).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(buttons, "BỎ QUA", finish).custom_minimum_size.x = 140
	_intro_started = Time.get_ticks_msec()

func finish_intro() -> void:
	journey.intro_seen = true
	if is_instance_valid(intro):
		intro.hide()
	refresh()

func finish() -> void:
	journey.active = false
	var saved := ConfigFile.new()
	saved.set_value("guide", "finished", true)
	saved.save(journey.save_path)
	hide()

func _activate() -> void:
	if _action.is_valid():
		_action.call()

func _show_claimed() -> void:
	var collection := journey.claimed_collection
	var variant := journey.claimed_variant
	var art := _art(collection, variant)
	view._show_gun_skin_closeup(art, "SKIN VỪA NHẬN", -1, collection, variant)

func _play() -> void:
	finish()
	if view.catalog_only:
		view.queue_free()
	else:
		view._leave_collection_flow()
	if not ScreenMgr.getCurrScreen() is RoomScene:
		PrototypeQA._join_room()

static func _art(collection: String, variant: int) -> Texture2D:
	if collection == "dragon":
		return load("res://scenes/event/skin_puzzle_demo/dragon_skins/dragon_base.png") if variant < 0 else Art.DRAGONS[variant]
	if variant < 0:
		return Art.gun_skin_art(collection + "-base")
	for group in Art.GUN_SKIN_SETS:
		if group[1] == collection:
			return Art.gun_skin_art(group[2][3 if variant == Progress.BOARD_COUNT else variant][1])
	return null

static func _style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style

static func _image(parent: Node, texture: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture = texture
	parent.add_child(image)
	return image

static func _label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

static func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 76
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_stylebox_override("normal", _style(Color("#1e5077"), Color("#81d9ed"), 11))
	button.add_theme_stylebox_override("hover", _style(Color("#31739e"), Color("#ffe07a"), 11))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

static func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
