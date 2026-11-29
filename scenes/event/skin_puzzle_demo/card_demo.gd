extends CanvasLayer

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const TouchGuide := preload("res://scenes/event/skin_puzzle_demo/touch_guide.gd")
const SealBoard := preload("res://scenes/event/skin_puzzle_demo/seal_board.gd")
const VariantArt := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
const PEARL_ICON := preload("res://scenes/event/skin_puzzle_demo/black_pearl.png")
const FORGE_GOLD_LIGHT := preload("res://scenes/event/skin_puzzle_demo/forge_gold_light.gdshader")
const FORGE_GOLD_FLASH := preload("res://scenes/event/skin_puzzle_demo/card_ui/forge_gold_flash.jpg")
const FORGE_GOLD_RING := preload("res://scenes/event/skin_puzzle_demo/card_ui/forge_gold_ring.jpg")
const FORGE_GOLD_SPARKS := preload("res://scenes/event/skin_puzzle_demo/card_ui/forge_gold_sparks.jpg")
const EXCHANGE_GOLD_ICON := preload("res://assets/markets/vn/texture/sheet/frames/item-1/common_gold.png.tres")
const PEARL_SHOP_FRAME := preload("res://assets/markets/vn/texture/particular/popup_06.png")
const SHOP_CONFIRM_FRAME := preload("res://assets/markets/vn/texture/particular/popup_02.png")
const EVENT_BACK := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_exit_red.png.tres")
const SHOP_CLOSE := preload("res://assets/markets/vn/texture/sheet/frames/button/common_btn_close.png.tres")
const SHOP_FIELD := preload("res://assets/markets/vn/texture/sheet/frames/container/ui_frame_input_field.png.tres")
const SHOP_PLUS := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_plus_green.png.tres")
const SHOP_PLUS_DISABLED := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_plus_green_disable.png.tres")
const SHOP_MINUS := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_minus_green.png.tres")
const SHOP_MINUS_DISABLED := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_minus_green_disable.png.tres")
const SHOP_BUY := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_elipse_yellow.png.tres")
const SHOP_BUY_DISABLED := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_elipse_yellow_disable.png.tres")
const SHOP_BLUE_BUTTON := preload("res://assets/markets/vn/texture/sheet/frames/button/btn_blue_2.png.tres")
const SHOP_DAILY_ICON := preload("res://assets/markets/vn/texture/sheet/frames/chest/QuestChest_01.png.tres")
const SHOP_BOSS_ICON := preload("res://assets/markets/vn/texture/sheet/frames/endless-boss/endless-boss-lobby/icon_BossTG.png.tres")
const SHOP_INK := Color("#154675")
const SHOP_WHITE := Color("#effdff")
const ENTRY_BACKGROUND := preload("res://scenes/event/skin_puzzle_demo/card_ui/pearl_entry_background.png")
const ENTRY_BUTTON := preload("res://scenes/event/skin_puzzle_demo/card_ui/pearl_entry_button.png")
const ELEMENT_PALETTE := preload("res://scenes/event/skin_puzzle_demo/element_palette.gdshader")
const CATALOG_BANNER := preload("res://scenes/event/skin_puzzle_demo/card_ui/catalog_banner.png")
const CATALOG_BANNER_SHADER := preload("res://scenes/event/skin_puzzle_demo/catalog_banner.gdshader")
const CATALOG_ACCENTS := {
	"carrot": Color("#58acff"),
	"trickster": Color("#4f90ee"),
	"swords": Color("#518fdb"),
	"duck": Color("#4cbbf6"),
	"dragon": Color("#45bff2"),
}
const SKIN_BANNER_HEIGHT := 174
const VARIANT_BANNER_HEIGHT := 216
const SKIN_PORTRAIT_HOVER_SCALE := 1.035
const BANNER_SPACING := 13
const BASE_SKIN_BANNER_SPACING := 15
const VARIANT_SLOT_COLORS := [
	[Color("#d1d9e5"), Color("#f0f5ff"), 0.0],
	[Color("#53d67b"), Color("#9df3ac"), 0.0],
	[Color("#f74876"), Color("#ff9db4"), 0.0],
	[Color("#ffbd44"), Color("#ffe283"), 0.56],
	[Color("#ad64ff"), Color("#ffd273"), 1.0],
]
const SLOT_GLASS := preload("res://scenes/event/skin_puzzle_demo/skin_slot_glass.gdshader")
const GUN_SKIN_TIERS := [
	["THƯỜNG", 0, Color("#98eb78"), preload("res://scenes/event/skin_puzzle_demo/rarity_gems/common.png")],
	["HIẾM", 300, Color("#81d9ff"), preload("res://scenes/event/skin_puzzle_demo/rarity_gems/rare.png")],
	["SIÊU HIẾM", 450, Color("#ff909b"), preload("res://scenes/event/skin_puzzle_demo/rarity_gems/super_rare.png")],
	["HUYỀN THOẠI", 555, Color("#ffda7f"), preload("res://scenes/event/skin_puzzle_demo/rarity_gems/legendary.png")],
	["HÀNG HIỆU", 850, Color("#e1b1ff"), preload("res://scenes/event/skin_puzzle_demo/rarity_gems/prestige_gold_wings.png")],
]
const DEMO_GUN_SKIN_IDS := Progress.GUN_COLLECTION_ITEMS
const GUN_SKIN_SETS := VariantArt.GUN_SKIN_SETS
const COLLECTION_NAMES := ["Rồng", "Tam Vỹ Hồ", "Phượng Hoàng", "Boss Lân"]
const BASE_DRAGON := preload("res://scenes/event/skin_puzzle_demo/dragon_skins/dragon_base.png")
const FOX_BOSS_ICON := preload("res://assets/markets/vn/texture/sheet/frames/item-1/fox_0_icon.png.tres")
const EXTRA_ART := [preload("res://scenes/event/skin_puzzle_demo/splash_art/fox.png"), preload("res://scenes/event/skin_puzzle_demo/splash_art/phoenix.png"), preload("res://scenes/event/skin_puzzle_demo/splash_art/lion.png")]
const REWARD_COLORS := [Color("#54dfff"), Color("#87ef83"), Color("#ff813f"), Color("#b580ff"), Color("#ffe39a")]
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")
const HALL := preload("res://scenes/event/skin_puzzle_demo/card_ui/hall.png")
const TITLE := preload("res://scenes/event/skin_puzzle_demo/card_ui/title-ngoc-hoa-text-only.tres")
const BAR := preload("res://scenes/event/skin_puzzle_demo/card_ui/bar_fill.png")
const BAR_SLOT := preload("res://scenes/event/skin_puzzle_demo/card_ui/bar_slot.png")
const MESSAGE_SLOT := preload("res://scenes/event/skin_puzzle_demo/card_ui/message_slot.png")
const MESSAGE_PLATINUM := preload("res://scenes/event/skin_puzzle_demo/card_ui/message_platinum.png")
const REWARD_BURST_NAMES := ["common", "rare", "super_rare", "legendary", "prestige"]
const REWARD_BURST_FRAME_COUNTS := [20, 35, 20, 20, 20]
const REWARD_BURST_REVEAL_FRAMES := [8, 17, 8, 8, 9]
const REWARD_BURST_FRAME_SIZE := Vector2(288, 512)
const REWARD_BURST_FPS := 25.0
const REWARD_BURST_COLUMNS := 7
const CLAIM := preload("res://scenes/event/skin_puzzle_demo/card_ui/claim.png")
const EMBLEM := preload("res://scenes/event/skin_puzzle_demo/card_ui/back_emblem.png")
const BACKS := [preload("res://scenes/event/skin_puzzle_demo/card_ui/back_green.png"), preload("res://scenes/event/skin_puzzle_demo/card_ui/back_purple.png"), preload("res://scenes/event/skin_puzzle_demo/card_ui/back_gold.png")]
const PLATINUM_CARDS := [
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_01.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_02.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_03.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_04.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_05.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_06.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_07.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_08.png"),
	preload("res://scenes/event/skin_puzzle_demo/card_ui/platinum_09.png"),
]
const SPLASH_ART := [
	preload("res://scenes/event/skin_puzzle_demo/splash_art/ocean.png"),
	preload("res://scenes/event/skin_puzzle_demo/splash_art/nature.png"),
	preload("res://scenes/event/skin_puzzle_demo/splash_art/inferno.png"),
	preload("res://scenes/event/skin_puzzle_demo/splash_art/thunder.png"),
]
const DRAGONS := VariantArt.DRAGONS
const NAMES := ["Đại Dương", "Thiên Nhiên", "Hỏa Ngục", "Thiên Lôi", "Bạch Kim"]
const DESIGN_SIZE := Vector2(640, 1136)
const GUIDE_BACKDROP := Color("#050a17f0")
const PRESTIGE_OWNED := Color("#1c6b3e")
const PRESTIGE_MISSING := Color("#392451")
const CELL_SIZE := Vector2(156, 163)
const PLATINUM := Progress.BOARD_COUNT


var room_progress: Progress
static var _catalog_intro_shown := false

var intro_only := false
var catalog_only := false
var wardrobe_only := false
var _slot_glass: ShaderMaterial
var _prestige_glass: ShaderMaterial
var _gun_skin_ownership_rows := {}
var _dragon_base_status: Label
var _owned_gun_skin_count: Label
var _gun_skin_closeup: Control
var _gun_skin_preview: Control
var _wardrobe: Control
var _wardrobe_scroll: ScrollContainer
var _wardrobe_sections: VBoxContainer
var _wardrobe_grids: Array[GridContainer] = []
var _wardrobe_headers: Array[Control] = []
var _wardrobe_tabs: Array[Button] = []
var _wardrobe_tier := 0
var _entry_pearls := 0
var _entry_ready := false
var _sources_hint: Label
var _forge_sources_button: Button
var selected_collection := "dragon"
var requested_variant := -1
var _collection_index := 0
var _gun_collection: Array = []
var _palette_materials: Array[ShaderMaterial] = []
var _intro: Control
var _entry: Control
var _entry_guide: Control
var _guide_backdrop: ColorRect
var _entry_backdrop: TextureRect
var _pearl_count: Label
var _pearl_sources: Control
var _pearl_gold_balance: Label
var _pearl_week_label: Label
var _pearl_minus: Button
var _pearl_plus: Button
var _pearl_quantity_input: LineEdit
var _pearl_total_label: Label
var _pearl_buy_button: Button
var _pearl_quantity := 1
var _pearl_purchase_status: Label
var _exchange_effect: Control
var _pearl_purchase: Control
var _pearl_confirm_price: Label
var _pearl_confirm_amount: Label
var _pearl_confirm_cancel: Button
var _pending_pearl_quantity := 0
var _pending_pearl_cost := 0
var _pending_pearl_week := -1
var _variant := 0
var _progress: Progress
var _forge_panel: Control
var _board_sources_button: Button
var _forge_result: Label
var _forge_wallet: Label
var _forge_wallet_icon: TextureRect
var _forge_button_glow: TextureRect
var _forge_slot := -1
var _forge_color := 0
var _forge_face: TextureRect
var _piece_buttons: Array[Button] = []
var _piece_feedback: Array[Tween] = []
var _opening_piece := -1
var _forge_balance: Label
var _forge_chance: Label
var _forge_chance_bar: ProgressBar
var _forge_chance_track: Panel
var _forge_chance_tween: Tween
var _forge_chance_target := -1
var _forge_policy: Label
var _forge_action: Button
var _forge_window: Panel
var _forge_breaking := false
var _boss_hint: Label
var _balance: Label
var _base_button: Button
var _faces: Dictionary = {}
var _busy := false
var _undo_button: Button
var _undo_feedback: Tween
var _root: ColorRect
var _touch_guide: Control
var _seal_board: Control
var _seal_frame: Panel
var _seal_instruction: Label
var _seal_cost_panel: Panel
var _seal_action_card: Panel
var _prestige_preview: Control
var _prestige_requirements: Panel
var _prestige_requirement_title: Label
var _prestige_cards: Array[Button] = []
var _prestige_milestones: Control
var _prestige_steps: Array[Button] = []
var _prestige_step_badges: Array[Control] = []
var _prestige_action_styled := false
var _seal_selected := -1
var _seal_action: Button
var _seal_cost: Label
var _seal_chance: Label
var _seal_remaining: Label
var _seal_progress: ProgressBar
var _seal_complete_glow: ColorRect
var _seal_rank: Label
var _seal_notice := ""
var suppress_entry_notice := false
var _stage: Control
var _backs: Array[TextureRect] = []
var _fronts: Array[TextureRect] = []
var _joined_portrait: TextureRect
var _purchase: ConfirmationDialog
var _continue_button: Button
var _bar_clip: Control
var _count: Label
var _board_name: Label
var _base_status: Label
var _message_art: TextureRect
var _message: Label
var _flow_hint: Label
var _hunt_goal: Label
var _next: Button
var _collect: TextureButton
var _reward: Control
var _reward_burst: AnimatedSprite2D
var _reward_burst_rank := -1
var _reward_preview_only := false
var _reward_art: TextureRect
var _reward_halo: TextureRect
var _reward_darkness: ColorRect
var _reward_title: Label
var _reward_claim: TextureButton
var _bar_tween: Tween
var _reward_tween: Tween


func _ready() -> void:
	if PrototypeQA.enabled():
		add_to_group("qa_skin_ui")
	_root = ColorRect.new()
	_root.color = Color("#062e51")
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage = Control.new()
	_stage.size = DESIGN_SIZE
	_root.add_child(_stage)
	_root.resized.connect(_fit_stage)
	_fit_stage()
	if intro_only:
		_root.color = GUIDE_BACKDROP
		_build_intro(_stage, queue_free)
		return
	_progress = room_progress if room_progress else Progress.shared()
	if not _progress.can_save_progress():
		_event_back_button(_stage, Vector2(49, 56), queue_free)
		_label(_stage, Rect2(28, 422, 584, 64), "CHƯA ĐỌC ĐƯỢC TIẾN ĐỘ", 34)
		var message := _label(_stage, Rect2(60, 500, 520, 126),
			"Tệp lưu đã được giữ lại. Hãy khôi phục bản sao rồi mở lại game.", 25)
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	if catalog_only:
		_build_catalog()
		_refresh_owned_gun_skin_count()
		_progress.changed.connect(_refresh_owned_gun_skin_count)
		EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_id = null): _refresh_owned_gun_skin_count())
		if wardrobe_only:
			_show_wardrobe()
		elif not _catalog_intro_shown:
			_catalog_intro_shown = true
			if not PrototypeQA.enabled():
				_show_guide(_stage)
		TouchGuide.attach(self)
		return
	_apply_collection(selected_collection)
	_build_board()
	_build_reward()
	_build_forge()
	if not is_instance_valid(_seal_board) and (PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX)):
		_undo_button = _pill(Rect2(462, 993, 160, 45), "↶ Hoàn tác", _undo_action, 18)
		_undo_button.z_index = 25
		_undo_button.focus_mode = Control.FOCUS_NONE
	_build_pearl_sources()
	_progress.changed.connect(_on_progress_changed)
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_id = null): _on_progress_changed())
	_select_next_reward()
	if requested_variant == PLATINUM or (requested_variant >= 0 and requested_variant < _progress.board_count()):
		_variant = requested_variant
	elif selected_collection == "dragon" and _progress.dragon_starter_next_day() > 0:
		_variant = Progress.DRAGON_STARTER_BOARD
	_refresh()
	if not suppress_entry_notice:
		_show_entry_if_needed()
	TouchGuide.attach(self)
	if PrototypeQA.enabled():
		PrototypeQA.refresh_test_controls.call_deferred()
		_root.visibility_changed.connect(PrototypeQA.refresh_test_controls)
		tree_exited.connect(func(): PrototypeQA.refresh_test_controls.call_deferred())


func _input(event: InputEvent) -> void:
	if not _root.visible or not event.is_action_pressed("ui_cancel"):
		return
	if _progress and not _progress.can_save_progress():
		get_viewport().set_input_as_handled()
		queue_free()
		return
	if not intro_only and not catalog_only and _purchase.visible:
		return
	get_viewport().set_input_as_handled()
	if is_instance_valid(_entry_guide):
		_entry_guide.queue_free()
	elif is_instance_valid(_gun_skin_closeup):
		_close_gun_skin_closeup()
	elif is_instance_valid(_gun_skin_preview):
		_close_gun_skin_preview()
	elif catalog_only and _wardrobe.visible and not wardrobe_only:
		_wardrobe.hide()
	elif intro_only or catalog_only:
		queue_free()
	elif is_instance_valid(_exchange_effect):
		return
	elif is_instance_valid(_entry):
		_close_entry()
	elif _pearl_purchase.visible:
		_cancel_pearl_exchange()
	elif _pearl_sources.visible:
		if _pearl_quantity_input.has_focus():
			_pearl_quantity_input.release_focus()
		else:
			_pearl_sources.hide()
	elif _forge_panel.visible:
		_dismiss_forge()
	elif _reward.visible:
		_hide_reward()
		_refresh()
	else:
		queue_free()


func _fit_stage() -> void:
	var zoom := minf(_root.size.x / DESIGN_SIZE.x, _root.size.y / DESIGN_SIZE.y)
	_stage.scale = Vector2.ONE * zoom
	_stage.position = (_root.size - DESIGN_SIZE * zoom) * 0.5
	_fit_entry_backdrop()
	_fit_guide_backdrop()
	_fit_reward_darkness()


func _apply_collection(id: String) -> void:
	_progress.select_collection(id)
	_collection_index = Progress.COLLECTION_IDS.find(_progress.collection_id)
	_gun_collection = []
	for skin: Array in GUN_SKIN_SETS:
		if skin[1] == _progress.collection_id:
			_gun_collection = skin
			break
	_faces.clear()
	_palette_materials.clear()
	for tint: Color in REWARD_COLORS:
		var palette := ShaderMaterial.new()
		palette.shader = ELEMENT_PALETTE
		palette.set_shader_parameter("palette", Vector3(tint.r, tint.g, tint.b))
		_palette_materials.append(palette)


func _collection_name() -> String:
	return COLLECTION_NAMES[_collection_index] if _gun_collection.is_empty() else _gun_collection[0]


func _skin_name(index: int) -> String:
	if not _gun_collection.is_empty():
		var option: Array = _gun_collection[2][3 if index == PLATINUM else mini(index, 2)]
		return option[0]
	return _collection_name() + " " + NAMES[index]


func _has_base() -> bool:
	return _progress.has_base_skin(_progress.collection_id)


