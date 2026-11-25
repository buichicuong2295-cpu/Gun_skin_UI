extends Control

var status: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("091a32")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.position -= Vector2(260, 90)
	column.size = Vector2(520, 180)
	column.add_theme_constant_override("separation", 22)
	add_child(column)
	var title := Label.new()
	title.text = "ICA · TRANG PHỤC"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	column.add_child(title)
	status = Label.new()
	status.text = "Đang vào hồ sơ chơi thử…"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	var retry := Button.new()
	retry.text = "THỬ KẾT NỐI LẠI"
	retry.custom_minimum_size.y = 58
	retry.pressed.connect(popupLogin)
	column.add_child(retry)
	LoginManager.getInstance().setLoginLayer(self)
	PrototypeQA.start_guest.call_deferred(self)

func popupLogin() -> void:
	status.text = "Đang kết nối lại…"
	PrototypeQA.start_guest(self)

func show_connection_error(message: String) -> void:
	status.text = message
