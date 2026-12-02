extends CanvasLayer

const QA_COMMAND := 32700
const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const FONT := preload("res://assets/markets/vn/fonts/font_default_bold.ttf")
var player_id := 0
var native_cookie := ""
var _root: Control
var _panel: PanelContainer
var _message: Label
var _handler: RootNetworkHandler
var _session_loading := false
var _session_ready := false
var _last_login: WeakRef
var _temporary_session := OS.get_cmdline_user_args().has("--qa-verification")
var _guide_preview_opened := false
var _cheat_button: Button
var _seal_preview := false
var _wardrobe_preview := false

func enabled() -> bool:
	return not GC.PROTOTYPE_SERVER.is_empty()

func inventory_test_skins() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://protocol/skin_test_catalog.json"))
	var by_collection := {}
	for collection in data.get("collections",[]):
		by_collection[collection["id"]] = collection
	var manager := ItemsManager.getInstance()
	var equipped: Array = ItemSet.getMine().getItemIds()
	var result := []
	for name in ["dragon","carrot","swords","duck","trickster"]:  # the three playtest guns first, then the two locked ones
		var collection: Dictionary = by_collection[name]
		var ids: Array = [int(collection["base_id"])]
		ids.append_array(collection.get("aliases",[]))
		var chosen: int = ids[0]
		for id in ids:
			if equipped.has(id):
				chosen = id
				break
			if not manager.hasItem(chosen) and manager.hasItem(id):
				chosen = id
		var item := manager.getItemInventory(chosen)
		result.append(item if item else ItemData.create(chosen, 0, -1))  # not owned: still listed, locked
	result.append_array(inventory_test_accessories())
	return result

## Every wing and bullet trail of the game, to try on: owned ones first, the rest after (amount 0 = not owned).
func inventory_test_accessories() -> Array:
	var manager := ItemsManager.getInstance()
	var result := []
	var accessory_ids: Array = []
	for path in [Wings.LAYOUT_PATH, Bullet.TRAIL_CONFIG]:
		if FileAccess.file_exists(path):
			var table = JSON.parse_string(FileAccess.get_file_as_string(path))
			if table is Dictionary:
				for key in table:
					if not accessory_ids.has(int(key)):
						accessory_ids.append(int(key))
	for id in [ItemConstants.ITEM_ID.EVENT_RAINBOW, ItemConstants.ITEM_ID.EVENT_SUN]:
		if not accessory_ids.has(id):
			accessory_ids.append(id)
	var owned: Array = []
	var others: Array = []
	for id in accessory_ids:
		if manager.getItemConfig(id) == null:
			continue
		var accessory := manager.getItemInventory(id)
		if accessory and manager.hasItem(id):
			owned.append(accessory)
		else:
			others.append(ItemData.create(id, 0, -1))
	result.append_array(owned)
	result.append_array(others)
	return result

func http_url() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("window.location.origin", true))
	return GC.PROTOTYPE_SERVER if GC.PROTOTYPE_SERVER != "auto" else "http://127.0.0.1:8789"

func socket_url() -> String:
	return http_url().replace("https://", "wss://").replace("http://", "ws://").trim_suffix("/") + "/prototype-socket"

func _ready() -> void:
	if not enabled():
		return
	if not OS.has_feature("web") and not _temporary_session:
		var session := ConfigFile.new()
		if session.load("user://qa_guest_session.cfg") == OK:
			native_cookie = str(session.get_value("guest", "cookie", ""))
	layer = 110
	_handler = QaHandler.new()
	Net.addHandler(_handler)
	DebugOverlay.hide()
	_build_ui()
	if OS.has_feature("web"):
		_seal_preview = bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('skin-seal') === '1'",true))
		_wardrobe_preview = bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('skin-collection') === '1'",true))
		if _seal_preview or _wardrobe_preview or bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('skin-guide') === '1'", true)):
			ScreenMgr.screen_changed.connect(_preview_touch_guide)

func refresh_test_controls() -> void:
	if not is_instance_valid(_cheat_button):
		return
	var board_open := false
	for ui in get_tree().get_nodes_in_group("qa_skin_ui"):
		if ui._root.is_visible_in_tree() and (is_instance_valid(ui._seal_board) or (is_instance_valid(ui._wardrobe) and ui._wardrobe.visible)):
			board_open = true
	_cheat_button.visible = not board_open
	if board_open:
		_panel.hide()