func _build_catalog() -> void:
	_root.color = Color("#08172d")
	_add_catalog_backdrop(_stage, Color("#0c294fb5"))
	_event_back_button(_stage, Vector2(49, 56), queue_free)
	_add_guide_button(Rect2(553, 27, 58, 58))
	var catalog_title := _label(_stage, Rect2(77, 27, 486, 59), "TRANG PHỤC ĐA SẮC", 42)
	catalog_title.add_theme_color_override("font_color", Color("#fff3dc"))
	catalog_title.add_theme_color_override("font_outline_color", Color("#07152a"))
	catalog_title.add_theme_constant_override("outline_size", 7)
	_owned_gun_skin_count = _label(_stage, Rect2(72, 85, 496, 30), "", 23)
	_owned_gun_skin_count.add_theme_color_override("font_color", Color("#c6e9ff"))

	var rows := _catalog_list(_stage, Rect2(26, 121, 592, 934))
	rows.add_theme_constant_override("separation", BASE_SKIN_BANNER_SPACING)
	var dragon_options := []
	for index in DRAGONS.size():
		dragon_options.append(["Rồng " + NAMES[index], DRAGONS[index]])
	for skin: Array in GUN_SKIN_SETS + [["Rồng", "dragon", dragon_options]]:
		_add_catalog_banner(rows, skin)
	_add_base_gun_skin_rows(rows)

	var footer := ColorRect.new()
	footer.color = Color("#081a32")
	footer.position = Vector2(0, 1060)
	footer.size = Vector2(DESIGN_SIZE.x, DESIGN_SIZE.y - footer.position.y)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(footer)
	_textured_button(_stage, Rect2(132, 1068, 376, 56), "Bộ sưu tập sự kiện", SHOP_BUY, _show_wardrobe, 24)
	_build_wardrobe()


func _add_catalog_backdrop(parent: Control, shade_color := Color("#100d29b5")) -> void:
	_image(parent, HALL, Rect2(Vector2.ZERO, DESIGN_SIZE)).self_modulate = Color("#52618a")
	var shade := ColorRect.new()
	shade.color = shade_color
	shade.size = DESIGN_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)


func _banner_surface(row: Panel, tint: Color, rim := Color.TRANSPARENT, sparkle := 0.0) -> ColorRect:
	row.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = CATALOG_BANNER_SHADER
	material.set_shader_parameter("backdrop", CATALOG_BANNER)
	material.set_shader_parameter("accent", tint)
	if rim.a > 0.0:
		material.set_shader_parameter("use_rarity_colors", true)
		material.set_shader_parameter("rim_accent", rim)
		material.set_shader_parameter("sparkle", sparkle)
		material.set_shader_parameter("emphasis", 0.0)
	surface.material = material
	row.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return surface


func _add_catalog_banner(rows: VBoxContainer, skin: Array) -> void:
	var key: String = skin[1]
	var is_dragon := key == "dragon"
	var tint: Color = CATALOG_ACCENTS[key]
	var row := Panel.new()
	row.set_meta("touch_guide", "collection")
	row.set_meta("guide_collection", key)
	row.custom_minimum_size.y = SKIN_BANNER_HEIGHT
	rows.add_child(row)

	var background := _banner_surface(row, tint, tint.lightened(0.32))

	var art := BASE_DRAGON if is_dragon else _gun_skin_art(key + "-base")
	var portrait := _add_banner_portrait(row, art, 307.0)
	var title := _label(row, Rect2(23, 8, 321, 46), skin[0], 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_color", Color("#fff8ed"))
	title.add_theme_color_override("font_outline_color", Color("#080920"))
	title.add_theme_constant_override("outline_size", 6)

	var summary := _label(row, Rect2(24, 52, 310, 25), "%d đa sắc  ·  1 hàng hiệu" % (skin[2].size() - 1), 21)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary.add_theme_color_override("font_color", tint.lightened(0.48))

	var status := _label(row, Rect2(24, 79, 285, 24), "", 18)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var item_id := int(DEMO_GUN_SKIN_IDS.get(key, 0))
	if item_id > 0:
		_gun_skin_ownership_rows[item_id] = [status, ""]
	else:
		_dragon_base_status = status

	var cta_label := _label(row, Rect2(24, 107, 200, 42), "XEM SKIN ›", 21)
	cta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cta_label.add_theme_color_override("font_color", Color("#ffdf58"))
	var open_details := _show_gun_skin_preview.bind(skin)
	_add_skin_slot_button(row, background, portrait, tint.lightened(0.25), open_details, "Xem bộ skin " + skin[0])


func _add_base_gun_skin_rows(rows: VBoxContainer) -> void:
	var configs := ItemsManager.getInstance().getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN])
	var secret_ids := {}
	for config: ItemConfigData in configs:
		if config.getSecretId() > 0:
			secret_ids[config.getSecretId()] = true
	configs.sort_custom(func(a: ItemConfigData, b: ItemConfigData) -> bool: return a.getId() < b.getId())
	var section := _label(rows, Rect2(), "Skin gốc khác", 24)
	section.custom_minimum_size.y = 41
	section.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	section.add_theme_color_override("font_color", Color("#c5e5ff"))
	var row_style := _panel_style(Color("#132949"), Color("#4f84b3"), 17)
	row_style.border_width_bottom = 5
	row_style.shadow_color = Color("#040b19ae")
	row_style.shadow_size = 3
	row_style.shadow_offset = Vector2(0, 2)
	for config: ItemConfigData in configs:
		var id := config.getId()
		if secret_ids.has(id) or DEMO_GUN_SKIN_IDS.values().has(id):
			continue
		var row := Panel.new()
		row.custom_minimum_size.y = 100
		row.add_theme_stylebox_override("panel", row_style)
		rows.add_child(row)
		var icon := ResMgr.getTexture(config.getIcon())
		if icon == null:
			icon = ResMgr.getTexture("inventory_icon_gunskin_default.png")
		_image(row, icon, Rect2(426, 5, 116, 90), true)
		var title := _label(row, Rect2(23, 10, 385, 38), config.getName(), 26)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var status := _label(row, Rect2(24, 50, 380, 36), "", 18)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_gun_skin_ownership_rows[id] = [status, "Chưa có gói đa sắc"]


func _refresh_owned_gun_skin_count() -> void:
	var manager := ItemsManager.getInstance()
	var owned := 0
	for id: int in _gun_skin_ownership_rows:
		var has_skin := manager.hasItem(id)
		for key: String in DEMO_GUN_SKIN_IDS:
			if DEMO_GUN_SKIN_IDS[key] == id:
				has_skin = _progress.has_base_skin(key)
				break
		var entry: Array = _gun_skin_ownership_rows[id]
		var status: Label = entry[0]
		status.text = "Đã sở hữu skin gốc" if has_skin else "Chưa sở hữu skin gốc"
		if not str(entry[1]).is_empty():
			status.text += "  ·  " + str(entry[1])
		status.add_theme_color_override("font_color", Color("#a7f2ce") if has_skin else Color("#c4ccd7"))
		owned += int(has_skin)
	_owned_gun_skin_count.text = "Skin gốc đã sở hữu · %d/%d" % [owned, _gun_skin_ownership_rows.size()]
	if is_instance_valid(_dragon_base_status):
		var has_dragon := _progress.has_base_skin("dragon")
		_dragon_base_status.text = "Đã sở hữu skin gốc" if has_dragon else "Chưa sở hữu skin gốc"
		_dragon_base_status.add_theme_color_override("font_color", Color("#a7f2ce") if has_dragon else Color("#c4ccd7"))


func _apply_slot_glass(slot: Panel, prestige := false) -> ColorRect:
	if _slot_glass == null:
		_slot_glass = ShaderMaterial.new()
		_slot_glass.shader = SLOT_GLASS
		_prestige_glass = _slot_glass.duplicate()
		_prestige_glass.set_shader_parameter("upper_tint", Color("#79594d"))
		_prestige_glass.set_shader_parameter("lower_tint", Color("#342244"))
		_prestige_glass.set_shader_parameter("rim_tint", Color("#ffe1a1"))
	slot.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var glass := ColorRect.new()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.material = _prestige_glass if prestige else _slot_glass
	slot.add_child(glass)
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return glass


func _add_skin_slot_button(row: Panel, glass: ColorRect, portrait: TextureRect, tint: Color, action: Callable, hint: String) -> void:
	var material := glass.material as ShaderMaterial
	var raised_banner: bool = material != null and material.shader == CATALOG_BANNER_SHADER and material.get_shader_parameter("use_rarity_colors") == true
	var outline: Panel
	if not raised_banner:
		outline = Panel.new()
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := _panel_style(Color.TRANSPARENT, tint, 25)
		style.shadow_color = Color(tint, 0.32)
		style.shadow_size = 5
		outline.add_theme_stylebox_override("panel", style)
		row.add_child(outline)
		outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		outline.offset_left = 4.0
		outline.offset_top = 4.0
		outline.offset_right = -4.0
		outline.offset_bottom = -7.0
		outline.modulate.a = 0.0

	var button := Button.new()
	button.flat = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if raised_banner:
		button.accessibility_name = hint
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			button.add_theme_stylebox_override(state, empty)
	else:
		button.tooltip_text = hint
	button.pressed.connect(action)
	row.add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	portrait.pivot_offset = portrait.size * 0.5
	glass.resized.connect(func(): glass.pivot_offset = glass.size * 0.5)
	var feedback := func(highlight: float, zoom: float, duration: float) -> void:
		var active: Tween = button.get_meta("skin_feedback") if button.has_meta("skin_feedback") else null
		if active and active.is_valid():
			active.kill()
		var tween := button.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.set_ignore_time_scale()
		if raised_banner:
			tween.tween_method(func(value: float): material.set_shader_parameter("emphasis", value),
				float(material.get_shader_parameter("emphasis")), highlight, duration)
		else:
			tween.tween_property(outline, "modulate:a", highlight, duration)
			tween.tween_property(glass, "scale", Vector2.ONE * minf(zoom, 1.0), duration)
		tween.tween_property(portrait, "scale", Vector2.ONE * zoom, duration)
		button.set_meta("skin_feedback", tween)
	button.mouse_entered.connect(func(): feedback.call(0.82, SKIN_PORTRAIT_HOVER_SCALE, 0.14))
	button.mouse_exited.connect(func(): feedback.call(0.82 if raised_banner and button.has_focus() else 0.0, 1.0, 0.16))
	if raised_banner:
		button.focus_entered.connect(func(): feedback.call(0.82, 1.0, 0.14))
		button.focus_exited.connect(func(): feedback.call(0.82 if button.is_hovered() else 0.0, 1.0, 0.16))
	button.button_down.connect(func(): feedback.call(1.0, 0.975, 0.08))
	button.button_up.connect(func():
		var hovered := button.is_hovered()
		feedback.call(0.82 if hovered or (raised_banner and button.has_focus()) else 0.0, SKIN_PORTRAIT_HOVER_SCALE if hovered else 1.0, 0.12))


func _catalog_list(parent: Control, bounds: Rect2) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.position = bounds.position
	scroll.size = bounds.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", BANNER_SPACING)
	scroll.add_child(rows)
	return rows


func _add_variant_scroll_hint(parent: Control, scroll: ScrollContainer, bounds: Rect2, preview_height: float) -> void:
	var fade_gradient := Gradient.new()
	fade_gradient.colors = PackedColorArray([Color("#10172b00"), Color("#10172b")])
	var fade_texture := GradientTexture2D.new()
	fade_texture.gradient = fade_gradient
	fade_texture.fill_to = Vector2(0.0, 0.96)
	var scrollbar := scroll.get_v_scroll_bar()
	var fade := _image(parent, fade_texture, Rect2(
		bounds.position.x, bounds.end.y - preview_height,
		bounds.size.x - scrollbar.get_combined_minimum_size().x, preview_height + 2.0))
	var hint := _label(parent, Rect2(bounds.position.x, bounds.end.y + 8, bounds.size.x, 34),
		"Cuộn để xem thêm", 19)
	hint.add_theme_color_override("font_color", Color("#d0c5ee"))
	var update_hint := func():
		var has_more := scrollbar.value + scrollbar.page < scrollbar.max_value - 1.0
		fade.visible = has_more
		hint.visible = has_more
	scrollbar.changed.connect(update_hint)
	scrollbar.value_changed.connect(func(_value: float): update_hint.call())
	update_hint.call()


func _gun_skin_art(key: String) -> Texture2D:
	return VariantArt.gun_skin_art(key)


func _show_gun_skin_preview(skin: Array) -> void:
	if is_instance_valid(_gun_skin_preview):
		return
	TouchGuide.event(self, "collection", str(skin[1]))
	var overlay := ColorRect.new()
	overlay.color = Color("#0d1026")
	overlay.size = DESIGN_SIZE
	overlay.z_index = 4
	_stage.add_child(overlay)
	_gun_skin_preview = overlay
	_add_catalog_backdrop(overlay)
	_event_back_button(overlay, Vector2(49, 55), _close_gun_skin_preview)
	var heading := _label(overlay, Rect2(85, 25, 470, 59), str(skin[0]).to_upper(), 40)
	heading.add_theme_color_override("font_color", Color("#fff3dc"))
	var guidance := _label(overlay, Rect2(40, 85, 560, 38), "Chọn skin để xem chi tiết", 21)
	guidance.add_theme_color_override("font_color", Color("#dfd0ff"))
	var is_dragon: bool = skin[1] == "dragon"
	var preview_height := 76.0
	var list_height := 3 * (VARIANT_BANNER_HEIGHT + BANNER_SPACING) + preview_height
	var bounds := Rect2(26, 138, 592, list_height)
	var action_bounds := Rect2(23, 134, 185, 63)
	var rows := _catalog_list(overlay, bounds)
	_add_variant_scroll_hint(overlay, rows.get_parent() as ScrollContainer, bounds, preview_height)
	for index in skin[2].size():
		var option: Array = skin[2][index]
		var prestige: bool = index == skin[2].size() - 1
		var rank: int = index if is_dragon else index + 1
		var rarity: Array = GUN_SKIN_TIERS[rank]
		var colors: Array = VARIANT_SLOT_COLORS[rank]
		var tint: Color = colors[0]
		var trim: Color = colors[1]
		var row := Panel.new()
		row.custom_minimum_size.y = VARIANT_BANNER_HEIGHT
		rows.add_child(row)
		var surface := _banner_surface(row, tint, trim, colors[2])

		var art: Texture2D = option[1] if is_dragon else _gun_skin_art(option[1])
		var portrait := _add_banner_portrait(row, art)
		var tier := _label(row, Rect2(24, 13, 307, 28), rarity[0], 20)
		tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tier.add_theme_color_override("font_color", trim)
		var title := _label(row, Rect2(23, 48, 308, 46), option[0], 29)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.add_theme_color_override("font_color", Color("#fff8ed"))
		var requirement := "Ghép đủ 9 mảnh"
		if prestige:
			requirement = "Đủ 4 skin nguyên tố" if is_dragon else "Đủ 3 skin đa sắc"
		elif is_dragon and index == Progress.DRAGON_STARTER_BOARD:
			requirement = "Ghép / Nhiệm vụ"
		var cost_bounds := Rect2(action_bounds.end.x + 12, action_bounds.position.y - 4, 98, action_bounds.size.y)
		var cost := _label(row, cost_bounds, requirement, 17)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cost.add_theme_color_override("font_color", trim.lerp(Color.WHITE, 0.36))
		var variant: int = PLATINUM if prestige else index
		if art:
			_add_skin_slot_button(row, surface, portrait, trim,
				_show_gun_skin_closeup.bind(art, option[0], rank, str(skin[1]), variant), "Xem chi tiết · " + option[0])
		else:
			_label(row, Rect2(336, 59, 208, 40), "Art đang chuẩn bị", 18)
		_add_gun_skin_badge(row, rarity[3], trim)
		var upgrade := _pill(action_bounds, "Nâng cấp", _open_collection.bind(skin[1], variant), 28, row)
		upgrade.set_meta("touch_guide", "upgrade")
		_style_variant_upgrade(upgrade)
		upgrade.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var status := _label(row, Rect2(24, 94, 310, 27), "", 17)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_add_variant_ownership(overlay, skin[1], variant, status, cost)


func _add_banner_portrait(row: Panel, art: Texture2D, clip_left := 326.0) -> TextureRect:
	var crop := Control.new()
	crop.name = "SkinBannerCrop"
	crop.position = Vector2(clip_left, 2)
	crop.size = Vector2(577.0 - clip_left, row.custom_minimum_size.y - 12.0)
	crop.clip_contents = true
	crop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(crop)

	var art_size := art.get_size() if art else Vector2.ONE
	var scale_to_height := ((row.custom_minimum_size.y - 4.0) / 0.70) / art_size.y
	var scale_to_width := crop.size.x / (art_size.x * SKIN_PORTRAIT_HOVER_SCALE)
	var portrait_size := art_size * minf(scale_to_height, scale_to_width)
	var centered := (crop.size - portrait_size) * 0.5
	var hover_padding_top := portrait_size.y * (SKIN_PORTRAIT_HOVER_SCALE - 1.0) * 0.5
	var position := Vector2(centered.x, maxf(centered.y, hover_padding_top))
	return _image(crop, art, Rect2(position, portrait_size), true)


func _style_variant_upgrade(button: Button) -> void:
	var normal := StyleBoxTexture.new()
	normal.texture = preload("res://scenes/event/skin_puzzle_demo/card_ui/upgrade_gold_button.png")
	normal.content_margin_top = 0
	normal.content_margin_bottom = 10
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.12, 1.12, 1.08)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color("#dbb883")
	button.add_theme_stylebox_override("pressed", pressed)
	var inactive := normal.duplicate() as StyleBoxTexture
	inactive.modulate_color = Color("#9b8970")
	button.add_theme_stylebox_override("disabled", inactive)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		button.add_theme_color_override(state, Color("#382006"))


func _add_variant_ownership(overlay: Control, collection: String, index: int, status: Label, cost: Label) -> void:
	var refresh := func() -> void:
		var has_skin := _progress.owns_variant(collection, index)
		if _progress.equipped_variant(collection) == index:
			status.text = "Đang trang bị"
		else:
			status.text = "Đã sở hữu" if has_skin else "Chưa sở hữu"
		status.add_theme_color_override("font_color", Color("#a2ffd0") if has_skin else Color("#e9dfe9"))
		cost.visible = not has_skin
	refresh.call()
	_progress.changed.connect(refresh)
	overlay.tree_exiting.connect(func(): _progress.changed.disconnect(refresh))


func _add_gun_skin_badge(row: Panel, icon: Texture2D, tint: Color) -> void:
	_halo(row, Rect2(497, 1, 82, 77), Color(tint, 0.72))
	_image(row, icon, Rect2(514, 10, 51, 53), true)


func _show_gun_skin_closeup(art: Texture2D, title: String, burst_rank := -1, collection := "", variant := -1) -> void:
	if is_instance_valid(_gun_skin_closeup):
		return
	TouchGuide.event(self, "preview", collection, variant)
	var overlay := ColorRect.new()
	overlay.color = Color("#10172c")
	overlay.size = DESIGN_SIZE
	overlay.z_index = 6
	_stage.add_child(overlay)
	_gun_skin_closeup = overlay
	_event_back_button(overlay, Vector2(49, 55), _close_gun_skin_closeup)
	_label(overlay, Rect2(86, 34, 528, 64), title.to_upper(), 33)
	_halo(overlay, Rect2(27, 174, 586, 737), Color("#696bd8"))
	var can_equip := not collection.is_empty() and _progress.owns_variant(collection, variant)
	var costume := VariantArt.spine_gun_skin(collection, variant)
	if not costume.is_empty():
		var animated := GunSkin.createForShop(int(costume["base_id"]))
		if animated:
			animated.set_costume_skin(str(costume["spine_skin"]))
			animated.position = Vector2(320, 630 if collection == "carrot" else 650)
			animated.scale = Vector2.ONE * (2.0 if collection == "carrot" else (2.8 if int(costume["base_id"]) == 30050 else 1.7))
			overlay.add_child(animated)
			animated.showOff()
	else:
		_image(overlay, art, Rect2(23, 144, 594, 746 if can_equip else 844), true)
	if can_equip:
		_add_equip_action(overlay, collection, variant)
	if burst_rank >= 0 and (PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX)):
		_build_reward()
		_reward.z_index = overlay.z_index + 1
		_reward_darkness.color = Color("#050714")
		_pill(Rect2(164, 1056 if can_equip else 1001, 312, 54), "Thử hiệu ứng nhận skin", func():
			if not _reward.visible:
				_reveal_skin(burst_rank, title, art, null, true), 21, overlay)


