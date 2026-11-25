extends Control

const Scope := preload("res://scripts/ica_skin_qa/skin_test_scope.gd")
const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const Art := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
const PEARL := preload("res://scenes/event/skin_puzzle_demo/black_pearl.png")
const GOLD := preload("res://assets/markets/vn/texture/sheet/frames/item-1/common_gold.png.tres")
const FLASH := preload("res://scenes/event/skin_puzzle_demo/card_ui/forge_gold_flash.jpg")
const RING := preload("res://scenes/event/skin_puzzle_demo/card_ui/forge_gold_ring.jpg")
const LIGHT := preload("res://scenes/event/skin_puzzle_demo/forge_gold_light.gdshader")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")
const BACKS := [preload("res://scenes/event/skin_puzzle_demo/card_ui/back_green.png"), preload("res://scenes/event/skin_puzzle_demo/card_ui/back_purple.png"), preload("res://scenes/event/skin_puzzle_demo/card_ui/back_gold.png")]
const SIZE := Vector2(640, 1136)
const INK := Color("091a32")
const PANEL := Color("142d50")
const CYAN := Color("83e8ff")
const YELLOW := Color("ffdb70")

var in_room := false
var progress: RefCounted
var collection := "dragon"
var variant_index := 0
var selected_piece := -1
var _stage: Control
var _body: Control
var _wallet: HBoxContainer
var _cells: Array[Button] = []
var _busy := false
var _guide := false
var _notice := ""
var _pending_equip := false
var _pending_variant := -1
var _previous_costume := {}
var _equip_serial := 0
var _costume_changed := false

func _ready() -> void:
	name = "SkinTestHub"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_font_override("font", FONT)
	progress = Progress.shared()
	collection = PrototypeQA.selected_collection
	if not Scope.contains(collection):
		collection = str(Scope.collections()[0]["id"])
	variant_index = clampi(PrototypeQA.selected_variant, 0, Scope.variant_count(collection) - 1)
	progress.select_collection(collection)
	progress.changed.connect(_on_progress_changed)
	PrototypeQA.qa_reply.connect(_on_qa_reply)
	PrototypeQA.equipment_result.connect(_on_equipment_result)
	EventBus.addListenerToNode(self, CustomEvent.PROFILE_UPDATED, func(_v = null): _render())
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_v = null): _render())
	var background := ColorRect.new()
	background.color = INK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_stage)
	resized.connect(_fit)
	_fit()
	_render()

func _exit_tree() -> void:
	PrototypeQA.selected_collection = collection
	PrototypeQA.selected_variant = variant_index
	if progress and progress.changed.is_connected(_on_progress_changed):
		progress.changed.disconnect(_on_progress_changed)
	if PrototypeQA.qa_reply.is_connected(_on_qa_reply):
		PrototypeQA.qa_reply.disconnect(_on_qa_reply)
	if PrototypeQA.equipment_result.is_connected(_on_equipment_result):
		PrototypeQA.equipment_result.disconnect(_on_equipment_result)

func _fit() -> void:
	if not is_instance_valid(_stage):
		return
	var available := size if size.x > 0 else get_viewport_rect().size
	var factor := minf(available.x / SIZE.x, available.y / SIZE.y)
	_stage.scale = Vector2.ONE * factor
	_stage.position = (available - SIZE * factor) * 0.5

func _on_progress_changed() -> void:
	_render()

