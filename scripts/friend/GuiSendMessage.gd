## GuiSendMessage — ported from src/game/friend/ui/GuiSendMessage.js (layout Res.GSendMessage)
## Write a message: receiver id + content edit boxes, send (FRIEND_MESSAGE). Empty fields: message box.
class_name GuiSendMessage
extends PopupBehavior

var _id := -111
var textFieldId: LineEdit = null
var textFieldContent: LineEdit = null


func _init() -> void:
	super()
	syncAllChild(Res.GSendMessage)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(150)
	var win: Control = ui("imagePannelWindow")
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	Utility.reloadImageTexture(ui("imageTitle"), "title_soan_tin.png")
	var hint: Label = ui("labelHintId")
	hint.visible = false
	var color: Color = Utility._settings(hint).font_color
	textFieldId = createEditBox(ui("imageId"), Localization.text("txt_hint_id"), 30, color)
	textFieldId.name = "textFieldId"
	textFieldContent = createEditBox(ui("imageContent"), Localization.text("txt_message_content_hint"), 30, color, 0.95)
	textFieldContent.name = "textFieldContent"
	(ui("labelReceiver") as Label).text = Localization.text("txt_receiver") + ":"
	(ui("labelTitleContent") as Label).text = Localization.text("txt_content")
	(ui("labelSend") as Label).text = Localization.text("txt_send")


## Utility.creatEditBox over a layout frame: transparent LineEdit with the hint as placeholder
static func createEditBox(frame: Control, placeholder: String, fontSize: int, color: Color, k: float = 1.0) -> LineEdit:
	var e := LineEdit.new()
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "focus", "read_only"]:
		e.add_theme_stylebox_override(st, empty)
	e.add_theme_font_override("font", Utility.getDefaultFont())
	e.add_theme_font_size_override("font_size", fontSize)
	e.add_theme_color_override("font_color", color)
	e.add_theme_color_override("font_placeholder_color", Color(color, 0.6))
	e.placeholder_text = placeholder
	var sz := frame.size * k
	e.size = sz
	e.position = (frame.size - sz) * 0.5
	e.text_submitted.connect(func(_t): e.release_focus())
	frame.add_child(e)
	return e


func _ready() -> void:
	super()
	FriendModule.getInstance().setGuiSendMessage(self)


func _exit_tree() -> void:
	if FriendModule.getInstance().guiSendMessage == self:
		FriendModule.getInstance().setGuiSendMessage(null)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnSend"):
		onBtnSendClicked()


func onBtnSendClicked() -> void:
	var message := textFieldContent.text
	if message == "":
		FriendModule._messageBox("txt_please_enter_message")
		return
	var id := textFieldId.text.strip_edges()
	if id == "":
		FriendModule._messageBox("txt_please_enter_receiver_id")
		return
	_id = int(id) if id.is_valid_int() else -1111
	FriendModule.getInstance().sendFriendMessageRequest(_id, message)


func setId(id: int) -> void:
	_id = id
	textFieldId.text = str(id)


func runActionDisappear() -> void:
	hide_popup()