func _add_equip_action(overlay: Control, collection: String, variant: int) -> void:
	var notice := _label(overlay, Rect2(42, 922, 556, 40), "", 24)
	var action := _textured_button(overlay,Rect2(130,970,380,78),"",SHOP_BUY,func():
		var next := -1 if _progress.equipped_variant(collection) == variant else variant
		var costume := VariantArt.spine_gun_skin(collection, variant)
		var base_id := int(costume.get("base_id", Progress.gun_collection_item(collection)))
		var base_gun := ItemsManager.getInstance().getItemInventory(base_id) if base_id > 0 else null
		if base_id > 0 and next >= 0 and not ItemsManager.getInstance().hasItem(base_id):
			notice.text = "Cần sở hữu súng gốc để trang bị."
			return
		if not _progress.equip_variant(collection, next):
			notice.text = "Chưa lưu được trang phục. Hãy thử lại."
			return
		if base_id > 0 and next >= 0:
			ItemSet.getMine().setGunSkin(base_gun)
			InventoryNetworkHandler.getInstance().sendEquipRequest(ItemSet.getMine().getItemIds())
			if is_instance_valid(RoomScene.instance):
				RoomScene.instance.equipments(int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)), ItemSet.getMine().getItemIds())
		if (PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX)) and is_instance_valid(RoomScene.instance):
			RoomScene.instance.refresh_event_skin_art()
		TouchGuide.event(self, "equip" if next >= 0 else "unequip", collection, variant),30,SHOP_BUY_DISABLED)
	action.set_meta("touch_guide", "equip")
	var refresh := func():
		var active := _progress.equipped_variant(collection) == variant
		action.text = "GỠ TRANG BỊ" if active else "TRANG BỊ"
		action.disabled = not _progress.owns_variant(collection, variant)
		_style_equip_action(action,active)
		notice.text = "ĐANG TRANG BỊ" if active else "ĐÃ SỞ HỮU"
		notice.add_theme_color_override("font_color",Color("#aaffbd") if active else SHOP_WHITE)
	refresh.call()
	_progress.changed.connect(refresh)
	overlay.tree_exiting.connect(func(): _progress.changed.disconnect(refresh))

func _style_equip_action(button: Button, active: bool) -> void:
	var texture := SHOP_BLUE_BUTTON if active else SHOP_BUY
	for state in ["normal","hover","pressed","disabled"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBoxTexture
		style.texture = SHOP_BUY_DISABLED if state == "disabled" and not active else texture
		if state == "disabled" and active:
			style.modulate_color = Color(.55,.55,.55)
		button.add_theme_stylebox_override(state,style)
	var ink := SHOP_WHITE if active else Color("#57310a")
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
		button.add_theme_color_override(state,ink)
	button.add_theme_color_override("font_outline_color",Color("#12324e"))
	button.add_theme_constant_override("outline_size",2 if active else 0)


func _close_gun_skin_closeup() -> void:
	if is_instance_valid(_reward):
		_hide_reward()
		_reward.queue_free()
		_reward = null
		_reward_burst_rank = -1
	_gun_skin_closeup.queue_free()
	_gun_skin_closeup = null


func _close_gun_skin_preview() -> void:
	_gun_skin_preview.queue_free()
	_gun_skin_preview = null


func _build_wardrobe() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color("#10172c")
	overlay.size = DESIGN_SIZE
	overlay.z_index = 5
	_stage.add_child(overlay)
	_wardrobe = overlay
	_image(overlay,HALL,Rect2(Vector2.ZERO,DESIGN_SIZE)).self_modulate = Color("#363461")
	_event_back_button(overlay,Vector2(49,56),_close_wardrobe)
	_label(overlay,Rect2(80,24,480,65),"BỘ SƯU TẬP SKIN",36).add_theme_color_override("font_color",Color("#fff1ce"))
	for index in 2:
		var key := SealBoard.StatusBadge.new()
		key.opened = index == 0
		key.position = Vector2(151+181*index,82)
		key.scale = Vector2.ONE*.72
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(key)
		_label(overlay,Rect2(174+181*index,80,156,27),"Đã sở hữu" if index == 0 else "Chưa sở hữu",16).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_add_wardrobe_tier_tabs(overlay)
	_wardrobe_scroll = ScrollContainer.new()
	_wardrobe_scroll.position = Vector2(34,112)
	_wardrobe_scroll.size = Vector2(572,830)
	_wardrobe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_wardrobe_scroll.follow_focus = true
	overlay.add_child(_wardrobe_scroll)
	_wardrobe_sections = VBoxContainer.new()
	_wardrobe_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wardrobe_sections.add_theme_constant_override("separation",14)
	_wardrobe_scroll.add_child(_wardrobe_sections)
	overlay.hide()


func _add_wardrobe_tier_tabs(parent: Control) -> void:
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(34,968)
	tabs.add_theme_constant_override("separation",8)
	parent.add_child(tabs)
	var group := ButtonGroup.new()
	for rank in GUN_SKIN_TIERS.size():
		var rarity: Array = GUN_SKIN_TIERS[rank]
		var accent: Color = rarity[2]
		var tab := Button.new()
		tab.custom_minimum_size = Vector2(108,88)
		tab.accessibility_name = rarity[0]
		tab.tooltip_text = "Đến nhóm " + str(rarity[0])
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.toggle_mode = true
		tab.button_group = group
		tab.set_pressed_no_signal(rank == _wardrobe_tier)
		tab.add_theme_stylebox_override("normal",_panel_style(Color("#142341"),Color(accent,.40),13))
		tab.add_theme_stylebox_override("hover",_panel_style(Color("#283b60"),Color(accent,.75),13))
		var selected := _panel_style(Color("#172642").lerp(accent,.25),accent,13)
		selected.shadow_color = Color(accent,.32)
		selected.shadow_size = 5
		tab.add_theme_stylebox_override("pressed",selected)
		tab.add_theme_stylebox_override("hover_pressed",selected)
		tab.pressed.connect(_select_wardrobe_tier.bind(rank))
		tabs.add_child(tab)
		_wardrobe_tabs.append(tab)
		_image(tab,rarity[3],Rect2(32,7,44,44),true)
		_label(tab,Rect2(3,53,102,27),rarity[0],14).add_theme_color_override("font_color",accent.lightened(.14))


func _close_wardrobe() -> void:
	if wardrobe_only:
		queue_free()
	else:
		_wardrobe.hide()
	PrototypeQA.refresh_test_controls.call_deferred()


func _show_wardrobe() -> void:
	if _wardrobe_grids.is_empty():
		_populate_wardrobe()
	_wardrobe.show()
	PrototypeQA.refresh_test_controls.call_deferred()
	_select_wardrobe_tier.call_deferred(_wardrobe_tier)


func _select_wardrobe_tier(rank: int) -> void:
	_wardrobe_tier = clampi(rank,0,GUN_SKIN_TIERS.size()-1)
	for index in _wardrobe_tabs.size():
		_wardrobe_tabs[index].set_pressed_no_signal(index == _wardrobe_tier)
	if not _wardrobe_headers.is_empty():
		_wardrobe_scroll.scroll_vertical = int(_wardrobe_headers[_wardrobe_tier].position.y)


func _populate_wardrobe() -> void:
	for rank in GUN_SKIN_TIERS.size():
		var rarity: Array = GUN_SKIN_TIERS[rank]
		var tint: Color = rarity[2]
		var header := Panel.new()
		header.name = "CollectionTier%d" % rank
		header.custom_minimum_size.y = 48
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_theme_stylebox_override("panel",_panel_style(tint.darkened(.78),tint,12))
		_wardrobe_sections.add_child(header)
		_wardrobe_headers.append(header)
		_image(header,rarity[3],Rect2(12,4,40,40),true)
		var heading := _label(header,Rect2(64,2,460,44),rarity[0],26)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		heading.add_theme_color_override("font_color",tint.lightened(.18))
		var grid := GridContainer.new()
		grid.name = "CollectionTierGrid%d" % rank
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation",12)
		grid.add_theme_constant_override("v_separation",12)
		_wardrobe_sections.add_child(grid)
		_wardrobe_grids.append(grid)
		_add_wardrobe_card(grid,NAMES[rank],DRAGONS[rank],rank,"dragon",rank)
		if rank == 0:
			continue
		var index := rank-1
		for skin: Array in GUN_SKIN_SETS:
			var option: Array = skin[2][index]
			var variant: int = PLATINUM if index == skin[2].size()-1 else index
			_add_wardrobe_card(grid,option[0],_gun_skin_art(option[1]),rank,str(skin[1]),variant)
	var skin_count := 0
	for grid in _wardrobe_grids:
		skin_count += grid.get_child_count()
	print("[SkinCollection] ready: %d skins in %d tiers" % [skin_count,_wardrobe_grids.size()])


func _add_wardrobe_card(grid: GridContainer, title: String, art: Texture2D, rank: int, collection: String, variant: int) -> void:
	var tint: Color = GUN_SKIN_TIERS[rank][2]
	var card := Panel.new()
	card.name = "CollectionSkin_%s_%d" % [collection,variant]
	card.set_meta("rarity_rank",rank)
	card.custom_minimum_size = Vector2(172,240)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(card)
	var glass := _apply_slot_glass(card,rank == PLATINUM)
	var finish := glass.material.duplicate() as ShaderMaterial
	finish.set_shader_parameter("upper_tint",tint.darkened(.38))
	finish.set_shader_parameter("lower_tint",tint.darkened(.75))
	finish.set_shader_parameter("rim_tint",tint)
	glass.material = finish
	var portrait := _image(card,art,Rect2(8,8,156,156),true)
	portrait.name = "CollectionSkinArt"
	portrait.set_anchor(SIDE_RIGHT,1.0)
	portrait.offset_right = -8.0
	var caption := Panel.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_stylebox_override("panel",_panel_style(tint.darkened(.86),Color(tint,.55),10))
	card.add_child(caption)
	caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 8.0
	caption.offset_right = -8.0
	caption.offset_top = -68.0
	caption.offset_bottom = -8.0
	var name_label := _label(caption,Rect2(5,2,146,56),title,18)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.set_anchor(SIDE_RIGHT,1.0)
	name_label.offset_right = -5.0
	if art:
		_add_skin_slot_button(card,glass,portrait,tint,
			_show_gun_skin_closeup.bind(art,title,-1,collection,variant),"%s · %s" % [title,GUN_SKIN_TIERS[rank][0]])
	var badge := SealBoard.StatusBadge.new()
	badge.name = "CollectionOwnership"
	badge.position = Vector2(10,10)
	badge.size = Vector2(28,28)
	badge.scale = Vector2.ONE*1.25
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(badge)
	var refresh := func() -> void:
		badge.opened = _progress.owns_variant(collection,variant)
		var hint := "%s · %s · %s" % [title,GUN_SKIN_TIERS[rank][0],"Đã sở hữu" if badge.opened else "Chưa sở hữu"]
		card.tooltip_text = hint
		for hit: Button in card.find_children("*","Button",true,false):
			hit.tooltip_text = hint
	refresh.call()
	_progress.changed.connect(refresh)
	card.tree_exiting.connect(func(): _progress.changed.disconnect(refresh))



func _open_collection(collection: String, variant := -1, preview := false) -> void:
	if collection.is_empty() or not _root.visible:
		return
	TouchGuide.event(self, "board", collection, variant)
	var board = load("res://scenes/event/skin_puzzle_demo/card_demo.tscn").instantiate()
	board.room_progress = _progress
	board.selected_collection = collection
	board.requested_variant = variant
	board.suppress_entry_notice = preview
	board.layer = layer + 1
	board.tree_exited.connect(func():
		if not is_queued_for_deletion() and is_inside_tree():
			_root.show())
	_root.hide()
	add_child(board)


func _build_board() -> void:
	if PrototypeQA.enabled():
		_build_seal_board()
		return
	_image(_stage, HALL, Rect2(Vector2.ZERO, DESIGN_SIZE))
	var panel := Panel.new()
	panel.position = Vector2(53, 169)
	panel.size = Vector2(534, 688)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#0b345cca"), Color("#70ecffb8"), 36))
	_stage.add_child(panel)
	_image(_stage, TITLE, Rect2(94, 12, 452, 137), true)
	_add_guide_button(Rect2(558, 17, 58, 58))
	_board_name = _label(_stage, Rect2(66, 138, 508, 32), _collection_name().to_upper(), 24)
	_base_status = _label(_stage, Rect2(66, 170, 508, 26), "", 17)

	for slot in 9:
		var cell := Rect2(Vector2(84 + (slot % 3) * 158, 200 + floori(slot / 3.0) * 165), CELL_SIZE)
		var back: Texture2D = BACKS[floori(float(slot) / Progress.PIECES_PER_COLOR)]
		var plate := _image(_stage, back, cell)
		_image(plate, EMBLEM, Rect2(28, 30, 100, 87))
		_backs.append(plate)
		_fronts.append(_image(_stage, null, cell))
		var hit := Button.new()
		hit.position = cell.position
		hit.size = cell.size
		hit.flat = true
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.tooltip_text = "Ghép mảnh này"
		_stage.add_child(hit)
		_piece_buttons.append(hit)
		_piece_feedback.append(null)
		plate.pivot_offset = CELL_SIZE * 0.5
		hit.mouse_entered.connect(_hover_piece.bind(slot, true))
		hit.mouse_exited.connect(_hover_piece.bind(slot, false))
		hit.pressed.connect(_press_piece.bind(slot))

	_image(_stage, BAR_SLOT, Rect2(82, 701, 476, 36))
	_bar_clip = Control.new()
	_bar_clip.position = Vector2(87, 706)
	_bar_clip.size = Vector2(0, 26)
	_bar_clip.clip_contents = true
	_bar_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_bar_clip)
	_image(_bar_clip, BAR, Rect2(0, 0, 466, 26))
	_joined_portrait = _image(_stage, null, _puzzle_image_bounds())
	_joined_portrait.name = "JoinedPuzzlePortrait"
	_joined_portrait.hide()
	_count = _label(_stage, Rect2(246, 690, 148, 40), "", 28)

	_image(_stage, MESSAGE_SLOT, Rect2(81, 752, 478, 84))
	_message_art = _image(_stage, MESSAGE_PLATINUM, Rect2(135, 767, 370, 54), true)
	_message = _label(_stage, Rect2(89, 753, 462, 82), "", 23)
	_flow_hint = _label(_stage, Rect2(86, 755, 468, 28), "Kiếm Ngọc Trai Đen → Ghép mảnh", 17)
	_flow_hint.add_theme_color_override("font_color", Color("#ffdf91"))
	_hunt_goal = _label(_stage, Rect2(87, 782, 466, 48), "", 18)

	_next = _pill(Rect2(43, 895, 265, 69), "Săn thử 1 boss", _simulate_boss, 21)
	_boss_hint = _label(_stage, Rect2(28, 966, 295, 35), "Chỉ dùng trong demo", 16)
	_board_sources_button = _pill(Rect2(331, 895, 266, 69), "Kiếm / Đổi ngọc", _show_pearl_sources, 23)
	_collect = _image_button(_stage, CLAIM, Rect2(190, 936, 260, 106), _show_reward, "Mở phần thưởng")
	_base_button = _pill(Rect2(182, 887, 276, 64), "Mở Skin Gốc", _show_base_purchase, 23)
	_continue_button = _pill(Rect2(182, 965, 276, 62), "Tiếp tục ghép", _continue_hunting, 22)
	_purchase = ConfirmationDialog.new()
	_purchase.title = "MỞ SKIN GỐC"
	_purchase.dialog_text = "Mô phỏng sở hữu skin gốc. Không trừ tiền hoặc vật phẩm."
	_purchase.ok_button_text = "Mô phỏng mua"
	_purchase.confirmed.connect(_progress.acquire_base)
	_stage.add_child(_purchase)
	_balance = _label(_stage, Rect2(45, 1040, 550, 35), "", 20)
	_event_back_button(_stage, Vector2(43, 46), queue_free)
	var wallet := Panel.new()
	wallet.position = Vector2(367, 1082)
	wallet.size = Vector2(255, 47)
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_theme_stylebox_override("panel", _panel_style(Color("#26173a"), Color("#c4a0f3"), 14))
	_stage.add_child(wallet)
	_image(wallet, PEARL_ICON, Rect2(6, 1, 43, 45), true)
	_pearl_count = _label(wallet, Rect2(48, 0, 198, 47), "", 18)
	_pill(Rect2(18, 1082, 225, 47), "Kiếm / Đổi ngọc", _show_pearl_sources, 19)


