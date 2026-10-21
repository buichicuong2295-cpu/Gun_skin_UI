## MemberShipNotAvailablePopup — ported from src/game/member-ship/view/MemberShipNotAvailablePopup.js
## No active card (a membership map / room): the points still needed; the action opens the main popup.
class_name MemberShipNotAvailablePopup
extends MemberShipNotifyPopup


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_member_ship_not_active")
	(ui("_txtAction") as Label).text = Localization.text("txt_event_payment")
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_popup_tutorial)


func _onBtnActionClicked() -> void:
	MemberShipModule.getInstance().showPopup()
	hide_popup()


func _updateTextNote() -> void:
	var data := MemberShipData.getInstance()
	var point := data.getPromotionPoint() - data.getCurrentPoint()
	var string := "<font outline=#000000,1 shadow=#000000,1,-1 size=24 color=#ffffff>" + Localization.text("txt_member_ship_cost") + "</font>"
	string = string.replace("{1}", "<font color=#FCCE00> " + MemberShipBenefitIcon._num(point) + " " + Localization.text("txt_member_point") + "</font>")
	_txtNote.setString(string)
