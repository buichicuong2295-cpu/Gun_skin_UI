## MemberShipComingSoonPopup — ported from src/game/member-ship/view/MemberShipComingSoonPopup.js
## The membership is not open yet (no MEMBER_SHIP_INFO): "coming soon", OK closes.
class_name MemberShipComingSoonPopup
extends MemberShipNotifyPopup


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_member_ship")
	(ui("_txtAction") as Label).text = Localization.text("txt_ok")
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_popup_tutorial)


func _onBtnActionClicked() -> void:
	hide_popup()


func _updateTextNote() -> void:
	var string := "<font outline=#562F1F,1 shadow=#562F1F,1,-1 size=34 color=#FCCE00> {1} </font>" \
		.replace("{1}", Localization.text("txt_coming_soon"))
	_txtNote.setString(string)
