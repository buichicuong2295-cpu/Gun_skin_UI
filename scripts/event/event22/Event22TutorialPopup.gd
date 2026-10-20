## Event22TutorialPopup — ported from src/game/event/event22/view/Event22TutorialPopup.js (layout Res.ccs_event_event22_Tutorial)
class_name Event22TutorialPopup
extends EventTutorialPopup


func _getCCSFile() -> String:
	return Res.ccs_event_event22_Tutorial


func _localize() -> void:
	super()
	var title: Control = _nodes.get("_imgTitle")
	if title:
		Utility.reloadImageTexture(title, "txt_huongdan_1.png")


func _getTextStep1() -> String:
	return Localization.text("txt_event22_tut_1").replace("@token@", Localization.text("txt_event22_token"))


func _getTextStep2() -> String:
	return Localization.text("txt_event22_tut_2").replace("@token@", Localization.text("txt_event22_token"))


func _getTextStep3() -> String:
	return Localization.text("txt_event22_tut_3")


func _getTextStep4() -> String:
	var sub := Localization.text("txt_event22_sub_token")
	return Localization.text("txt_event22_tut_4").replace("@subToken@", sub).replace("@subToken@", sub)
