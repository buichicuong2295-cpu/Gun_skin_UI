## SurveyIcon — ported from src/game/survey/view/SurveyIcon.js (an OfferIconBase001, layout Res.offer_icon_base_001_ccs)
## A survey's button in the lobby offer column: icon_survey + rotating light, the time left; hides when the survey
## expires or is done (SurveyConfig.COMPLETE_SURVEY). Tap = SurveyPopup for the survey.
## Zero-size node, origin = the icon centre (content SIZE).
class_name SurveyIcon
extends BaseNode

const SIZE := Vector2(70, 70)

var _surveyID := 0
var _exp := -1.0
var _hiding := false


func _init() -> void:
	super()
	syncAllChild(Res.offer_icon_base_001_ccs)
	name = "icon"
	var btn := ui("_btnOffer") as BaseButton
	UIUtils.loadButtonTextures(btn, ovr_btnFile())
	btn.pressed.connect(_onClicked)
	var light: Control = ui("_imgLight1")
	light.create_tween().set_loops().tween_property(light, "rotation", TAU, 4.0).from(0.0)
	_adjust()
	set_process(false)


func ovr_btnFile() -> String:
	return "icon_survey.png"


## _adjust: content 70 x 70, the time at x 5 in font 25, the button at 0.7
func _adjust() -> void:
	var t := ui("_txtTime") as Label
	t.position.x = 5 - t.pivot_offset.x
	Utility._settings(t).font_size = 25
	(ui("_btnOffer") as Control).scale = Vector2.ONE * 0.7


func _enter_tree() -> void:
	EventBus.addListenerToNode(self, SurveyConfig.COMPLETE_SURVEY, checkAndHide)


func setSurveyID(surveyID: int) -> void:
	_surveyID = surveyID


func getSurveyID() -> int:
	return _surveyID


## OfferIcon.setEXP(exp seconds): < 0 = no time shown
func setEXP(exp: float) -> void:
	_exp = exp
	ui("_txtTime").visible = exp >= 0
	if exp >= 0:
		updateRemainTime()
		set_process(true)


func _process(_dt: float) -> void:
	updateRemainTime()


func updateRemainTime() -> void:
	if _exp < 0:
		ui("_txtTime").visible = false
		set_process(false)
		return
	var remain := _exp - TimeUtil.now()
	if remain <= 0:
		hide_()
	else:
		(ui("_txtTime") as Label).text = TimeUtil.formatCountdownTime(remain)


func _onClicked() -> void:
	SurveyPopup.showSurvey(_surveyID)


func checkAndHide(surveyID = null) -> void:
	if surveyID != null and int(surveyID) == _surveyID:
		hide_()


## OfferIcon.hide: shrinks away, then LobbyScene.relayoutOffer2
func hide_() -> void:
	if _hiding:
		return
	_hiding = true
	set_process(false)
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		var lobby := get_parent()
		while lobby and not lobby.has_method(&"relayoutOffer2"):
			lobby = lobby.get_parent()
		queue_free()
		if lobby:
			lobby.call_deferred(&"relayoutOffer2"))


func isHiding() -> bool:
	return _hiding