func _preview_touch_guide(id: int) -> void:
	if id != ScreenMgr.SCREEN_ID.LOBBY or _guide_preview_opened:
		return
	_guide_preview_opened = true
	var screen := ScreenMgr.getCurrScreen()
	if not screen.is_node_ready():
		await screen.ready
	if ScreenMgr.getCurrScreen() != screen:
		return
	var entry = load("res://scenes/event/skin_puzzle_demo/lobby_icon.gd")
	entry.open_collection_shop()
	var catalog := screen.get_node_or_null("SkinPuzzleCatalog")
	if catalog:
		var guide = load("res://scenes/event/skin_puzzle_demo/touch_guide.gd")
		if _wardrobe_preview:
			guide.session(catalog._progress).active = false
			catalog._show_wardrobe()
		elif _seal_preview:
			guide.session(catalog._progress).active = false
			var variant := Progress.BOARD_COUNT if bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('skin-final') === '1'",true)) else 0
			catalog._open_collection("carrot",variant,true)
		else:
			guide.restart(catalog, true)

func start_guest(login: Node) -> void:
	_last_login = weakref(login)
	if _session_loading:
		return
	if not _session_ready:
		_session_loading = true
		var request := HTTPRequest.new()
		request.timeout = 12
		add_child(request)
		var headers := PackedStringArray()
		if not native_cookie.is_empty() and not OS.has_feature("web"):
			headers.append("Cookie: " + native_cookie)
		var err := request.request(http_url() + "/api/qa/session", headers)
		if err != OK:
			_session_loading = false
			request.queue_free()
			_show_message("Chưa nối được server thử. Bấm CHƠI THỬ NGAY để thử lại.")
			return
		var result: Array = await request.request_completed
		_session_loading = false
		if int(result[1]) != 200:
			request.queue_free()
			_show_message("Server thử chưa sẵn sàng. Bạn thử lại nhé.")
			return
		var data = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
		if not data is Dictionary or not data.get("player") is Dictionary:
			request.queue_free()
			return
		player_id = int(data["player"].get("id", 0))
		for header in result[2]:
			if str(header).to_lower().begins_with("set-cookie:"):
				native_cookie = str(header).split(":", true, 1)[1].strip_edges().split(";")[0]
		request.queue_free()
		_session_ready = player_id > 0
		if _session_ready and not OS.has_feature("web") and not _temporary_session:
			var session := ConfigFile.new()
			session.set_value("guest", "cookie", native_cookie)
			session.save("user://qa_guest_session.cfg")
	if _session_ready and is_instance_valid(login):
		LoginManager.loginWithID(player_id)

const CHEAT_POSITION_FILE := "user://qa_cheat_button.cfg"
const CHEAT_DEFAULT_POSITION := Vector2(542, 590)  # right edge, mid height: clear of the back / close / delete buttons and the tabs
var _cheat_pressing := false
var _cheat_dragged := false
var _cheat_grab := Vector2.ZERO

## The CHEAT button can be dragged anywhere (it kept covering the close / delete buttons of the game's screens);
## the spot is remembered.
func _load_cheat_position() -> Vector2:
	var file := ConfigFile.new()
	if file.load(CHEAT_POSITION_FILE) == OK:
		return Vector2(float(file.get_value("button", "x", CHEAT_DEFAULT_POSITION.x)), float(file.get_value("button", "y", CHEAT_DEFAULT_POSITION.y)))
	return CHEAT_DEFAULT_POSITION

func _on_cheat_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_cheat_pressing = event.pressed
		if event.pressed:
			_cheat_dragged = false
			_cheat_grab = _cheat_button.get_local_mouse_position()
		elif _cheat_dragged:
			var file := ConfigFile.new()
			file.set_value("button", "x", _cheat_button.position.x)
			file.set_value("button", "y", _cheat_button.position.y)
			file.save(CHEAT_POSITION_FILE)
	elif event is InputEventMouseMotion and _cheat_pressing:
		var target := _root.get_local_mouse_position() - _cheat_grab
		if not _cheat_dragged and target.distance_to(_cheat_button.position) < 6.0:
			return
		_cheat_dragged = true
		var limit := _root.size - _cheat_button.size
		_cheat_button.position = Vector2(clampf(target.x, 0.0, limit.x), clampf(target.y, 0.0, limit.y))

