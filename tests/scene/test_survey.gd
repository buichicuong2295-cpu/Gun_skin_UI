## Survey offline: SURVEY_INFO (piggy bank voucher survey: expire time + gifts) -> the data; the icon (time left); the popup:
## welcome (gifts) -> question 1.1 (answer 2 drops 1.1.1*) -> 1.2 (multi choice) -> 1.3 (text) -> submit -> thank you,
## the survey cleared, the icon hides; SURVEY_CLAIM_GIFT -> claim layer.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_survey.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


static func _proto(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([1, cmd >> 8, cmd & 255, 0])
	var n := PackedByteArray()
	n.resize(4)
	n.encode_s32(0, body.size())
	return b + n + body


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var SID := ProtoEnum.survey.SurveyID
	var m := SurveyManager.getInstance()
	var net := m.getNetwork()
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	_check("3 surveys parsed", m.getSurveyData(SID.VIP) != null and m.getSurveyData(SID.WORLD_BOSS) != null
		and m.getSurveyData(SID.PIGGY_BANK_VOUCHER).getQuestions().size() == 6)
	var exp := int(TimeUtil.now()) + 3 * 3600
	var body := Proto.encode("survey.ResponseSurveysInfo", {"surveys": [{"id": SID.PIGGY_BANK_VOUCHER, "expireTime": exp,
		"rewards": [{"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 40000}, {"itemId": ItemConstants.ITEM_ID.GEM, "amount": 20}]}]})
	_check("info handled", net.onGameMessage(ProtoCmd.SURVEY_INFO, _proto(ProtoCmd.SURVEY_INFO, body)))
	var info := m.getSurveyData(SID.PIGGY_BANK_VOUCHER)
	_check("expire + 2 gifts", not info.isExpired() and info.getGifts().size() == 2 and m.getSurveyData(SID.VIP).isExpired())
	var col := Control.new()
	col.size = Vector2(100, 600)
	col.position = Vector2(20, 200)
	scene.add_child(col)
	var icon := SurveyIcon.new()
	icon.setEXP(info.getExpireTime())
	icon.setSurveyID(SID.PIGGY_BANK_VOUCHER)
	col.add_child(icon)
	icon.position = Vector2(50, 50)
	await get_tree().process_frame
	_check("icon time", (icon.ui("_txtTime") as Label).text != "" and icon.ui("_txtTime").visible)
	var p := SurveyPopup.showSurvey(SID.PIGGY_BANK_VOUCHER)
	await get_tree().create_timer(0.6).timeout
	_check("welcome with gifts", p != null and p.ui("_nodeWelcome").visible and p.ui("_nodeGift").visible)
	await _shot("survey_welcome")
	p._onBtnStartClicked()
	await get_tree().create_timer(0.4).timeout
	var q: SurveyPopup.QuestionUI = p.getQuestionUIs()[0]
	_check("question 1.1 with 2 answers", q.getID() == "1.1" and q.getAnswerUIs().size() == 2)
	await _shot("survey_q1")
	p._onBtnNextClicked()
	_check("empty answer blocks", p.getQuestionUIs().size() == 1)
	q.getAnswerUIs()[1]._onClicked()  # "Chưa": drops 1.1.1, 1.1.1.1, 1.1.1.2
	p._onBtnNextClicked()
	await get_tree().create_timer(0.4).timeout
	var q2: SurveyPopup.QuestionUI = p.getQuestionUIs()[1]
	_check("then 1.2 (multi choice)", q2.getID() == "1.2" and p.getPageIndex() == 1)
	q2.getAnswerUIs()[0]._onClicked()
	q2.getAnswerUIs()[2]._onClicked()
	_check("2 selected", q2.getSelectedAnswers() == [0, 2])
	await _shot("survey_q2")
	p._onBtnNextClicked()
	await get_tree().create_timer(0.4).timeout
	var q3: SurveyPopup.QuestionUI = p.getQuestionUIs()[2]
	_check("then 1.3 (text), submit shown", q3.isTextQuestion() and p.ui("_btnSubmit").visible and not p.ui("_btnNext").visible)
	q3.getEditBox().setString("Voucher rẻ hơn nhé")
	await _shot("survey_q3")
	p._onSubmitted()
	await get_tree().create_timer(0.5).timeout
	_check("thank you, survey cleared", p.ui("_nodeThankYou").visible and m.getSurveyData(SID.PIGGY_BANK_VOUCHER) == null)
	_check("icon hiding", not is_instance_valid(icon) or icon.isHiding())
	await _shot("survey_thanks")
	p.hide_popup()
	await get_tree().create_timer(0.5).timeout
	var claim := Proto.encode("survey.ResponseSurveyClaimGift", {"surveyID": SID.PIGGY_BANK_VOUCHER,
		"gifts": [{"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 40000}]})
	_check("claim handled", net.onGameMessage(ProtoCmd.SURVEY_CLAIM_GIFT, _proto(ProtoCmd.SURVEY_CLAIM_GIFT, claim)))
	await get_tree().create_timer(0.6).timeout
	await _shot("survey_claim")
	return _fail