func _render() -> void:
	if _busy or not is_instance_valid(_stage):
		return
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	_cells.clear()
	_label(_stage, Rect2(20, 19, 338, 50), "TRANG PHỤC ĐA SẮC", 27, Color.WHITE)
	_button(_stage, Rect2(368, 18, 88, 54), "TEST", PrototypeQA._toggle, PANEL, "TestTools", 19)
	_button(_stage, Rect2(467, 18, 66, 54), "?", _toggle_guide, PANEL, "GuideButton")
	if in_room:
		_button(_stage, Rect2(541, 18, 78, 54), "ĐÓNG", close, PANEL, "CloseOutfits")
	else:
		_label(_stage, Rect2(539, 23, 84, 43), "ICA", 26, CYAN)
	_wallet = HBoxContainer.new()
	_wallet.position = Vector2(22, 81)
	_wallet.size = Vector2(596, 42)
	_wallet.add_theme_constant_override("separation", 12)
	_stage.add_child(_wallet)
	_wallet_value(GOLD, "%s" % String.num_int64(int(LobbyModule.getInstance().getMyUserInfo().get("gold", 0))))
	_wallet_value(PEARL, "%d Ngọc Trai Đen" % progress.pearl_total())
	_body = Control.new()
	_body.position = Vector2(18, 139)
	_body.size = Vector2(604, 888)
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_stage.add_child(_body)
	if not progress.can_save_progress():
		_label(_body, Rect2(12, 180, 580, 180), "CHƯA ĐỌC ĐƯỢC TIẾN ĐỘ\nDữ liệu gốc đã được giữ lại. Cần khôi phục bản lưu trước khi ghép hoặc trang bị.", 27, YELLOW)
	elif _guide:
		_render_guide()
	else:
		_render_outfits()
	var play_text := "QUAY LẠI BÀN CHƠI" if in_room else "SĂN BOSS / THỬ SKIN"
	_button(_stage, Rect2(18, 1049, 604, 65), play_text, _play, Color("2188b5"), "PlayButton")

func _wallet_value(icon: Texture2D, value: String) -> void:
	var texture := TextureRect.new()
	texture.texture = icon
	texture.custom_minimum_size = Vector2(34, 34)
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallet.add_child(texture)
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 23)
	label.add_theme_color_override("font_color", YELLOW)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wallet.add_child(label)

func _render_outfits() -> void:
	_image(_body, Scope.variant_art("dragon", 0), Rect2(0, 0, 48, 50))
	_label(_body, Rect2(55, 9, 175, 36), "SĂN BOSS  →", 20, YELLOW)
	_image(_body, PEARL, Rect2(222, 7, 35, 35))
	_label(_body, Rect2(266, 9, 338, 36), "NGỌC  →  GHÉP  →  TRANG BỊ", 20, CYAN)
	var entries := Scope.collections()
	var width := (604.0 - (entries.size() - 1) * 8) / entries.size()
	for i in entries.size():
		var entry: Dictionary = entries[i]
		_button(_body, Rect2(i * (width + 8), 60, width, 65), entry["name"], _select_collection.bind(entry["id"]), Color("25658b") if collection == entry["id"] else PANEL, "Collection_" + str(entry["id"]), 20)
	var names: Array = Scope.definition(collection)["variants"]
	width = (604.0 - (names.size() - 1) * 6) / names.size()
	for i in names.size():
		var id := Scope.variant_id(collection, i)
		var state := "✓ " if progress.owns_variant(collection, id) else ""
		_button(_body, Rect2(i * (width + 6), 137, width, 74), state + str(names[i]), _select_variant.bind(i), Color("74588b") if i == variant_index else PANEL, "Variant_%d" % i, 18)
	var hero := _panel(_body, Rect2(0, 224, 604, 234))
	var art := Scope.variant_art(collection, variant_index)
	_image(hero, art, Rect2(5, 5, 274, 222))
	_label(hero, Rect2(290, 12, 299, 59), str(names[variant_index]).to_upper(), 27, YELLOW)
	var variant := _variant()
	var owned: bool = progress.owns_variant(collection, variant)
	var active: bool = progress.equipped_variant(collection) == variant and _base_equipped()
	var state := "ĐANG TRANG BỊ" if active else ("ĐÃ SỞ HỮU" if owned else "CHƯA SỞ HỮU")
	_label(hero, Rect2(291, 80, 296, 32), state, 21, CYAN if owned else Color("b8cbe1"))
	var details := "Thu đủ %d skin ở trên\nđể nhận skin Hàng Hiệu." % progress.board_count() if _prestige() else "Ghép đủ 9 mảnh\nđể nhận trang phục này."
	_label(hero, Rect2(291, 120, 296, 50), details, 19)
	var base_name := "TRANG BỊ SÚNG GỐC" if ItemsManager.getInstance().hasItem(Scope.base_id(collection)) else "SÚNG GỐC · 10.000 VÀNG"
	_button(hero, Rect2(291, 178, 298, 49), base_name, _equip_selected.bind(-1), Color("2b546e"), "EquipBaseButton", 18)
	if _prestige():
		_render_prestige()
	else:
		_render_board(art)
	var message := _notice if not _notice.is_empty() else _next_step()
	_label(_body, Rect2(4, 757, 596, 54), message, 20, CYAN)
	var primary := _primary_label()
	var button := _button(_body, Rect2(0, 819, 604, 65), primary, primary_action, Color("edb340"), "PrimaryAction", 24)
	button.add_theme_color_override("font_color", INK)
	button.disabled = _primary_disabled()

