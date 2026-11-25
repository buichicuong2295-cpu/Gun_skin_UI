extends CanvasLayer

const QA_COMMAND := 32700
signal qa_reply(action: String, ok: bool)
signal equipment_result(ok: bool)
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
var selected_collection := "dragon"
var selected_variant := 0
var _test_button: Button
var _test_stage: Control
var _temporary_session := OS.get_cmdline_user_args().has("--qa-verification")

func enabled() -> bool:
	return not GC.PROTOTYPE_SERVER.is_empty()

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
	ScreenMgr.screen_changed.connect(_screen_changed)

func _screen_changed(_id: int) -> void:
	refresh_test_button()
	var screen := ScreenMgr.getCurrScreen()
	if screen is RoomScene and not screen.has_node("RoomSkinGoal"):
		screen.add_child(load("res://scripts/ica_skin_qa/room_skin_goal.gd").new())

func boot() -> void:
	SafeArea.applyLetterbox()
	Localization.setOptionLanguage()
	for handler in [LoginNetworkManager.getInstance(), SystemModule.getInstance(), LobbyModule.getInstance(),
		RoomModule.getInstance(), InventoryNetworkHandler.getInstance(), ItemsNetworkHandler.getInstance(),
		TutorialData.getInstance(), UnlockFeatureNetworkHandler.getInstance(), LevelInfoNetworkHandler.getInstance(),
		JackpotInfo.getInstance(), ProfileModule.getInstance(), PersonalRecordNetworkHandler.getInstance()]:
		Net.addHandler(handler)
	LoginManager.getInstance()
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOGIN, func(): return load("res://scripts/ica_skin_qa/qa_login.gd").new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return load("res://scripts/ica_skin_qa/skin_test_hub.gd").new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.ROOM_NORMAL, func(): return RoomScene.createForScreen(ScreenMgr.SCREEN_ID.ROOM_NORMAL))
	ResourceManager.enabled = true
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOGIN)

func refresh_test_button() -> void:
	if is_instance_valid(_test_button):
		var screen := ScreenMgr.getCurrScreen()
		_test_button.visible = ScreenMgr.isInFreemodeScreen() and is_instance_valid(screen) and not screen.has_node("SkinTestHubOverlay")

func open_wardrobe() -> void:
	var screen := ScreenMgr.getCurrScreen()
	if not is_instance_valid(screen) or screen.has_node("SkinTestHubOverlay"):
		return
	if screen.get_script() == load("res://scripts/ica_skin_qa/skin_test_hub.gd"):
		return
	if screen is RoomScene:
		screen.resetAutoFire(RoomScene.AUTO_FIRE_TYPE.NULL)
	var layer_node := CanvasLayer.new()
	layer_node.name = "SkinTestHubOverlay"
	layer_node.layer = 95
	screen.add_child(layer_node)
	var hub = load("res://scripts/ica_skin_qa/skin_test_hub.gd").new()
	hub.in_room = screen is RoomScene
	layer_node.add_child(hub)
	layer_node.tree_exited.connect(func(): refresh_test_button.call_deferred())
	refresh_test_button()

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
			_show_message("Chưa nối được server thử. Nhấn THỬ KẾT NỐI LẠI.")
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
	_test_stage = Control.new()
	_test_stage.size = Vector2(640, 1136)
	_test_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_test_stage)
	_root.resized.connect(_fit_test_ui)
	_fit_test_ui()
	var button := Button.new()
	_test_button = button
	button.text = "CHEAT"
	button.position = Vector2(500, 125)
	button.size = Vector2(124, 50)
	button.add_theme_font_size_override("font_size", 23)
	button.pressed.connect(_toggle)
	_test_stage.add_child(button)
	button.hide()
	_panel = PanelContainer.new()
	_panel.position = Vector2(42, 190)
	_panel.size = Vector2(556, 0)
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
	_test_stage.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	_panel.add_child(col)
	var title := Label.new()
	title.text = "CÔNG CỤ TEST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("ffda71"))
	title.add_theme_font_size_override("font_size", 28)
	col.add_child(title)
	_add_button(col, "+1 TRIỆU VÀNG", _send.bind("gold", 0))
	_add_button(col, "+1.000 NGỌC TRAI ĐEN", _send.bind("pearls", 0))
	_add_button(col, "CẤP ĐỦ SÚNG GỐC ĐỂ TEST", _send.bind("bases", 0))
	_add_button(col, "GỌI BOSS TRONG BÀN", _send.bind("boss", 0))
	_add_button(col, "ĐÓNG", _panel.hide)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(500, 38)
	_message.add_theme_font_size_override("font_size", 17)
	_message.text = "Tài nguyên thử, không liên quan game thật."
	col.add_child(_message)
	_panel.hide()

func _fit_test_ui() -> void:
	if not is_instance_valid(_test_stage):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var factor := minf(viewport_size.x / 640.0, viewport_size.y / 1136.0)
	_test_stage.scale = Vector2.ONE * factor
	_test_stage.position = (viewport_size - Vector2(640, 1136) * factor) * .5

func _add_button(parent: Node, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(500, 43)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(callback)
	parent.add_child(button)

func _toggle() -> void:
	_panel.visible = not _panel.visible

func _join_room() -> void:
	_panel.hide()
	RoomModule.getInstance().sendIngameJoinRoom()

func _send(action: String, value: int) -> bool:
	if not Net.getIsLoggedIn():
		_show_message("Đang vào server thử, bạn chờ một chút nhé.")
		return false
	Net.sendPacket(QaRequest.new(action, value))
	return true

func _show_message(text: String) -> void:
	if is_instance_valid(_message):
		_message.text = text
	var login := ScreenMgr.getCurrScreen()
	if is_instance_valid(login) and login.has_method("show_connection_error"):
		login.show_connection_error(text)

func receive_reply(data: PackedByteArray) -> void:
	var p := InPacket.new(data)
	var reply = JSON.parse_string(p.getString())
	if not reply is Dictionary:
		return
	_show_message(str(reply.get("message", "Đã cập nhật")))
	var pearls := int(reply.get("pearls", 0))
	if pearls > 0:
		Progress.shared().add_universal_pearls(pearls, "QA Cheat")
	qa_reply.emit(str(reply.get("action", "buy")), bool(reply.get("ok", false)))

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
