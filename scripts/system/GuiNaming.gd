## GuiNaming — ported from src/game/system/ui/GuiNaming.js (layout Res.GNaming; MenuLayer.addNamingLayer)
## The first name (free, namingCnt == 0): name edit box, length hint, confirm sends PROFILE_NAMING
## (SystemModule.sendNamingRequest, JS LobbyModule). Added to the lobby as "naming_layer".
class_name GuiNaming
extends PopupBehavior

const LAYER_NAME := "naming_layer"
const TITLE_COLOR := Color8(10, 83, 119)  # Utility.setTitleGUI
const TITLE_FONT_SIZE := 55

var textField: LineEdit = null


## MenuLayer.addNamingLayer: one per lobby
static func addNamingLayer(parent: Node = null) -> GuiNaming:
	if parent == null:
		parent = ScreenMgr.getCurrScreen()
	if parent == null or parent.get_node_or_null(LAYER_NAME):
		return null
	var layer := GuiNaming.new()
	PopupManager.showLayer(layer, LAYER_NAME, parent)
	return layer


func _init() -> void:
	super()
	syncAllChild(Res.GNaming)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(150)
	initTextField()
	initState()
	localize()
	refresh()
	TextUtils.fitTextWidth(ui("labelConfirm"), (ui("btnConfirm") as Control).size.x * 0.85)
	(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


## Utility.creatEditBox over imageTextFieldName (80%), the hint label's font size / colour
func initTextField() -> void:
	var hint: Label = ui("labelHint")
	var ls := Utility._settings(hint)
	textField = GuiSendMessage.createEditBox(ui("imageTextFieldName"), Localization.text("txt_enter_name"), ls.font_size,
		ls.font_color, 0.8)
	textField.name = "textField"


func initState() -> void:
	(ui("labelHint") as Control).visible = false
	setTitleGUI(ui("labelTitle"))


static func setTitleGUI(label: Label) -> void:
	Utility.setTextColor(label, TITLE_COLOR)
	Utility._settings(label).font_size = TITLE_FONT_SIZE


## the name length hint (@min@ - @max@)
func refresh() -> void:
	var sm := SystemModule.getInstance()
	var text := Localization.text("txt_hint_naming").replace("@min@", str(sm.getMinLengthName())).replace("@max@", str(sm.getMaxLengthName()))
	(ui("labelNote") as Label).text = text


func localize() -> void:
	(ui("labelConfirm") as Label).text = Localization.text("txt_confirm")
	(ui("labelTitle") as Label).text = Localization.text("txt_naming_title")


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnConfirm"):
		onBtnConfirmClicked()


func onBtnConfirmClicked() -> void:
	var name_text := textField.text
	if not SystemModule.getInstance().isValidName(name_text):
		SystemModule.showPopupInvalidName()
	else:
		SystemModule.getInstance().sendNamingRequest(name_text)


func runActionDisappear() -> void:
	hide_popup()
