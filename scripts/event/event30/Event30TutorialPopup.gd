## Event30TutorialPopup — ported from src/game/event/event30/view/Event30TutorialPopup.js (layout Ccs.Event30Tutorial)
class_name Event30TutorialPopup
extends EventTutorialPopup


func _getCCSFile() -> String:
	return Ccs.Event30Tutorial


static func _withToken(key: String, placeholder: String, nameKey: String, color: String) -> String:
	var tokenName := " " + Localization.text(nameKey)
	return Localization.text(key).replace(placeholder, "<font size=27 color=" + color + " >" + tokenName + "</font>")


func _getTextStep1() -> String:
	return _withToken("txt_event30_guide_1", "{tokenName}", "txt_event30_token", "#FFEA00")


func _getTextStep2() -> String:
	return _withToken("txt_event30_guide_2", "{tokenName}", "txt_event30_token", "#FFEA00")


func _getTextStep3() -> String:
	return _withToken("txt_event30_guide_3", "{arrow}", "txt_arrow_button", "#54FF00")


func _getTextStep4() -> String:
	return _withToken("txt_event30_guide_4", "{tokenName}", "txt_event30_sub_token", "#FFEA00")