func _next_step() -> String:
	if progress.owns_variant(collection, _variant()):
		return "Skin đang trang bị. Vào bàn để thử hoạt ảnh và màu đạn." if progress.equipped_variant(collection) == _variant() and _base_equipped() else "Skin đã sẵn sàng. Nhấn TRANG BỊ, rồi vào bàn chơi."
	if not _prestige() and progress.is_complete(_variant()):
		return "Đã đủ 9 mảnh! Nhấn NHẬN & TRANG BỊ bên dưới."
	if progress.pearl_total() <= 0:
		return "BẮT ĐẦU: Nhấn SĂN BOSS bên dưới để kiếm Ngọc Trai Đen."
	return "Chạm ô chưa mở → nhấn GHÉP. Đủ 9 mảnh sẽ nhận skin."

func _render_board(art: Texture2D) -> void:
	var board := _variant()
	_label(_body, Rect2(4, 466, 596, 43), "BÀN GHÉP · %d / 9 MẢNH" % progress.count_pieces(board), 25, Color.WHITE)
	if selected_piece < 0 or progress.has_piece(board, selected_piece):
		selected_piece = _next_piece()
	var grid := GridContainer.new()
	grid.name = "PieceGrid"
	grid.columns = 3
	grid.position = Vector2(0, 516)
	grid.size = Vector2(604, 228)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_body.add_child(grid)
	for piece in 9:
		var tile := Button.new()
		tile.name = "Piece_%d" % piece
		tile.custom_minimum_size = Vector2(196, 70)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var open: bool = progress.has_piece(board, piece)
		var color: Color = [Color("246342"), Color("63428c"), Color("a16e22")][piece / 3]
		tile.add_theme_stylebox_override("normal", _style(color, YELLOW if selected_piece == piece else color.lightened(.18)))
		tile.add_theme_stylebox_override("hover", _style(color.lightened(.17), YELLOW))
		tile.pressed.connect(_select_piece.bind(piece))
		grid.add_child(tile)
		_cells.append(tile)
		if open and art:
			var crop := AtlasTexture.new()
			crop.atlas = art
			var cell := art.get_size() / 3.0
			crop.region = Rect2(Vector2(piece % 3, piece / 3) * cell, cell)
			_image(tile, crop, Rect2(3, 3, 190, 64))
			_label(tile, Rect2(156, 1, 37, 40), "✓", 27, YELLOW)
		else:
			_image(tile, BACKS[piece / 3], Rect2(5, 5, 48, 58))
			_label(tile, Rect2(56, 4, 135, 60), "Ô %d%s" % [piece + 1, " · CHỌN" if selected_piece == piece else ""], 19)

