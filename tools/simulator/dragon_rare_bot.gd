extends Node

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const PuzzleScene := preload("res://scenes/event/skin_puzzle_demo/card_demo.tscn")
const TARGET := 1
const SKIN_NAME := "Rồng Thiên Nhiên"
const OUTPUT_DIR := "user://dragon_rare_bot"
const FRAME_BATCH := 12
const MAX_ATTEMPTS := 80

var _progress: Progress
var _catalog: CanvasLayer
var _board: CanvasLayer
var _file_prefix: String
var _started_at: int
var _bosses := 0
var _attempts := 0
var _misses := 0
var _spent := 0
var _opened_base := false
var _run_steps: Array[Dictionary] = []


func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	_started_at = Time.get_ticks_msec()
	get_window().title = "ICA (BOT) · Rồng Thiên Nhiên"
	var path := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		push_error("Không tạo được thư mục lưu dữ liệu riêng của bot.")
		return
	_file_prefix = "%s/%d-%d" % [OUTPUT_DIR, int(Time.get_unix_time_from_system()), OS.get_process_id()]
	_progress = Progress.new(_file_prefix + ".cfg")
	_run.call_deferred()


func _run() -> void:
	_step("Bắt đầu với 0 ngọc, 0/9 mảnh")
	if _progress.pearl_total() != 0 or _progress.count_pieces(TARGET) != 0:
		_finish("Tiến độ thử không trống.")
		return
	var intro := PuzzleScene.instantiate()
	intro.intro_only = true
	add_child(intro)
	await get_tree().create_timer(0.85).timeout
	if not _press(_find_button(intro._intro, "Đã hiểu")):
		_finish("Không mở được màn giới thiệu.")
		return
	await get_tree().process_frame

	_catalog = PuzzleScene.instantiate()
	_catalog.catalog_only = true
	_catalog.room_progress = _progress
	add_child(_catalog)
	await get_tree().process_frame
	if not await _choose_row(_catalog._stage, "Rồng", "Xem bộ skin Rồng"):
		_finish("Không mở được bộ skin Rồng.")
		return
	await get_tree().process_frame
	if not await _choose_row(_catalog._gun_skin_preview, SKIN_NAME, "Nâng cấp"):
		_finish("Không vào được bàn ghép của Rồng Thiên Nhiên.")
		return
	for child in _catalog.get_children():
		if child is CanvasLayer and child.get("requested_variant") == TARGET:
			_board = child
			break
	if not is_instance_valid(_board) or _board._variant != TARGET:
		_finish("Bàn ghép đang mở không phải skin Hiếm.")
		return

	for slot in Progress.PIECE_COUNT:
		var error: String = await _open_piece(slot)
		if not error.is_empty():
			_finish(error)
			return
	var claim_error: String = await _claim()
	if not claim_error.is_empty():
		_finish(claim_error)
		return

	var reloaded := Progress.new(_file_prefix + ".cfg")
	if reloaded.count_pieces(TARGET) != Progress.PIECE_COUNT or not reloaded.owns_variant("dragon", TARGET):
		_finish("Quyền sở hữu chưa được lưu vào tiến độ của bot.")
		return
	_step("Đã sở hữu Rồng Thiên Nhiên · 9/9 mảnh")
	_board.queue_free()
	await get_tree().process_frame
	_catalog._close_gun_skin_preview()
	_catalog._show_wardrobe()
	for child in _catalog._wardrobe.get_children():
		if child is HBoxContainer:
			var rare_tab := child.get_child(TARGET) as Button
			rare_tab.button_pressed = true
			_press(rare_tab)
			break
	await _snapshot("-bo-suu-tap.png")
	_finish()


func _open_piece(slot: int) -> String:
	var color := floori(float(slot) / Progress.PIECES_PER_COLOR)
	while not _progress.has_piece(TARGET, slot):
		if _attempts >= MAX_ATTEMPTS:
			return "Đã chạm giới hạn an toàn của lượt chạy thử."
		var cost := _progress.forge_cost(TARGET, color)
		if _progress.pearl_total() < cost:
			if _board._forge_panel.visible and not _press(_find_button(_board._forge_window, "×")):
				return "Không đóng được cửa sổ ghép để kiếm ngọc."
			var needed := cost - _progress.pearl_total()
			_step("Săn thử %d boss để đủ ngọc cho mảnh %d/9" % [needed, slot + 1])
			for catch_index in needed:
				if not _press(_board._next):
					return "Nút Săn thử 1 boss không khả dụng."
				_bosses += 1
				if (catch_index + 1) % FRAME_BATCH == 0:
					await get_tree().process_frame
			if _progress.pearl_total() < cost:
				return "Lượt săn thử không cộng đủ ngọc."
		if not _board._forge_panel.visible and not _press(_board._piece_buttons[slot]):
			return "Không mở được ô ghép %d." % (slot + 1)
		if not await _wait_for_button(_board._forge_action):
			return "Không thể bấm Ghép ở mảnh %d." % (slot + 1)
		var before := _progress.pearl_total()
		_press(_board._forge_action)
		var used := before - _progress.pearl_total()
		if used != cost:
			return "Lượt ghép không lưu đúng phí."
		_attempts += 1
		_spent += used
		var success := _progress.has_piece(TARGET, slot)
		_step(("Ghép được mảnh %d/9" if success else "Ghép trượt mảnh %d/9") % (slot + 1))
		if success:
			if slot < Progress.PIECE_COUNT - 1 and not await _wait_for_button(_board._piece_buttons[slot + 1]):
				return "Hiệu ứng ghép chưa kết thúc."
		else:
			_misses += 1
			while _board._forge_breaking:
				await get_tree().process_frame
	return ""