func _build_seal_board() -> void:
	_image(_stage, HALL, Rect2(Vector2.ZERO, DESIGN_SIZE))
	var backdrop_dim := ColorRect.new()
	backdrop_dim.name = "SealBackdropDim"
	backdrop_dim.color = Color(0.02,0.04,0.08,0.40)
	backdrop_dim.size = DESIGN_SIZE
	backdrop_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(backdrop_dim)
	_image(_stage, TITLE, Rect2(94, 7, 452, 124), true)
	_event_back_button(_stage, Vector2(43, 46), queue_free)
	_add_guide_button(Rect2(558, 17, 58, 58))
	_board_name = _label(_stage, Rect2(48, 133, 544, 39), "", 28)
	_board_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_name.add_theme_color_override("font_color", Color("#e9faff"))
	var rarity := Panel.new()
	rarity.position = Vector2(228,174)
	rarity.size = Vector2(184,32)
	rarity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := _panel_style(Color("#8a287c"),Color("#ffda71"),18)
	badge.set_border_width_all(3)
	rarity.add_theme_stylebox_override("panel",badge)
	_stage.add_child(rarity)
	_seal_rank = _label(rarity,Rect2(0,0,184,32),"",22)
	var panel := Panel.new()
	panel.name = "SealFrame"
	_seal_frame = panel
	panel.position = Vector2(25,218)
	panel.size = Vector2(590,593)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := _panel_style(Color("#0c3059ed"),Color("#ffd76b"),30)
	frame.set_border_width_all(4)
	frame.shadow_color = Color("#376dbd80")
	frame.shadow_size = 8
	panel.add_theme_stylebox_override("panel",frame)
	_stage.add_child(panel)
	_seal_board = SealBoard.new()
	_seal_board.position = Vector2(25,212)
	_stage.add_child(_seal_board)
	_seal_board.selected.connect(_select_seal)
	_piece_buttons.assign(_seal_board.buttons)
	for i in 9:
		_piece_feedback.append(null)
	_seal_progress = ProgressBar.new()
	_seal_progress.position = Vector2(65,759)
	_seal_progress.size = Vector2(510,38)
	_seal_progress.max_value = 9
	_seal_progress.show_percentage = false
	_seal_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_progress.add_theme_stylebox_override("background",_panel_style(Color("#102843"),Color("#ffe4a0"),19))
	_seal_progress.add_theme_stylebox_override("fill",_panel_style(Color("#58c946"),Color("#a8f67b"),19))
	_stage.add_child(_seal_progress)
	_seal_complete_glow = ColorRect.new()
	_seal_complete_glow.name = "CompletedFragmentGlow"
	_seal_complete_glow.position = Vector2(53,747)
	_seal_complete_glow.size = Vector2(534,62)
	_seal_complete_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var completion_material := ShaderMaterial.new()
	completion_material.shader = preload("res://scenes/event/skin_puzzle_demo/completed_bar.gdshader")
	_seal_complete_glow.material = completion_material
	_seal_complete_glow.hide()
	_stage.add_child(_seal_complete_glow)
	_count = _label(_stage,Rect2(76,760,240,36),"",21)
	_seal_remaining = _label(_stage,Rect2(324,760,240,36),"",20)
	_seal_instruction = _label(_stage,Rect2(54,814,532,34),"Chạm ngọc để mở phong ấn",24)
	_seal_instruction.hide()
	_seal_action_card = Panel.new()
	_seal_action_card.name = "SealActionCard"
	_seal_action_card.position = Vector2(25,821)
	_seal_action_card.size = Vector2(590,215)
	_seal_action_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var action_style := _panel_style(Color("#12204bd8"),Color("#8d6ad6"),26)
	action_style.set_border_width_all(2)
	_seal_action_card.add_theme_stylebox_override("panel",action_style)
	_stage.add_child(_seal_action_card)
	var cost_panel := Panel.new()
	_seal_cost_panel = cost_panel
	cost_panel.position = Vector2(61,838)
	cost_panel.size = Vector2(518,55)
	cost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_panel.add_theme_stylebox_override("panel",_panel_style(Color("#25194be8"),Color("#c183f8"),24))
	_stage.add_child(cost_panel)
	_image(cost_panel,PEARL_ICON,Rect2(16,6,43,43),true)
	_seal_cost = _label(cost_panel,Rect2(63,1,200,52),"",25)
	_seal_chance = _label(cost_panel,Rect2(275,1,227,52),"",23)
	_seal_chance.add_theme_color_override("font_color",Color("#ffe07c"))
	_build_prestige_requirements()
	_seal_action = _pill(Rect2(120,925,400,78),"CHỌN NGỌC CẦN GHÉP",_seal_primary,27)
	_style_prestige_action(false)
	_collect = _image_button(_stage,CLAIM,Rect2(174,917,292,97),_show_reward,"Nhận skin")
	_base_button = _pill(Rect2(150,925,340,78),"Mở Skin Gốc",_show_base_purchase,25)
	_continue_button = _pill(Rect2(170,1003,300,44),"Tiếp tục ghép",_continue_hunting,21)
	_balance = _label(_stage,Rect2(55,1009,530,40),"",17)
	_balance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var footer := Panel.new()
	footer.name = "WalletFooter"
	footer.position = Vector2(25,1046)
	footer.size = Vector2(590,84)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var footer_style := _panel_style(Color("#0a1a38cc"),Color("#4f86b8"),26)
	footer_style.set_border_width_all(2)
	footer.add_theme_stylebox_override("panel",footer_style)
	_stage.add_child(footer)
	var wallet := Panel.new()
	wallet.position = Vector2(33,1053)
	wallet.size = Vector2(230,70)
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_theme_stylebox_override("panel",_panel_style(Color("#173e65"),Color("#83c9e9"),17))
	_stage.add_child(wallet)
	_image(wallet,PEARL_ICON,Rect2(10,12,46,46),true)
	_pearl_count = _label(wallet,Rect2(60,7,160,55),"",27)
	_board_sources_button = _textured_button(_stage,Rect2(273,1053,334,70),"KIẾM / ĐỔI NGỌC",SHOP_BLUE_BUTTON,_show_pearl_sources,23)
	_purchase = ConfirmationDialog.new()
	_purchase.title = "MỞ SKIN GỐC"
	_purchase.dialog_text = "Mô phỏng sở hữu skin gốc. Không trừ tiền hoặc vật phẩm."
	_purchase.ok_button_text = "Mô phỏng mua"
	_purchase.confirmed.connect(_progress.acquire_base)
	_stage.add_child(_purchase)
	var compatibility := Control.new()
	compatibility.name = "LegacyStateLabels"
	compatibility.hide()
	_stage.add_child(compatibility)
	_base_status = _label(compatibility,Rect2(),"",17)
	_message = _label(compatibility,Rect2(),"",17)
	_flow_hint = _label(compatibility,Rect2(),"",17)
	_hunt_goal = _label(compatibility,Rect2(),"",17)
	_boss_hint = _label(compatibility,Rect2(),"",17)
	_message_art = _image(compatibility,null,Rect2())
	_bar_clip = Control.new()
	compatibility.add_child(_bar_clip)
	_next = Button.new()
	compatibility.add_child(_next)


func _select_seal(slot: int) -> void:
	if _busy or _forge_breaking or _forge_panel.visible or _variant == PLATINUM or _progress.has_piece(_variant,slot):
		return
	_seal_selected = slot
	_seal_notice = ""
	_refresh()


func _build_prestige_requirements() -> void:
	_prestige_preview = Control.new()
	_prestige_preview.name = "PrestigeRewardPreview"
	_prestige_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_prestige_preview)
	var heading := _label(_prestige_preview,Rect2(55,231,530,36),"PHẦN THƯỞNG CUỐI BỘ SƯU TẬP",23)
	heading.add_theme_color_override("font_color",Color("#ffe07c"))
	_image(_prestige_preview,_reward_texture(PLATINUM),Rect2(140,269,360,282),true)
	_prestige_milestones = Control.new()
	_prestige_milestones.name = "PrestigeSkinMilestones"
	_prestige_milestones.position = Vector2(65,556)
	_prestige_milestones.size = Vector2(510,78)
	_prestige_milestones.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_prestige_milestones)
	var steps := _progress.board_count()+1
	var step_width := (510.0-8.0*(steps-1))/steps
	for index in steps:
		var variant := PLATINUM if index == steps-1 else index
		var step := _pill(Rect2(index*(step_width+8),0,step_width,78),"",_open_required_skin.bind(variant),18,_prestige_milestones)
		step.name = "SkinMilestone%d" % (index+1)
		_image(step,_reward_texture(variant),Rect2(5,3,step_width-10,66),true)
		var badge := SealBoard.StatusBadge.new()
		badge.position = Vector2(step_width-27,49)
		badge.size = Vector2(28,28)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		step.add_child(badge)
		_prestige_steps.append(step)
		_prestige_step_badges.append(badge)
	_prestige_requirements = Panel.new()
	_prestige_requirements.name = "PrestigeRequirements"
	_prestige_requirements.position = Vector2(36,658)
	_prestige_requirements.size = Vector2(568,250)
	_prestige_requirements.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prestige_requirements.add_theme_stylebox_override("panel",_panel_style(Color("#281738f8"),Color("#ffda71"),22))
	_stage.add_child(_prestige_requirements)
	_prestige_requirement_title = _label(_prestige_requirements,Rect2(10,8,548,38),"",27)
	_prestige_requirement_title.add_theme_color_override("font_color",Color("#ffe07c"))
	var total := _progress.board_count()
	var width := (536.0-10.0*(total-1))/total
	for index in total:
		var card := _pill(Rect2(16+index*(width+10),58,width,180),"",_open_required_skin.bind(index),18,_prestige_requirements)
		card.name = "RequiredSkin%d" % index
		card.accessibility_name = _skin_name(index)
		_image(card,_reward_texture(index),Rect2(5,5,width-10,170),true)
		_prestige_cards.append(card)


func _open_required_skin(index: int) -> void:
	if _busy or _forge_breaking:
		return
	_variant = index
	_seal_selected = -1
	_refresh()


func _refresh_prestige_layout(platinum: bool, received: bool) -> void:
	if _prestige_action_styled != platinum:
		_style_prestige_action(platinum)
	_seal_board.visible = not platinum
	_prestige_preview.visible = platinum
	_prestige_requirements.visible = platinum
	_prestige_milestones.visible = platinum
	_seal_progress.visible = not platinum
	_count.visible = not platinum
	_seal_remaining.visible = not platinum
	_seal_instruction.visible = false
	_seal_action_card.visible = not platinum
	_seal_cost_panel.visible = not platinum
	_seal_frame.size.y = 425 if platinum else 593
	_seal_progress.position.y = 602 if platinum else 759
	_count.position.y = 603 if platinum else 760
	_seal_remaining.position.y = 603 if platinum else 760
	if not platinum:
		return
	var total := _progress.board_count()
	var collected := _progress.count_claimed()
	_refresh_prestige_milestones(received,collected == total)
	_prestige_requirement_title.text = "ĐÃ MỞ KHÓA SKIN HÀNG HIỆU" if received or collected == total else "THU ĐỦ %d SKIN DƯỚI ĐỂ MỞ KHÓA" % total
	for index in total:
		var owned := _progress.is_claimed(index)
		var card := _prestige_cards[index]
		var fill := PRESTIGE_OWNED if owned else PRESTIGE_MISSING
		var edge := Color("#90e99a") if owned else Color("#ca9af2")
		if not card.has_meta("owned") or bool(card.get_meta("owned")) != owned:
			for state in ["normal","hover","pressed","disabled","focus"]:
				var style := _panel_style(fill,edge,14)
				if state in ["hover","focus"]:
					style.bg_color = fill.lightened(.15)
					style.set_border_width_all(3)
				elif state == "pressed":
					style.bg_color = fill.darkened(.15)
				card.add_theme_stylebox_override(state,style)
			card.set_meta("owned",owned)
		card.accessibility_name = "%s · %s" % [_skin_name(index),"Đã sở hữu" if owned else "Chưa sở hữu. Chạm để ghép"]
		card.tooltip_text = card.accessibility_name
		card.disabled = _busy or _forge_breaking
	_balance.text = "Chạm skin còn thiếu để vào ghép." if collected < total else ""


func _refresh_prestige_milestones(received: bool, ready: bool) -> void:
	for index in _prestige_steps.size():
		var final := index == _prestige_steps.size()-1
		var variant := PLATINUM if final else index
		var owned := received if final else _progress.is_claimed(index)
		var rank := index if selected_collection == "dragon" else index+1
		var tint: Color = GUN_SKIN_TIERS[rank][2]
		var available := final and ready and not received
		var state := 2 if owned else (1 if available else 0)
		var step := _prestige_steps[index]
		if int(step.get_meta("collection_state",-1)) != state:
			for mode in ["normal","hover","pressed","disabled","focus"]:
				var fill := PRESTIGE_OWNED if owned else tint.darkened(.78)
				var edge := Color("#90e99a") if owned else (Color("#ffe07c") if available else tint)
				var style := _panel_style(fill,edge,13)
				style.set_border_width_all(3 if available or mode in ["hover","focus"] else 2)
				if mode == "hover":
					style.bg_color = fill.lightened(.12)
				elif mode == "pressed":
					style.bg_color = fill.darkened(.15)
				step.add_theme_stylebox_override(mode,style)
			step.set_meta("collection_state",state)
		step.get_child(0).modulate = Color.WHITE if owned or available else Color(.65,.65,.75)
		_prestige_step_badges[index].opened = owned
		_prestige_step_badges[index].visible = not available
		var status := "Đã nhận" if owned else ("Đã mở khóa. Nhận thưởng bên dưới" if available else "Chưa nhận")
		step.accessibility_name = "Mốc %d · %s · %s · %s" % [index+1,GUN_SKIN_TIERS[rank][0],_skin_name(variant),status]
		step.tooltip_text = step.accessibility_name
		step.disabled = _busy or _forge_breaking


func _style_prestige_action(prestige: bool) -> void:
	_prestige_action_styled = prestige
	_seal_action.position = Vector2(108,925) if prestige else Vector2(120,912)
	_seal_action.size = Vector2(424,80) if prestige else Vector2(400,78)
	_seal_action.add_theme_font_size_override("font_size",30 if prestige else 28)
	_seal_action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style := StyleBoxTexture.new()
		style.texture = SHOP_BUY_DISABLED if state == "disabled" else SHOP_BUY
		style.set_texture_margin(SIDE_LEFT,23)
		style.set_texture_margin(SIDE_RIGHT,23)
		style.set_texture_margin(SIDE_TOP,14)
		style.set_texture_margin(SIDE_BOTTOM,14)
		style.content_margin_left = 20
		style.content_margin_right = 20
		style.content_margin_top = 4
		style.content_margin_bottom = 10
		if state == "hover":
			style.modulate_color = Color(1.12,1.12,1.08)
		elif state in ["pressed","hover_pressed"]:
			style.modulate_color = Color("#e7c386")
			style.content_margin_top = 8
			style.content_margin_bottom = 6
		_seal_action.add_theme_stylebox_override(state,style)
	var focus := _panel_style(Color.TRANSPARENT,Color("#fff1a1"),20)
	focus.set_border_width_all(3)
	_seal_action.add_theme_stylebox_override("focus",focus)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
		_seal_action.add_theme_color_override(state,Color("#57310a"))


func _seal_primary() -> void:
	if _busy or _forge_breaking:
		return
	if _progress.owns_variant(selected_collection,_variant):
		_show_gun_skin_closeup(_reward_texture(_variant),_skin_name(_variant),-1,selected_collection,_variant)
	elif _variant == PLATINUM:
		_continue_hunting()
	elif _seal_selected >= 0:
		if _progress.pearl_total() < _progress.forge_cost(_variant,_seal_selected/3):
			_show_pearl_sources()
		else:
			_forge_slot = _seal_selected
			_forge_color = _seal_selected / 3
			_begin_forge()


func _refresh_seal_board(platinum: bool, count: int, received: bool) -> void:
	if _seal_selected >= 0 and (platinum or _progress.has_piece(_variant,_seal_selected)):
		_seal_selected = -1
	var states: Array[bool] = []
	for slot in 9:
		states.append(count == 9 if platinum else _progress.has_piece(_variant,slot))
	_seal_board.set_state(_reward_texture(_variant),states,_seal_selected,_busy or _forge_breaking,platinum)
	_board_name.text = _skin_name(_variant).to_upper()
	var rank := _variant if selected_collection == "dragon" else (_variant+1 if not platinum else PLATINUM)
	_seal_rank.text = GUN_SKIN_TIERS[rank][0]
	_count.text = "BỘ SƯU TẬP %d/%d" % [_progress.count_claimed(),_progress.board_count()] if platinum else "ĐÃ GHÉP %d/9" % count
	_seal_remaining.text = "CÒN %d SKIN" % (_progress.board_count()-_progress.count_claimed()) if platinum else "CÒN %d MẢNH" % (9-count)
	_seal_progress.max_value = _progress.board_count() if platinum else 9
	_seal_progress.value = _progress.count_claimed() if platinum else count
	_seal_complete_glow.visible = not platinum and count == 9
	_seal_action.visible = not _collect.visible and not _base_button.visible
	_seal_action.disabled = _busy or _forge_breaking
	_board_sources_button.show()
	_pearl_count.text = StrUtils.formatNumber(_progress.pearl_total())
	_balance.text = _seal_notice if not _seal_notice.is_empty() else ("" if _has_base() else "Cần súng gốc để nhận và trang bị. Mảnh đã ghép vẫn được giữ.")
	_balance.visible = not _continue_button.visible
	if received:
		_seal_action.text = "XEM / TRANG BỊ"
		_seal_cost.text = "ĐÃ NHẬN SKIN"
		_seal_chance.text = "HOÀN THÀNH"
	elif platinum:
		_seal_action.text = "GHÉP SKIN CÒN THIẾU"
		_seal_cost.text = "%d / %d SKIN" % [_progress.count_claimed(),_progress.board_count()]
		_seal_chance.text = "MỞ HÀNG HIỆU"
	elif _seal_selected < 0:
		_seal_action.text = "CHỌN NGỌC CẦN GHÉP"
		_seal_action.disabled = true
		_seal_cost.text = "CHỌN MỘT NGỌC"
		_seal_chance.text = "ĐỂ XEM GIÁ"
	else:
		var color := _seal_selected / 3
		var price := _progress.forge_cost(_variant,color)
		_seal_cost.text = "%d NGỌC" % price
		_seal_chance.text = "Thành công %d%%" % _progress.forge_chance(_variant,color)
		_seal_action.text = "GHÉP MẢNH" if _progress.pearl_total() >= price else "KIẾM THÊM NGỌC"
	if _busy or _forge_breaking:
		_seal_action.text = "ĐANG GHÉP..."
		_balance.hide()
	_refresh_prestige_layout(platinum,received)



