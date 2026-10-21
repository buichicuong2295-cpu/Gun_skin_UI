## GuiRename — ported from src/game/system/ui/GuiRename.js (layout Res.GRename; MenuLayer.addRenameLayer)
## Change the name (namingCnt > 0, costs the rename price in gold): name edit box, price, length hint, confirm sends
## PROFILE_NAMING (SystemModule.sendNamingRequest, JS LobbyModule). Added to the lobby as "rename_layer".
class_name GuiRename
extends PopupBehavior

const LAYER_NAME := "rename_layer"

var textField: LineEdit = null
var _textPrice: CustomRichText = null  # "text_Price": BaseScreen turns text_* labels into CustomRichText


## MenuLayer.addRenameLayer: one per lobby
static func addRenameLayer(parent: Node = null) -> GuiRename:
	if parent == null:
		parent = ScreenMgr.getCurrScreen()
	if parent == null or parent.get_node_or_null(LAYER_NAME):
		return null
	var layer := GuiRename.new()
	PopupManager.showLayer(layer, LAYER_NAME, parent)
	return layer


func _init() -> void:
	super()
	syncAllChild(Res.GRename)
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
	GuiNaming.setTitleGUI(ui("labelTitle"))
	_textPrice = ui("textPrice") as CustomRichText


## the price ("Cần <price> <gold icon>") and the name length hint
func refresh() -> void:
	var sm := SystemModule.getInstance()
	var price := float(LobbyModule.getInstance().getData().get("renamePrice", 0))
	var text := Localization.text("txt_need").replace("@num@", MeowUtils.formatNumber(price, 7, true))
	text = text.replace("@item@", "common_small_gold.png")
	_textPrice.setString(text)  # txt_need markup: <image = common_small_gold.png>
	text = Localization.text("txt_hint_naming").replace("@min@", str(sm.getMinLengthName())).replace("@max@", str(sm.getMaxLengthName()))
	(ui("labelNote") as Label).text = text


func localize() -> void:
	(ui("labelConfirm") as Label).text = Localization.text("txt_confirm")
	(ui("labelTitle") as Label).text = Localization.text("txt_rename_title")


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnConfirm"):
		onBtnConfirmClicked()


func onBtnConfirmClicked() -> void:
	var name_text := textField.text
	var me := LobbyModule.getInstance().getMyUserInfo()
	var my_name := str(me.get("userName", ""))
	if my_name != "" and name_text == my_name:
		SystemModule.showPopupThisIsYourName()
	elif not SystemModule.getInstance().isValidName(name_text):
		SystemModule.showPopupInvalidName()
	else:
		SystemModule.getInstance().sendNamingRequest(name_text)


func runActionDisappear() -> void:
	hide_popup()
