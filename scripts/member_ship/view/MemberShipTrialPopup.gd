## MemberShipTrialPopup — ported from src/game/member-ship/view/MemberShipTrialPopup.js
## (layout Ccs.MemberShipTrialPopup) A trial card: the card, "N days", the note; "go" opens the main popup.
## (MemberShipModule.showTrialPopup uses MemberShipCongratPopup.setTrial, as the JS; this class is kept for parity.)
class_name MemberShipTrialPopup
extends PopupBehavior

var _txtNote: HtmlText = null


static func showPopup(cardId: int, numDay: int) -> MemberShipTrialPopup:
	var popup := MemberShipTrialPopup.new()
	if not MemberShipModule._addPopup(popup, "MemberShipTrialPopup"):
		return null
	popup.setInfo(cardId, numDay)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipTrialPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnAction") as BaseButton).pressed.connect(_onBtnActionClicked)
	_txtNote = MemberShipUtils.html(ui("_txtNote"))
	_nodes["_txtNote"] = _txtNote
	_localize()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_congrat").to_upper()
	var txtAction := ui("_txtAction") as Label
	txtAction.text = Localization.text("txt_goto")
	TextUtils.fitTextWidth(txtAction, (ui("_btnAction") as Control).size.x)
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_popup_tutorial)


func _onBtnActionClicked() -> void:
	hide_popup()
	MemberShipModule.getInstance().showPopup()


func setInfo(cardId: int, numDay: int) -> void:
	(ui("_txtTime") as Label).text = str(numDay) + " " + Localization.text("TXT_DAY")
	var format := "<font outline=#2c6072,1 size=28 color=#ffffff>" + Localization.text("txt_member_trial") + "</font>"
	format = format.replace("{1}", "<font outline=#2c6072,1 size=28 color=#FCCE00> " + Localization.text("txt_member_ship_card_" + str(cardId)) + "</font>")
	_txtNote.setString(format)
	Utility.reloadImageTexture(ui("_imgCard"), "member_card_%d.png" % cardId)
	Utility.reloadImageTexture(ui("_imgIcon"), "member_icon_%d.png" % cardId)