func _build_pearl_sources() -> void:
	var dim := ColorRect.new()
	dim.name = "PearlShop"
	dim.color = Color("#080e24c7")
	dim.size = DESIGN_SIZE
	dim.z_index = 26
	_stage.add_child(dim)
	_pearl_sources = dim

	var panel := _shop_frame(dim, PEARL_SHOP_FRAME, Rect2(40, 164, 560, 808), Vector2i(193, 206))
	panel.set_patch_margin(SIDE_BOTTOM, 245)
	_shop_label(panel, Rect2(54, 49, 452, 52), "NGỌC TRAI ĐEN", 39)
	_textured_button(panel, Rect2(492, 8, 62, 64), "", SHOP_CLOSE, dim.hide, 22).tooltip_text = "Đóng"
	_image(panel, PEARL_ICON, Rect2(177, 79, 206, 206), true)
	_pearl_week_label = _shop_label(panel, Rect2(36, 234, 488, 30), "", 23)
	var price_details := "%d viên đầu: %s · Sau đó: %s vàng/viên" % [
		Progress.PEARL_DISCOUNT_LIMIT, StrUtils.formatNumber(Progress.PEARL_DISCOUNT_PRICE),
		StrUtils.formatNumber(Progress.PEARL_STANDARD_PRICE)]
	_shop_label(panel, Rect2(36, 266, 488, 23), price_details, 18)

	_image(panel, SHOP_FIELD, Rect2(91, 294, 378, 48))
	_image(panel, EXCHANGE_GOLD_ICON, Rect2(105, 300, 37, 37), true)
	_pearl_gold_balance = _shop_label(panel, Rect2(148, 296, 309, 44), "", 21, SHOP_WHITE)

	_pearl_minus = _textured_button(panel, Rect2(89, 361, 60, 62), "", SHOP_MINUS, _change_pearl_quantity.bind(-1), 22, SHOP_MINUS_DISABLED)
	_pearl_minus.tooltip_text = "Giảm số ngọc"
	_pearl_plus = _textured_button(panel, Rect2(411, 361, 60, 62), "", SHOP_PLUS, _change_pearl_quantity.bind(1), 22, SHOP_PLUS_DISABLED)
	_pearl_plus.tooltip_text = "Tăng số ngọc"
	_build_pearl_quantity_input(panel)

	_image(panel, EXCHANGE_GOLD_ICON, Rect2(108, 435, 35, 35), true)
	_pearl_total_label = _shop_label(panel, Rect2(151, 429, 303, 44), "", 23)
	_pearl_buy_button = _textured_button(panel, Rect2(108, 480, 344, 69), "Đổi vàng", SHOP_BUY, _confirm_pearl_exchange, 29, SHOP_BUY_DISABLED)
	_pearl_purchase_status = _shop_label(panel, Rect2(45, 549, 470, 22), "", 16, Color("#43526a"))

	_shop_label(panel, Rect2(50, 584, 460, 36), "KIẾM NGỌC KHI CHƠI", 25, SHOP_WHITE)
	_shop_label(panel, Rect2(43, 620, 474, 27), "Hoàn thành bộ nhiệm vụ ngày · +1 viên", 18, SHOP_WHITE)
	_shop_label(panel, Rect2(43, 642, 474, 24), "Từ lần Làm mới thứ %d · +2 viên mỗi bộ" % QuestModule.DAILY_PEARL_BONUS_REFRESH, 18, SHOP_WHITE)
	_shop_label(panel, Rect2(43, 663, 474, 24), "Nhiệm vụ sự kiện và mốc săn boss · +1 viên", 18, SHOP_WHITE)
	_shop_label(panel, Rect2(43, 684, 474, 24), "Hạ boss dễ / khó / trâu · +1 / 2 / 3 viên", 18, SHOP_WHITE)
	var daily := _textured_button(panel, Rect2(54, 710, 218, 57), "Nhiệm vụ ngày", SHOP_BLUE_BUTTON, _go_to_daily, 19)
	daily.add_theme_constant_override("icon_max_width", 32)
	daily.icon = SHOP_DAILY_ICON
	var hunt := _textured_button(panel, Rect2(288, 710, 218, 57), "Săn boss", SHOP_BLUE_BUTTON, _go_to_hunt, 19)
	hunt.set_meta("touch_guide", "hunt")
	hunt.add_theme_constant_override("icon_max_width", 32)
	hunt.icon = SHOP_BOSS_ICON
	_sources_hint = _shop_label(panel, Rect2(40, 765, 480, 24), "", 14, SHOP_WHITE)
	if PrototypeQA.enabled():
		var resources := _textured_button(dim,Rect2(170,1000,300,76),"TÀI NGUYÊN TEST",SHOP_BLUE_BUTTON,PrototypeQA.open_resources,23)
		resources.set_meta("qa_resources",true)
	_build_pearl_exchange_confirmation()
	_pearl_quantity_input.text = str(_pearl_quantity)
	dim.hide()


func _build_pearl_quantity_input(panel: Control) -> void:
	_shop_label(panel, Rect2(157, 341, 246, 21), "Nhập số ngọc", 15)
	_image(panel, SHOP_FIELD, Rect2(157, 361, 246, 62))
	_pearl_quantity_input = LineEdit.new()
	_pearl_quantity_input.name = "PearlQuantity"
	_pearl_quantity_input.position = Vector2(157, 361)
	_pearl_quantity_input.size = Vector2(246, 62)
	_pearl_quantity_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pearl_quantity_input.virtual_keyboard_enabled = true
	_pearl_quantity_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_pearl_quantity_input.select_all_on_focus = true
	_pearl_quantity_input.placeholder_text = "Số ngọc"
	_pearl_quantity_input.tooltip_text = "Nhập số Ngọc Trai Đen muốn đổi"
	_pearl_quantity_input.add_theme_font_override("font", FONT)
	_pearl_quantity_input.add_theme_font_size_override("font_size", 31)
	_pearl_quantity_input.add_theme_color_override("font_color", SHOP_WHITE)
	_pearl_quantity_input.add_theme_color_override("font_placeholder_color", SHOP_WHITE)
	_pearl_quantity_input.add_theme_color_override("caret_color", SHOP_WHITE)
	_pearl_quantity_input.add_theme_color_override("selection_color", Color("#145581"))
	_pearl_quantity_input.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var focus := _panel_style(Color.TRANSPARENT, Color("#fff4a0"), 14)
	focus.content_margin_left = 10.0
	focus.content_margin_right = 10.0
	_pearl_quantity_input.add_theme_stylebox_override("focus", focus)
	_pearl_quantity_input.text_changed.connect(_on_pearl_quantity_changed)
	_pearl_quantity_input.text_submitted.connect(func(_value): _pearl_quantity_input.release_focus())
	panel.add_child(_pearl_quantity_input)


func _build_pearl_exchange_confirmation() -> void:
	var dim := ColorRect.new()
	dim.name = "PearlExchangeConfirm"
	dim.color = Color("#060c25bc")
	dim.size = DESIGN_SIZE
	dim.z_index = 27
	_stage.add_child(dim)
	_pearl_purchase = dim

	var panel := _shop_frame(dim, SHOP_CONFIRM_FRAME, Rect2(64, 368, 512, 400), Vector2i(130, 130))
	var close := _textured_button(panel, Rect2(449, 4, 60, 62), "", SHOP_CLOSE, _cancel_pearl_exchange, 22)
	close.tooltip_text = "Đóng"
	_shop_label(panel, Rect2(36, 40, 440, 46), "XÁC NHẬN ĐỔI NGỌC", 31)
	_image(panel, EXCHANGE_GOLD_ICON, Rect2(104, 108, 88, 88), true)
	_shop_label(panel, Rect2(213, 121, 86, 60), "→", 42)
	_image(panel, PEARL_ICON, Rect2(320, 101, 100, 100), true)
	_pearl_confirm_price = _shop_label(panel, Rect2(42, 208, 212, 42), "", 23)
	_pearl_confirm_amount = _shop_label(panel, Rect2(267, 208, 204, 42), "", 23)
	_pearl_confirm_cancel = _textured_button(panel, Rect2(55, 287, 181, 62), "Hủy", SHOP_BLUE_BUTTON, _cancel_pearl_exchange, 23)
	var confirm := _textured_button(panel, Rect2(257, 287, 200, 62), "Đổi vàng", SHOP_BUY, _buy_pearls, 24)
	var buttons: Array[Button] = [_pearl_confirm_cancel, confirm, close]
	for i in buttons.size():
		var button := buttons[i]
		button.focus_previous = button.get_path_to(buttons[posmod(i - 1, buttons.size())])
		button.focus_next = button.get_path_to(buttons[(i + 1) % buttons.size()])
	dim.hide()


func _shop_frame(parent: Control, texture: Texture2D, bounds: Rect2, margins: Vector2i) -> NinePatchRect:
	var frame := NinePatchRect.new()
	frame.texture = texture
	frame.position = bounds.position
	frame.size = bounds.size
	frame.set_patch_margin(SIDE_LEFT, margins.x)
	frame.set_patch_margin(SIDE_RIGHT, margins.x)
	frame.set_patch_margin(SIDE_TOP, margins.y)
	frame.set_patch_margin(SIDE_BOTTOM, margins.y)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	return frame


func _shop_label(parent: Control, bounds: Rect2, value: String, font_size: int, ink := SHOP_INK) -> Label:
	var label := _label(parent, bounds, value, font_size)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_constant_override("outline_size", 3 if ink == SHOP_WHITE else 0)
	return label


func _textured_button(parent: Control, bounds: Rect2, title: String, texture: Texture2D, action: Callable, font_size: int, disabled_art: Texture2D = null) -> Button:
	var button := Button.new()
	button.text = title
	button.position = bounds.position
	button.size = bounds.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", font_size)
	var text_color := Color("#57310a") if texture == SHOP_BUY else SHOP_WHITE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxTexture.new()
		style.texture = disabled_art if state == "disabled" and disabled_art else texture
		if texture == SHOP_BUY or texture == SHOP_BLUE_BUTTON:
			style.set_texture_margin(SIDE_LEFT, 23)
			style.set_texture_margin(SIDE_RIGHT, 23)
			style.set_content_margin(SIDE_LEFT, 13)
			style.set_content_margin(SIDE_RIGHT, 13)
		if state == "hover":
			style.modulate_color = Color(1.12, 1.12, 1.12)
		elif state == "pressed":
			style.modulate_color = Color("#d6d6d6")
		button.add_theme_stylebox_override(state, style)
		var color_key := "font_color" if state == "normal" else "font_%s_color" % state
		button.add_theme_color_override(color_key, text_color)
	button.add_theme_color_override("font_focus_color", text_color)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _show_pearl_sources() -> void:
	if not _busy and (PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX)):
		_refresh_pearl_sources()
		var room := ScreenMgr.getCurrScreen() as RoomScene
		_sources_hint.text = str(room._skinPuzzleIcon.call("hunt_rate_text")) if room and is_instance_valid(room._skinPuzzleIcon) else ""
		_pearl_sources.show()


func _leave_collection_flow() -> void:
	var parent := get_parent()
	if parent and parent.name == "SkinPuzzleCatalog":
		parent.queue_free()
	else:
		queue_free()


func _go_to_daily() -> void:
	_leave_collection_flow()
	QuestModule.getInstance().showQuestLayer()


func _go_to_hunt() -> void:
	_leave_collection_flow()
	if not ScreenMgr.getCurrScreen() is RoomScene:
		RoomModule.getInstance().checkGoToFreemode()


func _game_gold() -> int:
	var room := ScreenMgr.getCurrScreen() as RoomScene
	if is_instance_valid(room) and is_instance_valid(room.myGun):
		return maxi(0, int(room.myGun.goldBk))
	return maxi(0, int(LobbyModule.getInstance().getMyUserInfo().get("gold", 0)))


func _refresh_gold_hud() -> void:
	var screen := ScreenMgr.getCurrScreen()
	if screen is LobbyLayer:
		screen.effectUpdateGold(_game_gold(), 0.0)
	elif screen is RoomScene and is_instance_valid(screen.myGun):
		screen.myGun.updateGoldText(float(screen.myGun.userInfo.get("gold", 0.0)))
	var shop := ShopModule.getInstance().getShopLayer()
	if is_instance_valid(shop):
		shop.setUserGold(_game_gold())


func _refresh_pearl_sources() -> void:
	var week := Progress.pearl_exchange_week(TimeUtil.now())
	var used := _progress.pearls_exchanged_in_week(week)
	var remaining := Progress.PEARL_WEEK_LIMIT - used
	var balance := _progress.exchange_gold_available(_game_gold())
	var cost := _progress.pearl_exchange_cost(_pearl_quantity, week)
	var next_cost := _progress.pearl_exchange_cost(_pearl_quantity + 1, week)
	_pearl_week_label.text = "Đổi vàng · Đã đổi %d/%d viên tuần này" % [used, Progress.PEARL_WEEK_LIMIT]
	_pearl_gold_balance.text = "Vàng có thể đổi · %s" % StrUtils.formatNumber(balance)
	_pearl_total_label.text = "Tổng trả · %s vàng" % StrUtils.formatNumber(cost) if cost >= 0 else "Tổng trả · —"
	_pearl_minus.disabled = _pearl_quantity <= 1 or remaining == 0
	_pearl_plus.disabled = next_cost < 0 or next_cost > balance
	_pearl_buy_button.disabled = cost < 0 or balance < cost
	var status := "Làm mới hạn mức lúc 0h thứ Hai (giờ Việt Nam)"
	if remaining == 0:
		status = "Đã hết lượt đổi · Mở lại 0h thứ Hai (giờ Việt Nam)"
	elif _pearl_quantity > remaining:
		status = "Tuần này chỉ còn đổi được %d viên." % remaining
	elif _pearl_quantity <= 0:
		status = "Nhập số lượng từ 1 viên."
	elif balance < cost:
		status = "Thiếu %s vàng" % StrUtils.formatNumber(cost - balance)
	_pearl_purchase_status.text = status
	_pearl_purchase_status.add_theme_color_override("font_color", Color("#9a361b") if _pearl_buy_button.disabled else Color("#43526a"))
	_pearl_buy_button.tooltip_text = status if _pearl_buy_button.disabled else ""


func _on_pearl_quantity_changed(value: String) -> void:
	var digits := ""
	var digits_before_caret := 0
	var caret := _pearl_quantity_input.caret_column
	for index in value.length():
		var code := value.unicode_at(index)
		if code >= 48 and code <= 57:
			digits += value[index]
			if index < caret:
				digits_before_caret += 1
	if digits != value:
		_pearl_quantity_input.text = digits
		_pearl_quantity_input.caret_column = digits_before_caret

	var significant_digits := digits.lstrip("0")
	_pearl_quantity = significant_digits.to_int() if significant_digits.length() <= 3 else Progress.PEARL_WEEK_LIMIT + 1
	_refresh_pearl_sources()


func _change_pearl_quantity(delta: int) -> void:
	if _pearl_purchase.visible:
		return
	var week := Progress.pearl_exchange_week(TimeUtil.now())
	var remaining := Progress.PEARL_WEEK_LIMIT - _progress.pearls_exchanged_in_week(week)
	if remaining <= 0:
		return
	_pearl_quantity = clampi(_pearl_quantity + delta, 1, remaining)
	_pearl_quantity_input.text = str(_pearl_quantity)
	_refresh_pearl_sources()


func _confirm_pearl_exchange() -> void:
	if not _pearl_sources.visible or _pearl_purchase.visible:
		return
	_on_pearl_quantity_changed(_pearl_quantity_input.text)
	var week := Progress.pearl_exchange_week(TimeUtil.now())
	var cost := _progress.pearl_exchange_cost(_pearl_quantity, week)
	if cost <= 0 or cost > _progress.exchange_gold_available(_game_gold()):
		return
	_pending_pearl_quantity = _pearl_quantity
	_pending_pearl_cost = cost
	_pending_pearl_week = week
	_pearl_confirm_price.text = "%s vàng" % StrUtils.formatNumber(cost)
	_pearl_confirm_amount.text = "%s viên" % StrUtils.formatNumber(_pending_pearl_quantity)
	_pearl_purchase.show()
	_pearl_confirm_cancel.grab_focus()


func _cancel_pearl_exchange() -> void:
	_pending_pearl_quantity = 0
	_pearl_purchase.hide()
	_pearl_buy_button.grab_focus()


func _buy_pearls() -> void:
	if not _pearl_purchase.visible or _pending_pearl_quantity <= 0:
		return
	var amount := _pending_pearl_quantity
	var cost := _pending_pearl_cost
	_pearl_purchase.hide()
	_pending_pearl_quantity = 0
	var before := _progress.pearl_total()
	if not _progress.buy_pearls_with_gold(_game_gold(), cost, amount, _pending_pearl_week):
		_refresh_pearl_sources()
		if not _pearl_buy_button.disabled:
			_pearl_purchase_status.text = "Vui lòng kiểm tra lại giá và xác nhận."
		_pearl_purchase_status.add_theme_color_override("font_color", Color("#9a361b"))
		return
	_refresh_gold_hud()
	_pearl_sources.hide()
	_pearl_quantity = 1
	_pearl_quantity_input.text = "1"
	if _forge_panel.visible:
		_forge_result.text = "Đã đổi %s vàng lấy %d ngọc." % [StrUtils.formatNumber(cost), amount]
	_play_pearl_exchange(before, amount)


func _play_pearl_exchange(before: int, amount: int) -> void:
	_busy = true
	_refresh()
	_update_exchange_count(before)
	var effect := Control.new()
	effect.name = "PearlExchangeBurst"
	effect.size = DESIGN_SIZE
	effect.mouse_filter = Control.MOUSE_FILTER_STOP
	effect.z_index = 28
	_stage.add_child(effect)
	_exchange_effect = effect
	var received := _label(effect, Rect2(70, 342, 500, 60), "+%d Ngọc Trai Đen" % amount, 30)
	received.add_theme_color_override("font_color", Color("#ffe39a"))
	var wallet := _forge_wallet if _forge_panel.visible else _pearl_count
	var to_stage := _stage.get_global_transform_with_canvas().affine_inverse()
	var target := to_stage * (wallet.get_global_transform_with_canvas() * (wallet.size * 0.5))
	var origin := DESIGN_SIZE * Vector2(0.5, 0.46)
	var count := clampi(amount * 2, 14, 32)
	var stagger := 0.032
	var gather_time := 0.34
	var flight_time := 0.58
	var first_landing := gather_time + flight_time
	var last_landing := float(count - 1) * stagger + first_landing

	var center_glow := _halo(effect, Rect2(origin - Vector2.ONE * 170, Vector2.ONE * 340), Color("#ffbf46"))
	center_glow.modulate.a = 0.0
	var target_glow := _halo(effect, Rect2(target - Vector2(120, 55), Vector2(240, 110)), Color("#b76dff"))
	target_glow.modulate.a = 0.0
	var glow := create_tween().bind_node(effect).set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	glow.tween_property(center_glow, "modulate:a", 0.65, 0.26).set_delay(gather_time * 0.50)
	glow.tween_property(target_glow, "modulate:a", 0.78, 0.18).set_delay(first_landing - 0.16)
	glow.chain().tween_property(center_glow, "modulate:a", 0.0, 0.42)
	glow.parallel().tween_property(target_glow, "modulate:a", 0.0, 0.24).set_delay(last_landing - first_landing)

	for index in count:
		var angle := float(index) * 2.39996
		var direction := Vector2.from_angle(angle)
		var start := origin + direction * Vector2(410, 650)
		var center := origin + direction.rotated(0.8) * (23.0 + 10.0 * (index % 4))
		var bend_in := origin + direction.rotated(-0.53) * Vector2(210, 230)
		var bend_out := center.lerp(target, 0.45) + Vector2(direction.x * 130.0, -50.0)

		var particle := Control.new()
		particle.name = "ExchangeParticle"
		particle.position = start
		particle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		effect.add_child(particle)
		var gold := _image(particle, EXCHANGE_GOLD_ICON, Rect2(-29, -29, 58, 58), true)
		gold.name = "Gold"
		gold.pivot_offset = gold.size * 0.5
		var pearl := _image(particle, PEARL_ICON, Rect2(-52, -52, 104, 104), true)
		pearl.name = "Pearl"
		pearl.modulate.a = 0.0
		particle.hide()

		var tween := create_tween().bind_node(particle).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_interval(float(index) * stagger)
		tween.tween_callback(particle.show)
		tween.tween_method(func(weight: float):
			particle.position = start.bezier_interpolate(bend_in, bend_in, center, weight)
			gold.rotation = weight * direction.x * 0.75, 0.0, 1.0, gather_time)
		tween.tween_method(func(weight: float):
			particle.position = center.bezier_interpolate(bend_out, bend_out, target, weight)
			var morph := smoothstep(0.72, 0.88, weight)
			gold.scale.x = lerpf(1.0, 0.20, morph)
			gold.modulate.a = 1.0 - morph
			pearl.modulate.a = morph
			particle.scale = Vector2.ONE * lerpf(1.0, 0.28, smoothstep(0.87, 1.0, weight)), 0.0, 1.0, flight_time)
		tween.tween_callback(func():
			_update_exchange_count(before + roundi(float(amount * (index + 1)) / float(count)))
			particle.queue_free())

	var finish := create_tween().bind_node(effect)
	finish.tween_interval(last_landing + 0.22)
	finish.tween_callback(func():
		effect.queue_free()
		_exchange_effect = null
		_busy = false
		_refresh())


