## MemberShipTutorialPopup — ported from src/game/member-ship/view/MemberShipTutorialPopup.js
## (layout Ccs.MemberShipTutorialPopup) The guide: 4 steps (pay -> points, points -> card benefits, rating each
## month, membership maps); OK closes. Opened by the main popup's help button.
class_name MemberShipTutorialPopup
extends PopupBehavior

const POPUP_NAME := "MemberShipTutorialPopup"


static func showPopup() -> MemberShipTutorialPopup:
	var popup := MemberShipTutorialPopup.new()
	if not MemberShipModule._addPopup(popup, POPUP_NAME):
		return null
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipTutorialPopup)
	_initPopup()
	_localize()
	_initText()
	(ui("_btnOk") as BaseButton).pressed.connect(hide_popup)


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _localize() -> void:
	(ui("_txtOk") as Label).text = Localization.text("txt_ok")
	(ui("_txtTitle") as Label).text = Localization.text("txt_guide").to_upper()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_popup_tutorial)


func _setStep(i: int, s: String) -> void:
	var n := "_txtStep_%d" % i
	var t := MemberShipUtils.html(ui(n))
	_nodes[n] = t
	if t:
		t.setString(s)


func _initText() -> void:
	_setStep(1, _getTextStep1())
	_setStep(2, _getTextStep2())
	_setStep(3, _getTextStep3())
	_setStep(4, _getTextStep4())


## (VN font size 22: the JS .replace("22", fontSize) is the identity)
func _getTextStep1() -> String:
	var format := "<font size=22 color=#FFF6CB>" + Localization.text("txt_member_ship_tut_1") + "</font>"
	format = format.replace("{1}", "<font size=22 color=#FCCE00 > {1} </font>")
	return format.replace("{1}", Localization.text("txt_member_point"))


func _getTextStep2() -> String:
	var format := "<font size=22 color=#FFF6CB>" + Localization.text("txt_member_ship_tut_2") + "</font>"
	format = format.replace("{1}", "<font size=22 color=#FCCE00 > {1} </font>")
	return format.replace("{1}", Localization.text("txt_benefit_1").to_lower())


func _getTextStep3() -> String:
	var format := "<font size=22 color=#FFF6CB>" + Localization.text("txt_member_ship_tut_3") + "</font>"
	format = format.replace("{1}", "<font size=22 color=#0BE40B > {1} </font>")
	return format.replace("{1}", Localization.text("txt_member_ship_tut_5"))


func _getTextStep4() -> String:
	var format := "<font size=22 color=#FFF6CB>" + Localization.text("txt_member_ship_tut_4") + "</font>"
	format = format.replace("{1}", "<font size=22 color=#FCCE00 > {1} </font>") \
		.replace("{2}", "<font size=22 color=#0BE40B > {2} </font>")
	return format.replace("{1}", Localization.text("map_saga")) \
		.replace("{2}", Localization.text("TXT_BEST_REWARD").to_lower())


func getFontSize() -> int:
	return 22
