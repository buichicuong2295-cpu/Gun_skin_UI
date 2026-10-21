## PopupInstruction — ported from src/popup/view/PopupInstruction.js (layout Res.ccs_popup_instruction)
## A titled text panel ("guide" by default) with OK; the text shrinks to fit 490 x 300.
## The lobby uses it for the server's warning message (REFUND_WARNING) with the title "warning".
class_name PopupInstruction
extends PopupBehavior


static func showPopup(instruction: String) -> PopupInstruction:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := PopupInstruction.new()
	parent.add_child(popup)
	popup.show_popup()
	popup.setInstruction(instruction)
	return popup


func _init() -> void:
	super()
	syncAllChild(Res.ccs_popup_instruction)
	_initPopup()
	(ui("_imgPannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	ui("_btnClose").visible = false
	(ui("_btnOk") as BaseButton).pressed.connect(_onBtnCloseClicked)
	(ui("_txtOk") as Label).text = Localization.text("txt_ok")
	(ui("_txtTitle") as Label).text = Localization.text("txt_guide")


func setInstruction(text: String) -> void:
	var t := ui("_txtInstruction") as Label
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.text = text
	TextUtils.adjustFontSizeWithArea(t, Vector2(490, 300))


func setTitle(title: String) -> void:
	(ui("_txtTitle") as Label).text = title