func _update_exchange_count(amount: int) -> void:
	_pearl_count.text = "Ngọc Trai Đen · %d" % amount
	_forge_wallet.text = "Đang có %d ngọc" % amount


func _build_intro(parent: Control, dismiss: Callable) -> void:
	_intro = Control.new()
	_intro.size = DESIGN_SIZE
	_intro.pivot_offset = _intro.size * 0.5
	_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_intro)

	_image(_intro, TITLE, Rect2(91, 15, 458, 123), true)
	var heading := _label(_intro, Rect2(42, 134, 556, 35), "CÁCH NÂNG CẤP SKIN", 26)
	heading.add_theme_color_override("font_color", Color("#d4f4ff"))

	_halo(_intro, Rect2(40, 172, 270, 147), Color("#3075ad99"))
	_halo(_intro, Rect2(314, 289, 300, 195), Color("#643fca99"))
	_halo(_intro, Rect2(20, 539, 288, 162), Color("#168fc499"))
	_halo(_intro, Rect2(244, 699, 394, 226), Color("#ffac5e9c"))
	_guide_arrow(Vector2(317, 240), 1.0)
	_guide_arrow(Vector2(311, 482), -1.0)
	_guide_arrow(Vector2(310, 659), 1.0)

	_image(_intro, FOX_BOSS_ICON, Rect2(88, 172, 142, 130), true)
	_image(_intro, SHOP_DAILY_ICON, Rect2(65, 234, 71, 62), true)
	_image(_intro, PEARL_ICON, Rect2(175, 207, 108, 105), true)
	_guide_caption(Rect2(17, 302, 313, 34), "Kiếm Ngọc Trai Đen", "Săn boss hoặc hoàn thành\nbộ nhiệm vụ ngày")

	_add_guide_puzzle(Vector2(382, 296))
	_guide_caption(Rect2(310, 473, 320, 35), "Chạm ô để ghép mảnh", "Dùng Ngọc Trai Đen")

	var multicolor_art: Texture2D = DRAGONS[0]
	var prestige_art: Texture2D = DRAGONS[PLATINUM]
	if catalog_only:
		var examples: Array = GUN_SKIN_SETS[0][2]
		multicolor_art = _gun_skin_art(examples[0][1])
		prestige_art = _gun_skin_art(examples[-1][1])
	elif not intro_only:
		multicolor_art = _reward_texture(0)
		prestige_art = _reward_texture(PLATINUM)

	var multicolor := _image(_intro, multicolor_art, Rect2(53, 524, 235, 151), true)
	var prestige := _image(_intro, prestige_art, Rect2(279, 700, 337.2, 208.8), true)
	prestige.name = "PrestigeGuideArt"
	if not intro_only and not catalog_only:
		multicolor.material = _variant_palette(0)
		prestige.material = _variant_palette(PLATINUM)
	_guide_caption(Rect2(17, 677, 308, 36), "Nhận skin đa sắc", "Đủ 9 mảnh và sở hữu skin gốc")
	_guide_caption(Rect2(274, 911, 347, 43), "Mở skin Hàng Hiệu", "Thu đủ bộ skin đa sắc", Color("#ffe08c"), 34)

	var understood := _pill(Rect2(162, 1020, 316, 70), "Đã hiểu", dismiss, 28, _intro)
	understood.add_theme_stylebox_override("normal", _panel_style(Color("#78d649"), Color("#b0ff7a"), 14))
	understood.add_theme_stylebox_override("hover", _panel_style(Color("#99ed60"), Color("#d1ffa6"), 14))
	understood.add_theme_stylebox_override("pressed", _panel_style(Color("#59bb36"), Color("#a4eb78"), 14))
	var focus := _panel_style(Color.TRANSPARENT, Color("#ceff9d"), 16)
	focus.set_expand_margin_all(3)
	understood.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		understood.add_theme_color_override(state, Color("#162d0b"))
	if PrototypeQA.enabled() and not intro_only:
		_pill(Rect2(190, 1097, 260, 32), "Hướng dẫn chạm", TouchGuide.restart.bind(self), 18, _intro)
	understood.grab_focus()
	_intro.modulate.a = 0.0
	_intro.scale = Vector2.ONE * 0.94
	var tween := create_tween().bind_node(_intro).set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_intro, "modulate:a", 1.0, 0.24)
	tween.tween_property(_intro, "scale", Vector2.ONE, 0.30)


func _guide_caption(bounds: Rect2, title: String, detail: String, accent := Color("#f0fcff"), title_size := 28) -> void:
	var heading := _label(_intro, bounds, title, title_size)
	heading.add_theme_color_override("font_color", accent)
	var detail_height := 49.0 if detail.contains("\n") else 28.0
	var subtitle := _label(_intro, Rect2(bounds.position.x, bounds.end.y, bounds.size.x, detail_height), detail, 20)
	subtitle.add_theme_color_override("font_color", Color("#cad9ee"))


func _add_guide_puzzle(origin: Vector2) -> void:
	var board := Panel.new()
	board.position = origin
	board.size = Vector2(146, 143)
	board.scale = Vector2.ONE * 1.2
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := _panel_style(Color("#15234a"), Color("#8bd9ff"), 15)
	frame.shadow_size = 6
	frame.shadow_color = Color("#6213c990")
	board.add_theme_stylebox_override("panel", frame)
	_intro.add_child(board)
	for slot in 9:
		var row := floori(slot / 3.0)
		var position := Vector2(9 + 43 * (slot % 3), 8 + 42 * row)
		var card := _image(board, BACKS[row], Rect2(position, Vector2(41, 41)))
		_image(card, EMBLEM, Rect2(7, 6, 27, 26), true)
	var target := Panel.new()
	target.position = Vector2(51, 49)
	target.size = Vector2(43, 43)
	target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var highlight := _panel_style(Color.TRANSPARENT, Color("#fff387"), 8)
	highlight.shadow_color = Color("#ffca5ebb")
	highlight.shadow_size = 4
	target.add_theme_stylebox_override("panel", highlight)
	board.add_child(target)


func _guide_arrow(origin: Vector2, direction: float) -> void:
	var arrow := Polygon2D.new()
	arrow.position = origin
	arrow.scale.x = direction
	arrow.polygon = PackedVector2Array([
		Vector2(0, -6), Vector2(14, -6), Vector2(28, -2), Vector2(41, 5), Vector2(50, 14),
		Vector2(55, 4), Vector2(61, 35), Vector2(30, 32), Vector2(40, 23),
		Vector2(34, 16), Vector2(24, 10), Vector2(13, 6), Vector2(0, 6),
	])
	arrow.color = Color("#ffc44b")
	arrow.antialiased = true
	_intro.add_child(arrow)

	var outline := Line2D.new()
	outline.points = arrow.polygon
	outline.closed = true
	outline.width = 4.0
	outline.default_color = Color("#fff0c2")
	outline.antialiased = true
	arrow.add_child(outline)



func _halo(parent: Control, bounds: Rect2, tint: Color) -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	var halo := _image(parent, texture, bounds)
	halo.self_modulate = tint
	halo.pivot_offset = halo.size * 0.5
	return halo


func _fit_entry_backdrop() -> void:
	if not is_instance_valid(_entry_backdrop) or _stage.scale.x <= 0.0:
		return
	_entry_backdrop.position = -_stage.position / _stage.scale
	_entry_backdrop.size = _root.size / _stage.scale


func _show_entry_if_needed() -> void:
	var recent := _progress.unseen_pearls()
	var ready_to_forge := false
	if _variant != PLATINUM and not _progress.is_complete(_variant):
		ready_to_forge = _first_affordable_color() >= 0
	if recent == 0 and (not ready_to_forge or _progress.has_seen_ready_notice()):
		return
	_entry_pearls = recent
	_entry_ready = ready_to_forge

	var dim := ColorRect.new()
	dim.color = Color("#080511")
	dim.size = DESIGN_SIZE
	dim.z_index = 30
	_stage.add_child(dim)
	_entry = dim
	_entry_backdrop = _image(dim, ENTRY_BACKGROUND, Rect2(Vector2.ZERO, DESIGN_SIZE))
	_entry_backdrop.self_modulate = Color(0.70, 0.70, 0.80)
	_fit_entry_backdrop()
	var halo := _halo(dim, Rect2(32, 150, 576, 576), Color("#b26eff"))
	var pearl := _image(dim, PEARL_ICON, Rect2(134, 247, 372, 372), true)
	pearl.pivot_offset = pearl.size * 0.5
	var title := "Vừa nhận +%d Ngọc Trai Đen" % recent if recent > 0 else "Đủ Ngọc Trai Đen để ghép"
	var headline := _label(dim, Rect2(30, 590, 580, 104), title.to_upper(), 42)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var summary := RichTextLabel.new()
	summary.position = Vector2(34, 699)
	summary.size = Vector2(572, 78)
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.bbcode_enabled = true
	summary.scroll_active = false
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	summary.add_theme_font_override("normal_font", FONT)
	summary.add_theme_font_size_override("normal_font_size", 30)
	summary.add_theme_color_override("default_color", Color("#e8fcff"))
	summary.add_theme_color_override("font_outline_color", Color("#092743"))
	summary.add_theme_constant_override("outline_size", 5)
	summary.text = "Đang sở hữu [color=#ffda64]%d[/color] viên" % _progress.pearl_total()
	if ready_to_forge and recent > 0:
		summary.append_text(" · Đủ để ghép mảnh")
	dim.add_child(summary)
	var proceed := _pill(Rect2(120, 810, 400, 84), "Vào bàn ghép", _close_entry, 31, dim)
	proceed.set_meta("touch_guide", "entry")
	var texture_size := ENTRY_BUTTON.get_size()
	var states := {"normal": Color.WHITE, "hover": Color(1.13, 1.08, 1.16), "pressed": Color(0.83, 0.73, 0.91), "disabled": Color(0.64, 0.57, 0.72)}
	for state in states:
		var style := StyleBoxTexture.new()
		style.texture = ENTRY_BUTTON
		style.region_rect = Rect2(texture_size * Vector2(0.02, 0.14), texture_size * Vector2(0.96, 0.71))
		style.modulate_color = states[state]
		proceed.add_theme_stylebox_override(state, style)
	proceed.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	proceed.add_theme_color_override("font_outline_color", Color("#48116a"))
	proceed.add_theme_constant_override("outline_size", 7)
	proceed.disabled = true
	_event_back_button(dim, Vector2(58, 53), _close_entry.bind(true))
	_pill(Rect2(177, 918, 286, 59), "Hướng dẫn", _show_entry_guide, 25, dim)
	halo.modulate.a = 0.15
	halo.scale = Vector2.ONE * 0.58
	pearl.scale = Vector2.ONE * 0.50
	var tween := create_tween().bind_node(dim).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(halo, "modulate:a", 0.55, 0.54)
	tween.tween_property(halo, "scale", Vector2.ONE, 0.56)
	tween.tween_property(pearl, "scale", Vector2.ONE, 0.50).set_trans(Tween.TRANS_BACK)
	tween.chain().tween_callback(func():
		proceed.disabled = false
		if not is_instance_valid(_entry_guide):
			proceed.grab_focus())


func _add_guide_button(bounds: Rect2) -> void:
	var help := _pill(bounds, "?", _show_guide.bind(_stage), 34)
	help.name = "PuzzleHelpButton"
	help.tooltip_text = "Hướng dẫn ghép mảnh"
	help.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := _panel_style(Color("#42a92b"), Color("#baf780"), 29)
	normal.border_width_bottom = 4
	help.add_theme_stylebox_override("normal", normal)
	help.add_theme_stylebox_override("hover", _panel_style(Color("#60c83b"), Color("#e1ffa8"), 29))
	help.add_theme_stylebox_override("pressed", _panel_style(Color("#318b25"), Color("#a4df78"), 29))
	help.add_theme_stylebox_override("focus", _panel_style(Color.TRANSPARENT, Color("#eaffc6"), 29))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		help.add_theme_color_override(state, Color.WHITE)
	help.add_theme_color_override("font_outline_color", Color("#296722"))
	help.add_theme_constant_override("outline_size", 4)


func _show_entry_guide() -> void:
	if not is_instance_valid(_entry) or is_instance_valid(_entry_guide):
		return
	_show_guide(_entry)


func _show_guide(parent: Control) -> void:
	if _busy or is_instance_valid(_entry_guide):
		return
	var overlay := Control.new()
	overlay.size = DESIGN_SIZE
	overlay.z_index = 31
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(overlay)
	_entry_guide = overlay
	_guide_backdrop = ColorRect.new()
	_guide_backdrop.color = GUIDE_BACKDROP
	_guide_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(_guide_backdrop)
	_fit_guide_backdrop()
	_build_intro(overlay, overlay.queue_free)


func _fit_guide_backdrop() -> void:
	if not is_instance_valid(_guide_backdrop) or _stage.scale.x <= 0.0:
		return
	_guide_backdrop.position = -_stage.position / _stage.scale
	_guide_backdrop.size = _root.size / _stage.scale


func _close_entry(leave_board := false) -> void:
	if not is_instance_valid(_entry) or _entry.is_queued_for_deletion():
		return
	_entry.queue_free()
	_progress.acknowledge_pearls(_entry_pearls, _entry_ready)
	if leave_board:
		queue_free()


func _build_reward() -> void:
	_reward = Control.new()
	_reward.size = DESIGN_SIZE
	_reward.mouse_filter = Control.MOUSE_FILTER_STOP
	_reward.z_index = 29
	_stage.add_child(_reward)
	_reward_darkness = ColorRect.new()
	_reward_darkness.color = Color("#050714ed")
	_reward_darkness.size = DESIGN_SIZE
	_reward_darkness.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward.add_child(_reward_darkness)
	_fit_reward_darkness()
	_reward_halo = _halo(_reward, Rect2(0, 120, 640, 640), Color.WHITE)
	_reward_burst = AnimatedSprite2D.new()
	_reward_burst.centered = false
	_reward_burst.scale = DESIGN_SIZE / REWARD_BURST_FRAME_SIZE
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_reward_burst.material = glow
	_reward_burst.modulate.a = 0.9
	_reward.add_child(_reward_burst)
	_reward_title = _label(_reward, Rect2(18, 102, 604, 82), "", 37)
	_reward_title.add_theme_color_override("font_color", Color("#ffeb9e"))
	_reward_art = _image(_reward, null, Rect2(10, 189, 620, 580), true)
	_reward_art.pivot_offset = _reward_art.size * 0.5
	_reward_claim = _image_button(_reward, CLAIM, Rect2(190, 950, 260, 106), _claim_reward, "Nhận quà")

	_reward.hide()


func _fit_reward_darkness() -> void:
	if not is_instance_valid(_reward_darkness) or _stage.scale.x <= 0.0:
		return
	_reward_darkness.position = -_stage.position / _stage.scale
	_reward_darkness.size = _root.size / _stage.scale


func _select_next_reward() -> void:
	var board := _progress.next_element()
	_variant = board if board >= 0 else PLATINUM


func _continue_hunting() -> void:
	var board := _progress.next_element(true)
	if board >= 0:
		_variant = board
		_refresh()


func _on_progress_changed() -> void:
	if not _busy:
		_refresh()
		if _pearl_sources.visible:
			_refresh_pearl_sources()


func _board_count() -> int:
	if _variant == PLATINUM:
		return 9 if _progress.count_claimed() == _progress.board_count() else 0
	return _progress.count_pieces(_variant)


func _undo_action() -> void:
	if _busy or _opening_piece >= 0 or _forge_breaking or _purchase.visible or _pearl_purchase.visible or is_instance_valid(_entry):
		return
	var previous_variant := _variant
	var action := _progress.undo_last_action()
	if action.is_empty():
		return
	if is_instance_valid(RoomScene.instance):
		RoomScene.instance.refresh_event_skin_art()
	var collection_changed := selected_collection != _progress.collection_id
	if collection_changed:
		selected_collection = _progress.collection_id
		_apply_collection(selected_collection)
		_board_name.text = _collection_name().to_upper()
		_select_next_reward()
	_refresh_gold_hud()
	_hide_reward()
	_pearl_sources.hide()
	if int(action.board) >= 0:
		_variant = int(action.board)
	if collection_changed or previous_variant != _variant:
		_close_forge()
	elif _forge_panel.visible:
		_forge_result.text = "Đã hoàn tác %s." % action.label
	_refresh()
	_undo_button.text = "✓ Đã lùi"
	if _undo_feedback and _undo_feedback.is_valid():
		_undo_feedback.kill()
	_undo_feedback = create_tween()
	_undo_feedback.tween_interval(0.9)
	_undo_feedback.tween_callback(func(): _undo_button.text = "↶ Hoàn tác")