func _claim() -> String:
	var deadline := Time.get_ticks_msec() + 8000
	while _board._busy and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if _board._busy:
		return "Hiệu ứng hoàn thành bảng chưa kết thúc."
	if not _progress.has_base_skin("dragon"):
		if not await _wait_for_button(_board._base_button):
			return "Không hiện nút Mở Skin Gốc."
		_step("Mở Skin Gốc qua xác nhận mô phỏng")
		_press(_board._base_button)
		await get_tree().process_frame
		_press(_board._purchase.get_ok_button())
		_opened_base = _progress.has_base_skin("dragon")
		if not _opened_base:
			return "Không mở được Skin Gốc trong bản thử."
	if not _board._reward.visible:
		if not await _wait_for_button(_board._collect):
			return "Không hiện nút mở phần thưởng."
		_press(_board._collect)
	if not await _wait_for_button(_board._reward_claim):
		return "Không hiện nút Nhận quà."
	if _board._reward_title.text != SKIN_NAME.to_upper():
		return "Màn nhận thưởng đang hiển thị nhầm skin."
	await _snapshot("-nhan-skin.png")
	_press(_board._reward_claim)
	return "" if _progress.owns_variant("dragon", TARGET) else "Bấm nhận nhưng chưa có quyền sở hữu skin."


func _choose_row(stage: Control, title: String, action: String) -> bool:
	for node in stage.get_children():
		if node is not ScrollContainer:
			continue
		for row in node.get_child(0).get_children():
			for child in row.get_children():
				if child is Label and child.text == title:
					node.ensure_control_visible(row)
					await get_tree().process_frame
					return _press(_find_button(row, action))
	return false


func _find_button(parent: Node, label: String) -> Button:
	for child in parent.get_children():
		if child is Button and (child.text == label or child.accessibility_name == label):
			return child
	return null


func _press(button: BaseButton) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	button.pressed.emit()
	return true


func _wait_for_button(button: BaseButton) -> bool:
	var deadline := Time.get_ticks_msec() + 8000
	while is_instance_valid(button) and Time.get_ticks_msec() < deadline:
		if button.is_visible_in_tree() and not button.disabled:
			return true
		await get_tree().process_frame
	return false


func _step(message: String) -> void:
	var elapsed_ms := Time.get_ticks_msec() - _started_at
	_run_steps.append({"elapsed_ms": elapsed_ms, "message": message})
	print("[Rồng bot] ", message)


func _snapshot(suffix: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_file_prefix + suffix)


func _finish(error := "") -> void:
	var result := {
		"target": SKIN_NAME,
		"completed": error.is_empty(),
		"error": error,
		"pieces": _progress.count_pieces(TARGET),
		"bosses_simulated": _bosses,
		"forge_attempts": _attempts,
		"forge_misses": _misses,
		"pearls_spent": _spent,
		"pearls_left": _progress.pearl_total(),
		"base_opened_in_demo": _opened_base,
		"elapsed_ms": Time.get_ticks_msec() - _started_at,
		"steps": _run_steps,
	}
	var path := _file_prefix + ".json"
	var report := FileAccess.open(path, FileAccess.WRITE)
	if report:
		report.store_string(JSON.stringify(result, "\t"))
		report.close()
	else:
		push_error("Không ghi được báo cáo lượt chạy bot.")
	print("[Rồng bot] Báo cáo: ", ProjectSettings.globalize_path(path))
	if error.is_empty():
		get_window().title = "ICA (BOT) · Đã nhận Rồng Thiên Nhiên"
		print("[Rồng bot] HOÀN THÀNH · %d lượt ghép, %d trượt, %d ngọc" % [_attempts, _misses, _spent])
	else:
		get_window().title = "ICA (BOT) · Lượt thử dừng lại"
		push_error("[Rồng bot] " + error)