func _render_prestige() -> void:
	_label(_body, Rect2(8, 478, 588, 55), "BỘ SƯU TẬP · %d / %d SKIN" % [progress.count_claimed(), progress.board_count()], 27, YELLOW)
	for i in progress.board_count():
		var name: String = Scope.definition(collection)["variants"][i]
		var text := ("✓ " if progress.is_claimed(i) else "○ ") + name
		_button(_body, Rect2(12, 547 + i * 48, 580, 42), text, _select_variant.bind(i), PANEL, "PrestigeGoal_%d" % i, 20)

func _variant() -> int:
	return Scope.variant_id(collection, variant_index)

func _prestige() -> bool:
	return variant_index == Scope.variant_count(collection) - 1

func _next_piece() -> int:
	for piece in 9:
		if not progress.has_piece(_variant(), piece):
			return piece
	return -1

func _primary_label() -> String:
	if progress.owns_variant(collection, _variant()):
		return "ĐANG TRANG BỊ" if progress.equipped_variant(collection) == _variant() and _base_equipped() else "TRANG BỊ SKIN NÀY"
	if _prestige():
		return "NHẬN & TRANG BỊ HÀNG HIỆU" if progress.count_claimed() == progress.board_count() else "THU ĐỦ BỘ ĐỂ MỞ HÀNG HIỆU"
	if progress.is_complete(_variant()):
		return "NHẬN & TRANG BỊ SKIN"
	if selected_piece < 0:
		return "CHỌN MẢNH CẦN GHÉP"
	var color := selected_piece / 3
	return "GHÉP · %d NGỌC · %d%%" % [progress.forge_cost(_variant(), color), progress.forge_chance(_variant(), color)]

func _primary_disabled() -> bool:
	if not Net.getIsLoggedIn() or _busy:
		return true
	if progress.owns_variant(collection, _variant()):
		return progress.equipped_variant(collection) == _variant() and _base_equipped()
	if _prestige():
		return progress.count_claimed() != progress.board_count()
	if progress.is_complete(_variant()):
		return false
	return selected_piece < 0 or progress.pearl_total() < progress.forge_cost(_variant(), selected_piece / 3)

func _base_equipped() -> bool:
	var item := ItemSet.getMine().getGunSkin()
	return item != null and item.getId() == Scope.base_id(collection)

func primary_action() -> void:
	if _busy or _primary_disabled():
		return
	if progress.owns_variant(collection, _variant()):
		_equip_selected(_variant())
		return
	if _prestige() or progress.is_complete(_variant()):
		if not ItemsManager.getInstance().hasItem(Scope.base_id(collection)):
			_notice = "Cần súng gốc. Nhấn SÚNG GỐC để mua và trang bị."
			_render()
			return
		var claimed: bool = progress.claim_prestige() if _prestige() else progress.claim_skin(_variant())
		if claimed:
			_equip_selected(_variant())
		else:
			_notice = "Chưa lưu được lần nhận skin. Tiến độ được giữ nguyên."
			_render()
		return
	_busy = true
	var target := _cells[selected_piece]
	var request_id := "qa-ui-%d-%d" % [Time.get_ticks_usec(), get_instance_id()]
	var result: int = progress.forge_piece(_variant(), selected_piece / 3, request_id, selected_piece)
	if result == Progress.FORGE_UNAVAILABLE:
		_busy = false
		_notice = "Ô đã mở hoặc không đủ ngọc. Chọn lại ô chưa mở nhé."
		_render()
		return
	await _forge_effect(target)
	_busy = false
	_notice = "GHÉP THÀNH CÔNG! %d / 9 mảnh." % progress.count_pieces(_variant()) if result >= 0 else "Chưa ghép được. Lượt sau tiếp tục cộng bảo hiểm."
	_render()

