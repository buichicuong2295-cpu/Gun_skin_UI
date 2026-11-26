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
	for name in ["duck","swords","carrot","trickster","dragon"]:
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
		if item:
			result.append(item)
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

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_theme_font_override("font", FONT)
	add_child(_root)
	var button := Button.new()
	_cheat_button = button
	button.text = "CHEAT"
	button.position = Vector2(500, 125)
	button.size = Vector2(124, 50)
	button.add_theme_font_size_override("font_size", 23)
	button.pressed.connect(_toggle)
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
	_add_button(col, "CHUẨN BỊ TEST ĐẦY ĐỦ", _send.bind("kit", 0))
	_add_button(col, "+5.000 VỎ SÒ & 50 MỖI ITEM", _send.bind("supplies", 0))
	_add_button(col, "+1 TRIỆU VÀNG", _send.bind("gold", 0))
	_add_button(col, "+10.000 KIM CƯƠNG", _send.bind("ticket", 0))
	_add_button(col, "+1.000 NGỌC TRAI ĐEN", _send.bind("pearls", 0))
	_add_button(col, "CẤP ĐỦ SÚNG GỐC ĐỂ TEST", _send.bind("bases", 0))
	_add_button(col, "GỌI BOSS TRONG BÀN", _send.bind("boss", 0))
	_add_button(col, "HẠ BOSS THỬ ĐỂ KIỂM TRA THƯỞNG", _send.bind("defeat_boss", 0))
	var shop := Label.new()
	shop.text = "MUA SÚNG / SKIN GỐC • 10.000 VÀNG"
	shop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop.add_theme_font_size_override("font_size", 20)
	col.add_child(shop)
	for item in [[20997,"Rồng Toothless"],[31017,"Ca Sĩ Nhí"],[30050,"Thần Kiếm"],[30093,"Vịt Vàng"],[20992,"Kẻ Lật Kèo"]]:
		_add_button(col, str(item[1]), _send.bind("buy", int(item[0])))
	_add_button(col, "VÀO BÀN CHƠI", _join_room)
	_add_button(col, "ĐÓNG", _panel.hide)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(500, 38)
	_message.add_theme_font_size_override("font_size", 17)
	_message.text = "Chuẩn bị test → Vào bàn → Gọi boss. Mua item ở dấu + trong bàn. Tài nguyên thử, không liên quan game thật."
	col.add_child(_message)
	col.move_child(_message,1)
	_panel.hide()

func _add_button(parent: Node, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(500, 43)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(callback)
	parent.add_child(button)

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