func _refresh(animate_bar := false) -> void:
	if _undo_button:
		_undo_button.disabled = _busy or _forge_breaking or not _progress.can_undo()
		_undo_button.tooltip_text = "Hoàn tác thao tác thử nghiệm gần nhất" if _progress.can_undo() else "Chưa có thao tác để hoàn tác"
	_pearl_count.text = "Ngọc Trai Đen · %d" % _progress.pearl_total()
	var has_skin := _has_base()
	_base_status.text = "Đã có Skin Gốc" if has_skin else "Chưa có Skin Gốc · Vẫn ghép và giữ mảnh"
	_base_status.add_theme_color_override("font_color", Color("#a5f885") if has_skin else Color("#ffd387"))
	var platinum := _variant == PLATINUM
	var count := _board_count()
	var received := _progress.claimed_prestige if platinum else _progress.is_claimed(_variant)
	var faces: Array = []
	if not is_instance_valid(_seal_board):
		faces = _card_faces(_variant)
		for slot in 9:
			var revealed := count == 9 if platinum else _progress.has_piece(_variant, slot)
			_backs[slot].visible = not revealed
			_piece_buttons[slot].visible = not platinum and not revealed
			_piece_buttons[slot].disabled = _busy
			_fronts[slot].visible = revealed
			_fronts[slot].texture = faces[slot]
			_fronts[slot].material = _variant_palette(_variant)
	_count.text = "%d/9" % count
	var bar_width := 466.0 * count / 9.0
	if _bar_tween and _bar_tween.is_valid():
		_bar_tween.kill()
	if animate_bar:
		_bar_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_bar_tween.tween_property(_bar_clip, "size:x", bar_width, 0.26)
	else:
		_bar_clip.size.x = bar_width
	_message_art.visible = platinum and received and _collection_index == 0
	var hunting := not platinum and count < 9
	_message.visible = not _message_art.visible and not hunting
	_flow_hint.visible = hunting
	_hunt_goal.visible = hunting
	if received:
		_message.text = "Đã nhận %s!" % _skin_name(_variant)
	elif platinum and count < 9:
		_message.text = "Nhận đủ %d skin đa sắc để mở skin hàng hiệu\nĐã nhận %d/%d" % [_progress.board_count(), _progress.count_claimed(), _progress.board_count()]
	elif count == 9:
		_message.text = "Đủ 9 mảnh · Mở phần thưởng!" if _has_base() else "Đủ 9 mảnh · Cần sở hữu Skin Gốc"
	_next.visible = hunting
	_boss_hint.visible = _next.visible
	_next.disabled = _busy
	_board_sources_button.visible = _next.visible
	_board_sources_button.disabled = _busy
	_collect.visible = not _busy and not _reward.visible and count == 9 and not received and has_skin
	_collect.disabled = _busy
	_base_button.visible = not platinum and count == 9 and not _has_base()
	_continue_button.visible = _base_button.visible and _progress.next_element(true) >= 0
	if platinum:
		_balance.text = "Đã nhận %d/%d skin đa sắc" % [_progress.count_claimed(), _progress.board_count()]
	elif count == 9:
		_balance.text = "Bảng đã đủ 9 mảnh"
	else:
		_flow_hint.text = "Kiếm Ngọc Trai Đen → Ghép mảnh"
		_hunt_goal.text = "Hạ boss: 1–3 viên · Xong bộ nhiệm vụ ngày: 1–2 viên\nChạm vào một mảnh trên bảng để ghép"
		if _variant == Progress.DRAGON_STARTER_BOARD and _progress.collection_id == "dragon":
			var next_day := _progress.dragon_starter_next_day()
			if next_day > 0:
				_flow_hint.text = "LỘ TRÌNH KHỞI ĐẦU · %d/%d NGÀY" % [_progress.dragon_starter_days(), Progress.DRAGON_STARTER_MILESTONES[-1]]
				var milestone := "Ngày %d nhận 1 mảnh miễn phí" % next_day
				if _progress.dragon_starter_done_today():
					milestone = "Đã ghi nhận hôm nay · Mốc nhận mảnh: ngày %d" % next_day
				_hunt_goal.text = milestone + "\nMỗi ngày hạ boss hoặc xong 1 bộ nhiệm vụ"
		var missing := _minimum_missing_pearls()
		_balance.text = "Đủ ngọc để thử ghép" if missing == 0 else "Còn thiếu ít nhất %d ngọc để ghép" % missing
	if is_instance_valid(_seal_board):
		_refresh_seal_board(platinum,count,received)
	else:
		_set_joined_portrait(faces[0] as AtlasTexture if count == 9 and not platinum else null)
	_refresh_forge()
	if not platinum and (not hunting or _first_affordable_color() < 0):
		_progress.clear_ready_notice()


func _simulate_boss() -> void:
	if not _busy and _variant != PLATINUM:
		_progress.add_universal_pearls(1, "cấp ngọc thử")