func _on_cheat_pressed() -> void:
	if _cheat_dragged:  # releasing after a drag is not a tap
		_cheat_dragged = false
		return
	_toggle()

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_theme_font_override("font", FONT)
	add_child(_root)
	var button := Button.new()
	_cheat_button = button
	button.text = "CHEAT"
	button.size = Vector2(92, 40)
	button.position = _load_cheat_position()
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(_on_cheat_pressed)
	button.gui_input.connect(_on_cheat_input)
	button.tooltip_text = "Kéo để đổi chỗ"
	_root.add_child(button)
	_panel = PanelContainer.new()
	_panel.position = Vector2(42, 190)
	_panel.size = Vector2(556, 850)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("14274bf5")
	style.border_color = Color("ffce60")
	style.set_border_width_all(3)
	style.set_corner_radius_all(18)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	var title := Label.new()
	title.text = "BẢN TEST RIÊNG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("ffda71"))
	title.add_theme_font_size_override("font_size", 28)
	col.add_child(title)
	# only what the skin feature needs: pearls, gold (to exchange for pearls), and the boss that drops pearls
	_add_button(col, "+1.000 NGỌC TRAI ĐEN", _send.bind("pearls", 0))
	_add_button(col, "+1 TRIỆU VÀNG", _send.bind("gold", 0))
	_add_button(col, "GỌI BOSS TRONG BÀN", _send.bind("boss", 0))
	_add_button(col, "HẠ BOSS THỬ ĐỂ KIỂM TRA THƯỞNG", _send.bind("defeat_boss", 0))
	_add_sound_picker(col)
	_style_cheat_button(_add_button(col, "VÀO BÀN CHƠI", _join_room), Color("#2f8f3a"), Color("#8dec7a"))
	_style_cheat_button(_add_button(col, "ĐÓNG", _panel.hide), Color("#a83232"), Color("#ff9a8a"))
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(500, 38)
	_message.add_theme_font_size_override("font_size", 17)
	_message.text = "Thêm ngọc trai hoặc vàng, vào bàn rồi gọi boss để nhận ngọc. Tài nguyên thử, không liên quan game thật."
	col.add_child(_message)
	col.move_child(_message,1)
	_panel.hide()

func _add_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(500, 43)
	button.add_theme_font_size_override("font_size", 20)
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button

## "ÂM THANH GHÉP": tap an option to hear it and make it the sound used when forging (success / miss).
func _add_sound_picker(col: Node) -> void:
	var Sounds := preload("res://scenes/event/skin_puzzle_demo/forge_sounds.gd")
	for group in [["ÂM THANH GHÉP THÀNH CÔNG", Sounds.SUCCESS, true], ["ÂM THANH GHÉP HỤT", Sounds.FAIL, false]]:
		var title := Label.new()
		title.text = group[0]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 20)
		col.add_child(title)
		var buttons: Array[Button] = []
		var options: Array = group[1]
		var is_success: bool = group[2]
		var current: int = Sounds.success_index() if is_success else Sounds.fail_index()
		for index in options.size():
			var button := _add_button(col, options[index][0], Callable())
			button.pressed.connect(func():
				if is_success:
					Sounds.choose_success(index)
					Sounds.play_success(5)
				else:
					Sounds.choose_fail(index)
					Sounds.play_fail()
				for other in buttons.size():
					_style_cheat_button(buttons[other], Color("#caa13a") if other == index else Color("#27406f"), Color("#ffe9a0") if other == index else Color("#6f95c9")))
			buttons.append(button)
			_style_cheat_button(button, Color("#caa13a") if index == current else Color("#27406f"), Color("#ffe9a0") if index == current else Color("#6f95c9"))

func _style_cheat_button(button: Button, fill: Color, border: Color) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fill.lightened(0.15) if state == "hover" else fill
		style.border_color = border
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, style)

func _toggle() -> void:
	_panel.visible = not _panel.visible

func open_resources() -> void:
	if enabled():
		_panel.show()

func _join_room() -> void:
	_panel.hide()
	RoomModule.getInstance().sendIngameJoinRoom()

func _send(action: String, value: int) -> void:
	if not Net.getIsLoggedIn():
		_show_message("Đang vào server thử, bạn chờ một chút nhé.")
		return
	Net.sendPacket(QaRequest.new(action, value))

func _show_message(text: String) -> void:
	if is_instance_valid(_message):
		_message.text = text

func receive_reply(data: PackedByteArray) -> void:
	var p := InPacket.new(data)
	var reply = JSON.parse_string(p.getString())
	if not reply is Dictionary:
		return
	_show_message(str(reply.get("message", "Đã cập nhật")))
	var pearls := int(reply.get("pearls", 0))
	if pearls > 0:
		Progress.shared().add_universal_pearls(pearls, "QA Cheat")

class QaRequest extends OutPacket:
	var action := ""
	var value := 0
	func _init(a: String, v: int) -> void:
		action = a
		value = v
		super(32700)
	func writeData() -> void:
		putString(action)
		putInt(value)

class QaHandler extends RootNetworkHandler:
	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		if id != 32700:
			return false
		PrototypeQA.receive_reply(data)
		return true