func _forge_effect(target: Button) -> void:
	var effect := Control.new()
	effect.name = "ForgeEffect"
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect.z_index = 30
	_stage.add_child(effect)
	var finish: Vector2 = _stage.get_global_transform().affine_inverse() * target.get_global_rect().get_center()
	for i in 7:
		var pearl := _image(effect, PEARL, Rect2(0, 0, 34, 34))
		var start := Vector2(539 + (i % 3) * 14, 91 + (i / 3) * 8)
		var control := Vector2(260 - i * 12, 290 + i * 16)
		var tween := create_tween()
		tween.tween_interval(i * .045)
		tween.tween_method(func(t: float): pearl.position = start * pow(1.0-t, 2) + control * 2.0*(1.0-t)*t + (finish-Vector2(17,17))*t*t, 0.0, 1.0, .43)
		tween.tween_callback(pearl.hide)
	await get_tree().create_timer(.72).timeout
	for texture in [RING, FLASH]:
		var burst := _image(effect, texture, Rect2(finish-Vector2(158,158), Vector2(316,316)))
		var material := ShaderMaterial.new()
		material.shader = LIGHT
		burst.material = material
		burst.pivot_offset = burst.size * .5
		burst.scale = Vector2.ONE * .35
		var tween := create_tween().set_parallel()
		tween.tween_property(burst, "scale", Vector2.ONE * 1.35, .38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(burst, "modulate:a", 0.0, .43)
	await get_tree().create_timer(.46).timeout
	effect.queue_free()

func _select_collection(id: String) -> void:
	if _busy or not Scope.contains(id):
		return
	collection = id
	variant_index = 0
	selected_piece = -1
	_notice = ""
	progress.select_collection(id)
	_render()

func _select_variant(index: int) -> void:
	if _busy:
		return
	variant_index = index
	selected_piece = -1
	_notice = ""
	_render()

func _select_piece(piece: int) -> void:
	if _busy:
		return
	if progress.has_piece(_variant(), piece):
		_notice = "Mảnh này đã mở, không cần ghép lại."
	else:
		selected_piece = piece
		_notice = "Ghép ô %d. Thành công thì mảnh được mở; chưa trúng vẫn cộng bảo hiểm." % (piece + 1)
	_render()

func _equip_selected(variant: int) -> void:
	if _busy:
		return
	_pending_variant = variant
	_pending_equip = true
	_costume_changed = false
	if not ItemsManager.getInstance().hasItem(Scope.base_id(collection)):
		_busy = true
		_previous_costume.clear()
		if not PrototypeQA._send("buy", int(Scope.definition(collection)["base_id"])):
			_finish_equipment(false, "Chưa kết nối được server. Hãy thử lại.")
		else:
			_equip_serial += 1
			_start_equipment_timeout(_equip_serial)
		return
	_submit_equipment()

func _submit_equipment() -> void:
	_busy = true
	_previous_costume.clear()
	for id in ["dragon", "carrot", "swords", "duck", "trickster"]:
		var variant: int = progress.equipped_variant(id)
		if variant >= 0:
			_previous_costume[id] = variant
	var saved: bool = progress.clear_equipped_variants() if _pending_variant < 0 else progress.equip_variant(collection, _pending_variant)
	if not saved:
		_finish_equipment(false, "Chưa lưu được trang phục. Hãy thử lại.")
		return
	_costume_changed = true
	var base := ItemsManager.getInstance().getItemInventory(Scope.base_id(collection))
	ItemSet.getMine().setGunSkin(base)
	_equip_serial += 1
	var serial := _equip_serial
	InventoryNetworkHandler.getInstance().sendEquipRequest(ItemSet.getMine().getItemIds())
	_start_equipment_timeout(serial)

func _start_equipment_timeout(serial: int) -> void:
	get_tree().create_timer(8.0).timeout.connect(func():
		if is_instance_valid(self) and _pending_equip and serial == _equip_serial:
			LobbyModule.getInstance().sendUpdateInventory()
			_finish_equipment(false, "Mất kết nối lúc trang bị. Đang đồng bộ lại túi đồ."))

func _on_qa_reply(action: String, ok: bool) -> void:
	if action != "buy" or not _pending_equip:
		return
	if ok:
		_submit_equipment()
	else:
		_finish_equipment(false, "Chưa mua được súng gốc. Kiểm tra vàng hoặc dùng CHEAT.")

func _on_equipment_result(ok: bool) -> void:
	if _pending_equip:
		_finish_equipment(ok, "Đã trang bị. Vào bàn để thử hoạt ảnh và màu đạn." if ok else "Server chưa chấp nhận trang phục. Đã khôi phục lựa chọn trước.")

func _finish_equipment(ok: bool, message: String) -> void:
	if not ok and _costume_changed:
		progress.clear_equipped_variants()
		for id in _previous_costume:
			progress.equip_variant(id, _previous_costume[id])
	_pending_equip = false
	_costume_changed = false
	_busy = false
	_notice = message
	_render()

func _toggle_guide() -> void:
	if not _busy:
		_guide = not _guide
		_render()

func _render_guide() -> void:
	_label(_body, Rect2(12, 8, 580, 64), "SĂN BOSS → GHÉP → TRANG BỊ", 28, YELLOW)
	var steps := [
		["1 · SĂN BOSS", "Vào bàn và bắn cá, hạ boss để nhận Ngọc Trai Đen.", Scope.variant_art("dragon", 0)],
		["2 · GHÉP ĐỦ 9 MẢNH", "Chọn nhân vật, chọn skin, chạm ô chưa mở rồi nhấn GHÉP. Xem trước số ngọc và tỷ lệ.", PEARL],
		["3 · NHẬN & TRANG BỊ", "Đủ 9 mảnh, nhấn NHẬN & TRANG BỊ. Quay lại bàn để thấy skin và hoạt ảnh mới.", Scope.variant_art(collection, variant_index)],
	]
	for i in steps.size():
		var card := _panel(_body, Rect2(0, 96 + i * 218, 604, 198))
		_image(card, steps[i][2], Rect2(14, 15, 146, 163))
		_label(card, Rect2(177, 17, 410, 49), steps[i][0], 25, YELLOW)
		_label(card, Rect2(177, 71, 410, 112), steps[i][1], 23)
	_button(_body, Rect2(0, 791, 604, 74), "ĐÃ HIỂU · CHỌN SKIN", _toggle_guide, Color("2188b5"), "GuideDone")

func _play() -> void:
	if _busy:
		return
	PrototypeQA.selected_collection = collection
	PrototypeQA.selected_variant = variant_index
	if in_room:
		close()
	else:
		PrototypeQA._join_room()

func close() -> void:
	if _busy:
		return
	if get_parent() is CanvasLayer:
		get_parent().queue_free()
	else:
		queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _guide:
			_toggle_guide()
		elif in_room:
			close()

func _style(color: Color, border := Color("3d6889")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style

func _panel(parent: Node, rect: Rect2) -> Panel:
	var node := Panel.new()
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", _style(PANEL))
	parent.add_child(node)
	return node

func _label(parent: Node, rect: Rect2, text: String, font_size := 22, color := Color("dbe9ff")) -> Label:
	var node := Label.new()
	node.position = rect.position
	node.size = rect.size
	node.text = text
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	parent.add_child(node)
	return node

func _button(parent: Node, rect: Rect2, text: String, action: Callable, color := PANEL, node_name := "", font_size := 23) -> Button:
	var node := Button.new()
	node.position = rect.position
	node.size = rect.size
	node.text = text
	if not node_name.is_empty():
		node.name = node_name
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_stylebox_override("normal", _style(color))
	node.add_theme_stylebox_override("hover", _style(color.lightened(.13), YELLOW))
	node.add_theme_stylebox_override("pressed", _style(color.darkened(.15), YELLOW))
	node.pressed.connect(action)
	parent.add_child(node)
	return node

func _image(parent: Node, texture: Texture2D, rect: Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.position = rect.position
	node.size = rect.size
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node