func _fly_card(slot: int) -> void:
	if is_instance_valid(_seal_board):
		_seal_board.play_unlock(slot,func(): _land_card(null))
		return
	var back := _backs[slot]
	var start := _forge_window.position + _forge_action.position + _forge_action.size * 0.5 - CELL_SIZE * 0.5
	var finish := back.position
	var lift := Vector2((DESIGN_SIZE.x - CELL_SIZE.x) * 0.5, start.y - 137.0)
	var flight := _image(_stage, back.texture, Rect2(start, CELL_SIZE))
	flight.name = "FlyingPuzzleCard"
	flight.z_index = 10
	flight.pivot_offset = CELL_SIZE * 0.5
	flight.scale = Vector2(0.48, 0.29)
	var emblem := _image(flight, EMBLEM, Rect2(28, 30, 100, 87))

	var veil := ColorRect.new()
	veil.size = DESIGN_SIZE
	veil.color = Color(0.02, 0.035, 0.095, 0.32)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.modulate.a = 0.0
	veil.z_index = 8
	_stage.add_child(veil)
	var shadow := _halo(_stage, Rect2(lift + Vector2(6, CELL_SIZE.y + 9), Vector2(CELL_SIZE.x - 12, 27)), Color("#06152a"))
	shadow.z_index = 9
	shadow.modulate.a = 0.0

	var target := Panel.new()
	target.name = "PuzzleTarget"
	target.position = finish - Vector2.ONE * 3.0
	target.size = CELL_SIZE + Vector2.ONE * 6.0
	target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.z_index = 9
	target.modulate.a = 0.0
	var border := _panel_style(Color.TRANSPARENT, Color("#fff2ab"), 15)
	border.set_border_width_all(3)
	border.shadow_color = Color("#ffc969")
	border.shadow_size = 7
	target.add_theme_stylebox_override("panel", border)
	_stage.add_child(target)

	var tilt := 9.0 if finish.x > start.x else -9.0
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(flight, "position", lift, 0.17)
	tween.parallel().tween_property(flight, "scale", Vector2(0.76, 0.88) * 1.4, 0.17).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(flight, "rotation_degrees", tilt, 0.17)
	tween.parallel().tween_property(veil, "modulate:a", 1.0, 0.17)
	tween.tween_property(flight, "scale:x", 0.04, 0.09)
	tween.tween_callback(func():
		flight.texture = _fronts[slot].texture
		flight.material = _fronts[slot].material
		emblem.hide())
	tween.tween_property(flight, "scale", Vector2.ONE * (1.08 * 1.4), 0.15).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(flight, "rotation_degrees", 0.0, 0.15)
	tween.parallel().tween_property(shadow, "modulate:a", 0.55, 0.15)
	var float_end := lift - Vector2(0, 9)
	tween.tween_property(flight, "position", float_end, 0.23).set_trans(Tween.TRANS_SINE)

	var approach := finish - Vector2(0, 20)
	var crest := Vector2(float_end.lerp(approach, 0.52).x, minf(float_end.y, approach.y) - 64.0)
	tween.tween_method(func(weight: float):
		flight.position = float_end.bezier_interpolate(crest, crest, approach, weight), 0.0, 1.0, 0.30).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(flight, "scale", Vector2.ONE * 1.04, 0.28)
	tween.parallel().tween_property(veil, "modulate:a", 0.0, 0.23)
	tween.parallel().tween_property(shadow, "modulate:a", 0.0, 0.16)
	tween.parallel().tween_property(target, "modulate:a", 0.64, 0.20).set_delay(0.10)
	tween.tween_property(flight, "position", finish, 0.09).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(flight, "scale", Vector2(1.07, 0.96), 0.09)
	tween.parallel().tween_property(target, "modulate:a", 1.0, 0.09)
	tween.tween_property(flight, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(target, "modulate:a", 0.0, 0.12)
	tween.tween_callback(func():
		veil.queue_free()
		shadow.queue_free()
		target.queue_free()
		_land_card(flight))



func _land_card(flight: TextureRect) -> void:
	if is_instance_valid(flight):
		flight.queue_free()
	var complete := _progress.is_complete(_variant)
	_busy = complete
	_refresh(true)
	if complete:
		_join_completed_puzzle()


func _puzzle_image_bounds() -> Rect2:
	return _fronts[0].get_rect().merge(_fronts[-1].get_rect())


func _set_joined_portrait(first_tile: AtlasTexture) -> void:
	_joined_portrait.visible = first_tile != null
	if first_tile == null:
		return
	var portrait := _joined_portrait.texture as AtlasTexture
	var region := Rect2(first_tile.region.position, first_tile.region.size * 3.0)
	if portrait == null or portrait.atlas != first_tile.atlas or portrait.region != region:
		portrait = AtlasTexture.new()
		portrait.atlas = first_tile.atlas
		portrait.region = region
		portrait.filter_clip = true
		_joined_portrait.texture = portrait
	_joined_portrait.material = _variant_palette(_variant)
	for tile in _fronts:
		tile.hide()


func _join_completed_puzzle() -> void:
	if is_instance_valid(_seal_board):
		_seal_board.play_complete(func():
			_busy = false
			_show_reward()
			_refresh())
		return
	var bounds := _joined_portrait.get_rect()
	var cell_size := bounds.size / 3.0
	_joined_portrait.hide()
	var seam_glow := _halo(_stage, bounds.grow(38), Color("#ffe7a3"))
	seam_glow.z_index = 7
	seam_glow.modulate.a = 0.0

	var join := create_tween().bind_node(_joined_portrait).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var original_bounds: Array[Rect2] = []
	for slot in _fronts.size():
		var tile := _fronts[slot]
		var original := tile.get_rect()
		original_bounds.append(original)
		var offset := (original.get_center() - bounds.get_center()) * 0.055
		var target := bounds.position + Vector2(slot % 3, floori(float(slot) / 3.0)) * cell_size
		tile.show()
		join.tween_property(tile, "position", original.position + offset, 0.17)
		join.tween_property(tile, "position", target, 0.28).set_delay(0.17)
		join.tween_property(tile, "size", cell_size, 0.28).set_delay(0.17)
	join.tween_property(seam_glow, "modulate:a", 0.65, 0.14).set_delay(0.31)
	join.chain().tween_callback(func():
		for slot in _fronts.size():
			var tile := _fronts[slot]
			tile.hide()
			tile.position = original_bounds[slot].position
			tile.size = original_bounds[slot].size
		_joined_portrait.show())
	join.chain().tween_property(seam_glow, "modulate:a", 0.0, 0.29)
	join.chain().tween_interval(0.20)
	join.chain().tween_callback(func():
		seam_glow.queue_free()
		_busy = false
		_show_reward()
		_refresh())


func _play_reward_burst(rank: int) -> void:
	if _reward_burst_rank != rank:
		var sheet: Texture2D = load("res://scenes/event/skin_puzzle_demo/reward_bursts/%s.png" % REWARD_BURST_NAMES[rank])
		var frames := SpriteFrames.new()
		frames.set_animation_speed(&"default", REWARD_BURST_FPS)
		frames.set_animation_loop(&"default", false)
		for index in REWARD_BURST_FRAME_COUNTS[rank]:
			var texture := AtlasTexture.new()
			texture.atlas = sheet
			texture.filter_clip = true
			var cell := Vector2(index % REWARD_BURST_COLUMNS, floori(float(index) / REWARD_BURST_COLUMNS))
			texture.region = Rect2(cell * REWARD_BURST_FRAME_SIZE, REWARD_BURST_FRAME_SIZE)
			frames.add_frame(&"default", texture)
		_reward_burst.sprite_frames = frames
		_reward_burst_rank = rank
	_reward_burst.stop()
	_reward_burst.set_frame_and_progress(0, 0.0)
	_reward_burst.show()
	_reward_burst.play()


func _show_reward() -> void:
	if _busy or _reward.visible or _board_count() != 9 or not _has_base():
		return
	var received := _progress.claimed_prestige if _variant == PLATINUM else _progress.is_claimed(_variant)
	if received:
		return
	var rank: int = _variant if _gun_collection.is_empty() or _variant == PLATINUM else _variant + 1
	_reveal_skin(rank, _skin_name(_variant), _reward_texture(_variant), _variant_palette(_variant))
	_collect.hide()


func _reveal_skin(rank: int, title: String, art: Texture2D, palette: ShaderMaterial, preview_only := false) -> void:
	_reward_preview_only = preview_only
	_reward_title.text = title.to_upper()
	_reward_art.texture = art
	_reward_art.material = palette
	_reward_art.scale = Vector2.ONE * 0.62
	_reward_art.modulate.a = 0.0
	_reward_title.modulate.a = 0.0
	_reward_halo.self_modulate = GUN_SKIN_TIERS[rank][2]
	_reward_halo.modulate.a = 0.0
	_reward_claim.hide()
	_reward_claim.disabled = true
	_reward_darkness.modulate.a = 0.0
	_reward.show()
	var reveal_delay: float = REWARD_BURST_REVEAL_FRAMES[rank] / REWARD_BURST_FPS
	_reward_tween = create_tween().bind_node(_reward).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_reward_tween.tween_property(_reward_darkness, "modulate:a", 1.0, 0.25)
	_reward_tween.tween_callback(_play_reward_burst.bind(rank))
	_reward_tween.tween_interval(reveal_delay)
	_reward_tween.tween_property(_reward_art, "scale", Vector2.ONE, 0.48).set_trans(Tween.TRANS_BACK)
	_reward_tween.parallel().tween_property(_reward_art, "modulate:a", 1.0, 0.26)
	_reward_tween.parallel().tween_property(_reward_halo, "modulate:a", 0.35, 0.38)
	_reward_tween.parallel().tween_property(_reward_title, "modulate:a", 1.0, 0.25).set_delay(0.12)
	_reward_tween.tween_callback(func():
		_reward_claim.show()
		_reward_claim.disabled = false)


func _hide_reward() -> void:
	if _reward_tween and _reward_tween.is_valid():
		_reward_tween.kill()
	_reward_burst.stop()
	_reward_burst.hide()
	_reward.hide()


func _claim_reward() -> void:
	if not _reward.visible or _reward_claim.disabled:
		return
	if _reward_preview_only:
		_hide_reward()
		return
	var claimed := _progress.claim_prestige() if _variant == PLATINUM else _progress.claim_skin(_variant)
	if claimed:
		TouchGuide.event(self, "claim", selected_collection, _variant)
		_hide_reward()
		_select_next_reward()
		_refresh()


func _show_base_purchase() -> void:
	if _base_button.visible and not _busy:
		_purchase.popup_centered()


func _build_forge() -> void:
	var dim := ColorRect.new()
	dim.color = Color("#05152bd4")
	dim.size = DESIGN_SIZE
	dim.z_index = 19
	_stage.add_child(dim)
	_forge_panel = dim

	var panel := Panel.new()
	panel.position = Vector2(54, 190)
	panel.size = Vector2(532, 770)
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#132a4e"), Color("#facd72"), 26))
	dim.add_child(panel)
	_forge_window = panel
	_label(panel, Rect2(28, 17, 476, 53), "GHÉP MẢNH", 38)
	_pill(Rect2(478, 17, 36, 40), "×", _dismiss_forge, 25, panel)
	_forge_face = _image(panel, BACKS[0], Rect2(190, 90, 152, 160), true)
	_image(_forge_face, EMBLEM, Rect2(30, 31, 92, 83), true)

	_forge_balance = _label(panel, Rect2(9, 282, 514, 47), "", 36)
	_forge_chance = _label(panel, Rect2(18, 329, 496, 32), "", 20)
	_build_forge_chance_bar(panel)
	_forge_policy = _label(panel, Rect2(18, 386, 496, 38), "", 23)
	_build_forge_action(panel)
	_forge_result = _label(panel, Rect2(20, 557, 492, 57), "", 23)
	_forge_sources_button = _pill(Rect2(100, 624, 332, 46), "Kiếm / Đổi ngọc", _show_pearl_sources, 18, panel)
	_pill(Rect2(40, 700, 216, 45), "Thử +1 ngọc", _simulate_boss, 24, panel)
	_pill(Rect2(276, 700, 216, 45), "Thử cấp đủ ngọc", _simulate_forge_budget, 17, panel)
	dim.hide()


func _build_forge_action(panel: Control) -> void:
	_forge_button_glow = _halo(panel, Rect2(8, 403, 516, 123), Color("#ff9c28"))
	_forge_button_glow.modulate.a = 0.65
	_forge_action = _pill(Rect2(61, 431, 410, 68), "", _on_forge_pressed, 31, panel)
	var art := preload("res://scenes/event/skin_puzzle_demo/card_ui/forge_gold_gem_button.png")
	var states := {
		"normal": Color.WHITE,
		"hover": Color(1.09, 1.09, 1.06),
		"pressed": Color("#d6a56a"),
		"hover_pressed": Color("#d6a56a"),
		"disabled": Color("#907f6d"),
	}
	for state in states:
		var style := StyleBoxTexture.new()
		style.texture = art
		style.texture_margin_left = 26.0
		style.texture_margin_right = 26.0
		style.content_margin_bottom = 6.0
		style.modulate_color = states[state]
		_forge_action.add_theme_stylebox_override(state, style)
	_forge_action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_forge_action.add_theme_color_override(state, Color("#47200b"))
	_forge_action.add_theme_color_override("font_disabled_color", Color("#ffdec0"))
	_forge_wallet_icon = _image(panel, PEARL_ICON, Rect2(105, 509, 61, 42), true)
	_forge_wallet = _label(panel, Rect2(160, 509, 332, 42), "", 31)
	_forge_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_forge_wallet.add_theme_color_override("font_color", Color("#ffe08a"))


func _build_forge_chance_bar(panel: Control) -> void:
	_forge_chance_track = Panel.new()
	_forge_chance_track.position = Vector2(37, 363)
	_forge_chance_track.size = Vector2(458, 20)
	_forge_chance_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forge_chance_track.add_theme_stylebox_override("panel", _panel_style(Color("#081329"), Color("#5080a7"), 7))
	panel.add_child(_forge_chance_track)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.50, 0.70, 1.0])
	gradient.colors = PackedColorArray([
		Color("#3460d8"), Color("#50d0ff"), Color("#d9ffff"), Color("#46c8ff"), Color("#3050ca"),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 16
	texture.height = 16
	texture.fill_to = Vector2(0, 1)
	var fill := StyleBoxTexture.new()
	fill.texture = texture

	_forge_chance_bar = ProgressBar.new()
	_forge_chance_bar.position = Vector2(3, 3)
	_forge_chance_bar.max_value = 100
	_forge_chance_bar.show_percentage = false
	_forge_chance_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forge_chance_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	_forge_chance_bar.add_theme_stylebox_override("fill", fill)
	_forge_chance_track.add_child(_forge_chance_bar)
	_forge_chance_bar.size = Vector2(452, 14)


func _update_forge_chance_bar(chance: int) -> void:
	_forge_chance_track.visible = chance > 0
	if chance == _forge_chance_target:
		return
	_forge_chance_target = chance
	if _forge_chance_tween and _forge_chance_tween.is_valid():
		_forge_chance_tween.kill()
	if not _forge_panel.visible or chance == 0:
		_forge_chance_bar.value = chance
		return
	_forge_chance_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_forge_chance_tween.tween_property(_forge_chance_bar, "value", float(chance), 0.24)


func _minimum_missing_pearls() -> int:
	var minimum := 0
	for color in Progress.COLOR_NAMES.size():
		var cost := _progress.forge_cost(_variant, color)
		if cost > 0 and (minimum == 0 or cost < minimum):
			minimum = cost
	return maxi(0, minimum - _progress.pearl_total())


func _first_affordable_color() -> int:
	for color in Progress.COLOR_NAMES.size():
		var cost := _progress.forge_cost(_variant, color)
		if cost > 0 and _progress.pearl_total() >= cost:
			return color
	return -1


func _refresh_forge() -> void:
	if _forge_slot < 0:
		return
	if selected_collection != _progress.collection_id or _variant == PLATINUM or _progress.has_piece(_variant, _forge_slot):
		_close_forge()
		return
	var owned := _progress.pearl_total()
	_forge_wallet.text = "Đang có %d ngọc" % owned
	if is_instance_valid(_seal_board):
		_forge_face.texture = SealBoard.GEM
		var gem_material := ShaderMaterial.new()
		gem_material.shader = SealBoard.GEM_SHADER
		gem_material.set_shader_parameter("gem_color",SealBoard.COLORS[_forge_color])
		_forge_face.material = gem_material
	else:
		_forge_face.texture = BACKS[_forge_color]


	var color_name: String = Progress.COLOR_NAMES[_forge_color]
	var cost := _progress.forge_cost(_variant, _forge_color)
	var chance := _progress.forge_chance(_variant, _forge_color)
	var left := _progress.guarantee_left(_variant, _forge_color)
	_forge_balance.text = "Mảnh %s · Ô %d" % [color_name.to_lower(), _forge_slot % Progress.PIECES_PER_COLOR + 1]
	_forge_chance.text = "Tỷ lệ thành công · %d%%" % chance
	_update_forge_chance_bar(chance)
	_forge_policy.text = ""
	if left > 1:
		_forge_policy.text = "Bảo đảm trong tối đa %d lượt nữa" % left
	elif left == 1:
		_forge_policy.text = "Bảo đảm thành công ở lượt này"
	if chance == 0:
		_forge_action.text = "Màu này đã hoàn thành"
	elif owned < cost:
		_forge_action.text = "Cần %d ngọc · Thiếu %d" % [cost, cost - owned]
	else:
		_forge_action.text = "Ghép · %d ngọc" % cost
	_forge_action.disabled = _busy or _forge_breaking or chance == 0 or owned < cost
	_forge_button_glow.visible = not _forge_action.disabled
	_forge_sources_button.text = "Kiếm thêm %d ngọc" % (cost - owned) if chance > 0 and owned < cost else "Kiếm / Đổi ngọc"


func _start_piece_feedback(slot: int) -> Tween:
	var previous := _piece_feedback[slot]
	if previous and previous.is_valid():
		previous.kill()
	var motion := _piece_buttons[slot].create_tween().set_ignore_time_scale()
	_piece_feedback[slot] = motion
	return motion


func _hover_piece(slot: int, entered: bool) -> void:
	if slot == _opening_piece or (entered and (_opening_piece >= 0 or _busy or _forge_panel.visible)):
		return
	var piece := _backs[slot]
	var motion := _start_piece_feedback(slot).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var base_y := _piece_buttons[slot].position.y
	if entered:
		piece.z_index = 3
		motion.tween_property(piece, "scale", Vector2.ONE * 1.09, 0.16).set_trans(Tween.TRANS_BACK)
		motion.parallel().tween_property(piece, "position:y", base_y - 7.0, 0.16)
	else:
		motion.tween_property(piece, "scale", Vector2.ONE, 0.14)
		motion.parallel().tween_property(piece, "position:y", base_y, 0.14)
		motion.tween_callback(func(): piece.z_index = 0)


func _press_piece(slot: int) -> void:
	if _opening_piece >= 0 or _busy or _forge_breaking or _forge_panel.visible or _variant == PLATINUM or _progress.has_piece(_variant, slot):
		return
	_opening_piece = slot
	var piece := _backs[slot]
	var base_y := _piece_buttons[slot].position.y
	piece.z_index = 4
	var motion := _start_piece_feedback(slot).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(piece, "scale", Vector2.ONE * 0.96, 0.06)
	motion.parallel().tween_property(piece, "position:y", base_y + 2.0, 0.06)
	motion.tween_property(piece, "scale", Vector2.ONE * 1.13, 0.12).set_trans(Tween.TRANS_BACK)
	motion.parallel().tween_property(piece, "position:y", base_y - 10.0, 0.12)
	motion.tween_property(piece, "scale", Vector2.ONE, 0.08)
	motion.parallel().tween_property(piece, "position:y", base_y, 0.08)
	motion.tween_callback(func():
		piece.z_index = 0
		_opening_piece = -1
		_show_forge(slot))


func _show_forge(slot: int) -> void:
	if is_instance_valid(_seal_board):
		_select_seal(slot)
		return
	if _busy or _forge_breaking or _variant == PLATINUM or _progress.has_piece(_variant, slot):
		return
	_forge_slot = slot
	_forge_color = floori(float(slot) / Progress.PIECES_PER_COLOR)
	_forge_result.text = ""
	_refresh_forge()
	_forge_panel.show()


func _dismiss_forge() -> void:
	if not _busy and not _forge_breaking:
		_close_forge()

func _close_forge() -> void:
	_forge_panel.hide()
	_forge_slot = -1
	_forge_action.disabled = true
	_forge_button_glow.hide()


func _simulate_forge_budget() -> void:
	if _busy or _forge_breaking:
		return
	var needed := _progress.forge_cost(_variant, _forge_color) - _progress.pearl_total()
	if _progress.forge_chance(_variant, _forge_color) > 0 and needed > 0:
		_progress.add_universal_pearls(needed, "cấp ngọc thử")


func _on_forge_pressed() -> void:
	if _busy or not _forge_panel.visible or _forge_action.disabled:
		return
	_begin_forge()


func _begin_forge() -> void:
	if _busy or _forge_breaking or _variant == PLATINUM or _forge_slot < 0 or _progress.has_piece(_variant,_forge_slot):
		return
	if _progress.pearl_total() < _progress.forge_cost(_variant,_forge_color):
		return
	_busy = true
	_seal_notice = ""
	_forge_action.disabled = true
	_forge_button_glow.hide()
	if _undo_button:
		_undo_button.disabled = true
	if is_instance_valid(_seal_board):
		_refresh()
	var before := _progress.pearl_total()
	var request_id := Crypto.new().generate_random_bytes(16).hex_encode()
	var piece := _progress.forge_piece(_variant, _forge_color, request_id, _forge_slot)
	var spent := before - _progress.pearl_total()
	if spent > 0:
		TouchGuide.event(self, "forge", selected_collection, _variant)
		_animate_forge_spend(before, spent, _finish_forge_attempt.bind(piece, spent))
	else:
		_finish_forge_attempt(piece, spent)


func _finish_forge_attempt(piece: int, spent: int) -> void:
	_update_exchange_count(_progress.pearl_total())
	if piece >= 0:
		_next.disabled = true
		for button in _piece_buttons:
			button.disabled = true
		_close_forge()
		_fly_card(piece)
		return
	_busy = false
	if is_instance_valid(_seal_board):
		_close_forge()
		if piece == Progress.FORGE_FAILED:
			_seal_notice = "Chưa mở được phong ấn · Đã dùng %d ngọc. Chạm Ghép mảnh để thử lại." % spent
			_forge_breaking = true
			_seal_board.play_miss(_seal_selected,func():
				_forge_breaking = false
				_refresh())
		else:
			_seal_notice = "Chưa thể lưu lượt ghép. Số ngọc được giữ nguyên."
		_refresh()
		return
	if piece == Progress.FORGE_FAILED:
		_show_forge_miss()
		_forge_result.text = "Ghép trượt · Đã dùng %d ngọc.\nMảnh này vẫn có thể ghép lại." % spent
		_seal_notice = "Chưa mở được phong ấn · Đã dùng %d ngọc. Chạm Ghép mảnh để thử lại." % spent
	else:
		_forge_result.text = "Chưa thể lưu lượt ghép. Hãy thử lại."
		_seal_notice = "Chưa thể lưu lượt ghép. Số ngọc được giữ nguyên."
	_refresh()


func _animate_forge_spend(wallet_before: int, spent: int, on_complete: Callable) -> void:
	var inline := is_instance_valid(_seal_board)
	var face: TextureRect = _seal_board.jewels[_forge_slot] if inline else _forge_face
	var source := _forge_wallet_icon.get_rect().get_center()
	var target := _forge_face.get_rect().get_center()
	if inline:
		var to_stage := _stage.get_global_transform().affine_inverse()
		source = to_stage * _pearl_count.get_global_rect().get_center()
		target = to_stage * face.get_global_rect().get_center()
	var effect := Control.new()
	effect.name = "ForgePearlSpend"
	effect.z_index = 35 if inline else 4
	effect.mouse_filter = Control.MOUSE_FILTER_STOP
	(_stage if inline else _forge_window).add_child(effect)
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var aura := _halo(effect, Rect2(target - Vector2(125, 125), Vector2(250, 250)), Color("#b285ff"))
	aura.modulate.a = 0.0
	var gold_light := ShaderMaterial.new()
	gold_light.shader = FORGE_GOLD_LIGHT
	var gold_sparks := _forge_light_layer(effect, FORGE_GOLD_SPARKS, target, 310.0, gold_light)
	var gold_ring := _forge_light_layer(effect, FORGE_GOLD_RING, target, 246.0, gold_light)
	var gold_flash := _forge_light_layer(effect, FORGE_GOLD_FLASH, target, 325.0, gold_light)
	var counter := _label(effect, Rect2(220,1008,200,40) if inline else Rect2(target.x + 82, target.y - 24, 164, 48), "0 / %d" % spent, 23 if inline else 27)
	counter.name = "PearlsAbsorbed"
	counter.add_theme_color_override("font_color", Color("#fff0b1"))
	counter.add_theme_color_override("font_outline_color", Color("#2c1555"))
	counter.add_theme_constant_override("outline_size", 8)

	var motion := effect.create_tween().set_parallel(true)
	motion.tween_property(aura, "modulate:a", 0.72, 0.56).set_trans(Tween.TRANS_QUAD)
	# Large costs use a short stream of groups. The counter still accounts for every pearl.
	var visible_pearls := mini(spent, 12)
	var spacing := minf(0.08, 0.28 / maxf(1.0, visible_pearls - 1))
	var flight_time := 0.42
	for i in visible_pearls:
		var direction := -1.0 if i % 2 == 0 else 1.0
		var bend := direction * (78.0 + 42.0 * (i % 3))
		var icon_size := Vector2.ONE * (32.0 + 4.0 * (i % 3))
		var pearl := _image(effect, PEARL_ICON, Rect2(source - icon_size * 0.5, icon_size), true)
		pearl.pivot_offset = icon_size * 0.5
		pearl.modulate.a = 0.0
		var delay := spacing * i
		motion.tween_method(func(t: float):
			var point := source.lerp(target, t) + Vector2(bend * sin(PI * t), 0)
			pearl.position = point - icon_size * 0.5
			pearl.scale = Vector2.ONE * lerpf(0.64, 1.12, sin(PI * t))
			pearl.modulate.a = minf(smoothstep(0.0, 0.14, t), 1.0 - smoothstep(0.80, 1.0, t)),
			0.0, 1.0, flight_time).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var absorbed := roundi(float(spent) * (i + 1) / visible_pearls)
		motion.tween_callback(func():
			counter.text = "%d / %d" % [absorbed, spent]
			_update_exchange_count(wallet_before - absorbed)).set_delay(delay + flight_time)

	face.pivot_offset = face.size * 0.5
	motion.chain().tween_property(face, "scale", Vector2.ONE * 1.12, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(aura, "modulate:a", 0.65, 0.08)
	motion.parallel().tween_property(gold_flash, "modulate:a", 1.0, 0.05)
	motion.parallel().tween_property(gold_flash, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(gold_ring, "modulate:a", 0.88, 0.08)
	motion.parallel().tween_property(gold_ring, "scale", Vector2.ONE * 0.93, 0.08)
	motion.parallel().tween_property(gold_sparks, "modulate:a", 0.52, 0.07).set_delay(0.01)
	motion.chain().tween_property(face, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(aura, "modulate:a", 0.0, 0.18)
	motion.parallel().tween_property(counter, "modulate:a", 0.0, 0.16).set_delay(0.07)
	motion.parallel().tween_property(gold_flash, "modulate:a", 0.0, 0.13).set_ease(Tween.EASE_IN)
	motion.parallel().tween_property(gold_flash, "scale", Vector2.ONE * 1.24, 0.13)
	motion.parallel().tween_property(gold_ring, "modulate:a", 0.0, 0.23).set_trans(Tween.TRANS_SINE)
	motion.parallel().tween_property(gold_ring, "scale", Vector2.ONE * 1.53, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(gold_sparks, "modulate:a", 0.0, 0.25).set_trans(Tween.TRANS_SINE)
	motion.parallel().tween_property(gold_sparks, "scale", Vector2.ONE * 1.42, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(gold_sparks, "position:y", gold_sparks.position.y - 36.0, 0.25)
	motion.chain().tween_callback(func():
		effect.queue_free()
		on_complete.call())


func _forge_light_layer(parent: Control, art: Texture2D, center: Vector2, width: float, light: ShaderMaterial) -> TextureRect:
	var bounds := Vector2.ONE * width
	var image := _image(parent, art, Rect2(center - bounds * 0.5, bounds), true)
	image.material = light
	image.pivot_offset = bounds * 0.5
	image.scale = Vector2.ONE * 0.45
	image.modulate.a = 0.0
	return image


func _show_forge_miss() -> void:
	_forge_breaking = true
	_forge_action.modulate.a = 0.0
	var fragments := Node2D.new()
	fragments.name = "ForgeButtonFragments"
	fragments.position = _forge_action.position
	fragments.z_index = 2
	_forge_window.add_child(fragments)

	var shapes := [
		[Vector2(0.04, 0), Vector2(0.27, 0), Vector2(0.34, 0.50), Vector2(0, 0.66), Vector2(0, 0.24)],
		[Vector2(0, 0.66), Vector2(0.34, 0.50), Vector2(0.40, 1), Vector2(0.04, 1), Vector2(0, 0.77)],
		[Vector2(0.27, 0), Vector2(0.65, 0), Vector2(0.55, 0.39), Vector2(0.34, 0.50)],
		[Vector2(0.34, 0.50), Vector2(0.55, 0.39), Vector2(0.70, 1), Vector2(0.40, 1)],
		[Vector2(0.65, 0), Vector2(0.96, 0), Vector2(1, 0.24), Vector2(1, 0.57), Vector2(0.55, 0.39)],
		[Vector2(0.55, 0.39), Vector2(1, 0.57), Vector2(1, 0.77), Vector2(0.96, 1), Vector2(0.70, 1)],
	]
	var colors := [Color("#ffc34b"), Color("#ea8f28"), Color("#ffda72"), Color("#ffad32"), Color("#ffca54"), Color("#f49b27")]
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for index in shapes.size():
		var points := PackedVector2Array()
		var center := Vector2.ZERO
		for point: Vector2 in shapes[index]:
			points.append(point * _forge_action.size)
			center += points[-1]
		center /= points.size()
		for point_index in points.size():
			points[point_index] -= center
		var shard := Polygon2D.new()
		shard.polygon = points
		shard.color = colors[index]
		shard.position = center
		shard.antialiased = true
		fragments.add_child(shard)
		var edge := Line2D.new()
		edge.points = points
		edge.closed = true
		edge.width = 2.0
		edge.default_color = Color("#ffe7a0")
		edge.antialiased = true
		shard.add_child(edge)

		var direction := (center - _forge_action.size * 0.5).normalized()
		var distance := 58.0 if index % 2 == 0 else 72.0
		tween.tween_property(shard, "position", center + direction * distance + Vector2(0, 12), 0.29)
		tween.tween_property(shard, "rotation_degrees", -26.0 if index % 2 == 0 else 23.0, 0.29)
		tween.tween_property(shard, "scale", Vector2.ONE * 0.72, 0.29)
		tween.tween_property(shard, "modulate:a", 0.0, 0.19).set_delay(0.10)
	tween.chain().tween_callback(fragments.queue_free)
	tween.chain().tween_property(_forge_action, "modulate:a", 1.0, 0.14)
	tween.chain().tween_callback(func():
		_forge_breaking = false
		_refresh())


func _reward_texture(index: int) -> Texture2D:
	if not _gun_collection.is_empty():
		var option: Array = _gun_collection[2][3 if index == PLATINUM else mini(index, 2)]
		return _gun_skin_art(option[1])
	return DRAGONS[index] if _collection_index == 0 else EXTRA_ART[_collection_index - 1]


func _variant_palette(index: int) -> ShaderMaterial:
	return null if _collection_index == 0 or not _gun_collection.is_empty() else _palette_materials[index]


func _card_faces(index: int) -> Array:
	if index == PLATINUM and _collection_index == 0:
		return PLATINUM_CARDS
	if _faces.has(index):
		return _faces[index]

	var art := _reward_texture(index)
	if _collection_index == 0:
		art = SPLASH_ART[index]
	elif not _gun_collection.is_empty():
		art = _fit_gun_puzzle_art(art)
	var source_size := art.get_size()
	var aspect := CELL_SIZE.x / CELL_SIZE.y
	var crop_size := Vector2(
		minf(source_size.x, source_size.y * aspect),
		minf(source_size.y, source_size.x / aspect)
	)
	var origin := (source_size - crop_size) * 0.5
	var tile_size := crop_size / 3.0
	var cards: Array[Texture2D] = []
	for slot in 9:
		var tile := AtlasTexture.new()
		tile.atlas = art
		var cell := Vector2(slot % 3, floori(slot / 3.0))
		tile.region = Rect2(origin + cell * tile_size, tile_size)
		tile.filter_clip = true
		cards.append(tile)
	_faces[index] = cards
	return cards


func _fit_gun_puzzle_art(art: Texture2D) -> Texture2D:
	var image := art.get_image()
	if image == null:
		return art
	if image.is_compressed():
		image.decompress()
	var canvas_size := Vector2i(CELL_SIZE * 3.0)
	var fit := minf(float(canvas_size.x) / image.get_width(), float(canvas_size.y) / image.get_height())
	var fitted_size := Vector2i(maxi(1, roundi(image.get_width() * fit)), maxi(1, roundi(image.get_height() * fit)))
	image.resize(fitted_size.x, fitted_size.y, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGBA8)
	var canvas := Image.create(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
	canvas.fill(Color.TRANSPARENT)
	canvas.blit_rect(image, Rect2i(Vector2i.ZERO, fitted_size), (canvas_size - fitted_size) / 2)
	return ImageTexture.create_from_image(canvas)


func _image(parent: Control, texture: Texture2D, bounds: Rect2, keep_aspect := false) -> TextureRect:
	var item := TextureRect.new()
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.texture = texture
	item.position = bounds.position
	item.size = bounds.size
	if keep_aspect:
		item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


func _event_back_button(parent: Control, center: Vector2, action: Callable) -> void:
	var button_size := Vector2(58, 58)
	var button := _textured_button(parent, Rect2(center - button_size * 0.5, button_size), "", EVENT_BACK, action, 22)
	button.name = "EventBackButton"
	button.tooltip_text = "Quay lại"


func _image_button(parent: Control, texture: Texture2D, bounds: Rect2, action: Callable, hint: String) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.position = bounds.position
	button.size = bounds.size
	button.tooltip_text = hint
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(parent: Control, bounds: Rect2, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.position = bounds.position
	label.size = bounds.size
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#e8fcff"))
	label.add_theme_color_override("font_outline_color", Color("#092743"))
	label.add_theme_constant_override("outline_size", 5)
	parent.add_child(label)
	return label


func _pill(bounds: Rect2, title: String, action: Callable, font_size: int, parent: Control = null) -> Button:
	var button := Button.new()
	button.text = title
	button.position = bounds.position
	button.size = bounds.size
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_stylebox_override("normal", _panel_style(Color("#18436ae6"), Color("#72c8e8"), 14))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#26648b"), Color("#b0f4ff"), 14))
	button.add_theme_stylebox_override("disabled", _panel_style(Color("#18436ae6"), Color("#4f9ab7"), 14))
	button.pressed.connect(action)
	(parent if parent else _stage).add_child(button)
	return button


func _panel_style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	return style
