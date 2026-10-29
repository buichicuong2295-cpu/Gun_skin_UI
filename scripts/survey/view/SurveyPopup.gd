## SurveyPopup — ported from src/game/survey/view/SurveyPopup.js (layout Res.ccs_survey_SurveyPopup)
## Welcome (text + the gifts) -> the questions one per page (choices or a text box; an answer can jump to a question,
## drop others, or end the survey), next slides the pages -> submit (choices 5032, texts 5033; the survey is cleared,
## SurveyConfig.COMPLETE_SURVEY) -> thank you. Inner classes: AnswerUI, QuestionUI (SurveyAnswerUI / SurveyQuestionUI),
## EditBox (view/SurveyEditBox.js).
class_name SurveyPopup
extends PopupBehavior

const TIME_ACTION := 0.12
const PAGE_WIDTH := 500.0
const MAX_QUESTION_PER_PAGE := 1
const POPUP_NAME := "SurveyPopup"
const TXT_MUST_ANSWER := "Bạn phải trả lời câu hỏi này trước đã!"

var _surveyID := 0
var _pages: Array = []  # Control
var _pageIndex := 0
var _questions: Array = []  # QuestionUI
var _dots: Array = []
var _questionData: Array = []  # SurveyData.SurveyQuestion still to ask
var _gifts: Array = []


## SurveyIcon._onClicked: one survey popup at a time on the running scene
static func showSurvey(surveyID: int) -> SurveyPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var p := SurveyPopup.new()
	p.name = POPUP_NAME
	parent.add_child(p)
	p.show_popup()
	p.setSurveyID(surveyID)
	return p


func _init() -> void:
	super()
	syncAllChild(Res.ccs_survey_SurveyPopup)
	_initPopup(180)
	# no close on an outside tap (JS _closeOnTouch is never called): only the close / ok buttons
	for c in _bgr.gui_input.get_connections():
		_bgr.gui_input.disconnect(c["callable"])
	(ui("_layoutQuestions") as Control).clip_contents = true
	_initStates()
	_initEvents()


func _initStates() -> void:
	ui("_nodeWelcome").visible = true
	ui("_nodeFeature").visible = false
	ui("_nodeThankYou").visible = false
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _initEvents() -> void:
	(ui("_btnSubmit") as BaseButton).pressed.connect(_onSubmitted)
	(ui("_btnNext") as BaseButton).pressed.connect(_onBtnNextClicked)
	(ui("_btnPrev") as BaseButton).pressed.connect(_onBtnPrevClicked)
	(ui("_btnStart") as BaseButton).pressed.connect(_onBtnStartClicked)
	(ui("_btnOK") as BaseButton).pressed.connect(_onBtnCloseClicked)


func _onBtnStartClicked() -> void:
	_onStartSurvey()


func _onStartSurvey() -> void:
	ui("_nodeWelcome").visible = false
	var f: Control = ui("_nodeFeature")
	f.visible = true
	f.modulate.a = 0
	f.create_tween().tween_property(f, "modulate:a", 1.0, 0.3)
	ui("_btnClose").visible = false
	_addQuestion("1.1")


func _onEndSurvey() -> void:
	ui("_nodeFeature").visible = false
	var t: Control = ui("_nodeThankYou")
	t.visible = true
	t.modulate.a = 0
	t.create_tween().tween_property(t, "modulate:a", 1.0, 0.3)


func _onSubmitted() -> void:
	var lastQuestion: QuestionUI = _questions[_pageIndex]
	if lastQuestion.isEmpty():
		NotificationLayer.getInstance().notifyBot(Localization.text(TXT_MUST_ANSWER))
		return
	var questionsData := []
	var questionWithText := []
	for q in _questions:
		if q:
			if q.isTextQuestion():
				questionWithText.append(q)
			else:
				questionsData.append(q)
	var net := SurveyManager.getInstance().getNetwork()
	net.sendSurveyAnswerRequest(_surveyID, questionsData)
	net.sendSurveyAnswerOptionalRequest(_surveyID, questionWithText)
	SurveyManager.getInstance().clearSurvey(_surveyID)
	EventBus.dispatchCustomEvent(SurveyConfig.COMPLETE_SURVEY, _surveyID)
	_onEndSurvey()


func setSurveyID(surveyID: int) -> void:
	_surveyID = surveyID
	_syncData(surveyID)


func getSurveyID() -> int:
	return _surveyID


func _syncData(surveyID: int) -> void:
	var info := SurveyManager.getInstance().getSurveyData(surveyID)
	if info:
		syncGifts(info.getGifts())
		syncsQuestion(info.getQuestions())


## the gifts on the welcome page, 100 apart (scale 0.7 on the fish box)
func syncGifts(items: Array) -> void:
	var node: Control = ui("_nodeGift")
	node.visible = items.size() > 0
	for g in _gifts:
		g.queue_free()
	_gifts = []
	for it in items:
		var cell := ItemCell.create()
		cell.setID(it.getID())
		cell.setAmount(it.getAmount())
		cell.scale = Vector2.ONE * 0.7
		cell.setItemTouched(false)
		cell.addBackground("box_fish_1.png", 1)
		var amount := cell.getTxtAmount()
		var ls := Utility._settings(amount)
		ls.font_size = 34
		ls.font_color = Color("#FCCE00")
		ls.outline_color = Color("#6d3912")
		ls.outline_size = 6
		_gifts.append(cell)
		node.add_child(cell)
	EventUiUtils.layoutHorizontal(_gifts, Vector2.ZERO, 100)


func syncsQuestion(questions: Array) -> void:
	_clearPages()
	_questionData = questions.duplicate()


func _addQuestion(questionId = null) -> void:
	if questionId == null and hasQuestionLeft():
		questionId = _questionData[0].getID()
	var index := findQuestionIndex(questionId)
	if index >= 0:
		_addPage([_questionData[index]], _pages.size() + 1)
		_questionData.remove_at(index)
	_updateState()


func findQuestionIndex(questionId) -> int:
	for i in _questionData.size():
		var q = _questionData[i]
		if q and q.getID() == questionId:
			return i
	return -1


func hasQuestionLeft() -> bool:
	return _questionData.size() > 0


func _clearPages() -> void:
	for p in _pages:
		if p:
			p.queue_free()
	_pages = []
	var lq: Control = ui("_layoutQuestions")
	(ui("_nodeQuestions") as Control).position.x = lq.size.x * 0.5


## a page (the size of _layoutQuestions, centred on its x, PAGE_WIDTH after the last one); its question at the top
func _addPage(questions: Array, pageIndex: int) -> void:
	var lq: Control = ui("_layoutQuestions")
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = lq.size
	var x := 0.0
	if _pages.size() > 0:
		x = _pages[_pages.size() - 1].get_meta(&"x") + PAGE_WIDTH
	page.set_meta(&"x", x)
	page.position = Vector2(x, 0) - page.size * 0.5
	_pages.append(page)
	ui("_nodeQuestions").add_child(page)
	var by := 0.0
	for i in questions.size():
		var q := QuestionUI.new()
		page.add_child(q)
		q.setInfo(questions[i], pageIndex * MAX_QUESTION_PER_PAGE + i)
		q.position = Vector2(page.size.x * 0.5, by)
		by += q.getContentSize().y + 30
		_questions.append(q)


## clearSubQuestions(parentQuestionId): keep the questions with no parent, and the text questions of another parent
func clearSubQuestions(parentQuestionId) -> void:
	if parentQuestionId == null:
		return
	_questionData = _questionData.filter(func(q):
		var pid = q.getParentQuestionId()
		return pid == null or (pid != parentQuestionId and q.isTextQuestion()))


func _updateState() -> void:
	var prev := ui("_btnPrev") as BaseButton
	var next := ui("_btnNext") as BaseButton
	prev.visible = false
	prev.disabled = not (_pageIndex > 0)
	next.disabled = not (_pageIndex < _pages.size() - 1 or hasQuestionLeft())
	next.visible = hasQuestionLeft()
	ui("_btnSubmit").visible = not hasQuestionLeft()


func _onBtnNextClicked() -> void:
	var isScroll := false
	if _pageIndex == _pages.size() - 1:
		var question: QuestionUI = _questions[_pageIndex]
		if question.isEmpty():
			NotificationLayer.getInstance().notifyBot(Localization.text(TXT_MUST_ANSWER))
			return
		if question.isEndSurvey():
			_onSubmitted()
			return
		var removeQuestionIds := question.getRemoveQuestionIds()
		_questionData = _questionData.filter(func(q): return not removeQuestionIds.has(q.getID()))
		var nextQuestionId = question.getNextQuestionId()
		if hasQuestionLeft():
			_addQuestion(nextQuestionId)
			clearSubQuestions(question.getID())
			isScroll = true
	_doActionFade(true)
	if isScroll:
		_pageIndex += 1
		_moveQuestions(-PAGE_WIDTH)
	_updateState()


func _onBtnPrevClicked() -> void:
	_doActionFade(false)
	_pageIndex -= 1
	_moveQuestions(PAGE_WIDTH)
	_updateState()


func _moveQuestions(dx: float) -> void:
	var n: Control = ui("_nodeQuestions")
	ActionUtils.tweenMoveBy(n.create_tween(), n, Vector2(dx, 0), 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)  # moveBy: taps add up


func _doActionFade(isNext: bool) -> void:
	var page: Control = _pages[_pageIndex] if _pageIndex >= 0 and _pageIndex < _pages.size() else null
	var ni := _pageIndex + 1 if isNext else _pageIndex - 1
	var newPage: Control = _pages[ni] if ni >= 0 and ni < _pages.size() else null
	if page:
		page.modulate.a = 1
		var t := page.create_tween()
		t.tween_interval(TIME_ACTION * 0.2)
		t.tween_property(page, "modulate:a", 0.0, TIME_ACTION * 0.8)
	if newPage:
		newPage.modulate.a = 0
		var t2 := newPage.create_tween()
		t2.tween_interval(TIME_ACTION * 0.2)
		t2.tween_property(newPage, "modulate:a", 1.0, TIME_ACTION * 0.8)


func getQuestionUIs() -> Array:
	return _questions


func getPageIndex() -> int:
	return _pageIndex


## SurveyAnswerUI (layout Res.ccs_survey_SurveyAnswer): one choice bar, tap = select (single choice unselects the others)
class AnswerUI extends BaseNode:
	var _isSelected := false
	var _isMultiChoice := false
	var _info: SurveyData.SurveyAnswer = null
	var _index := 0
	var _delegate: QuestionUI = null

	func _init() -> void:
		super()
		syncAllChild(Res.ccs_survey_SurveyAnswer)
		GameUtils.initPressableWidget(ui("_imgBox"), _onClicked)
		_updateState()

	func _onClicked() -> void:
		if not _isSelected and not _isMultiChoice and _delegate:
			_delegate.unselectAll()
		_isSelected = not _isSelected
		_updateState()

	func _updateState() -> void:
		Utility.reloadImageTexture(ui("_imgBox"), "survey_bar_2.png" if _isSelected else "survey_bar_1.png")

	func setInfo(info: SurveyData.SurveyAnswer, index: int, isMultiChoice: bool) -> void:
		if info == null:
			return
		_info = info
		_index = index
		_isMultiChoice = isMultiChoice
		var t := ui("_txtAnswer") as Label
		Utility._settings(t).font_size = 26
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		t.text = info.getAnswer()
		TextUtils.fitTextWidth(t, 390)
		t.size.x = 390
		if info.getIcon() != "":
			Utility.reloadImageTexture(ui("_imgIcon"), info.getIcon())

	func setDelegate(d: QuestionUI) -> void:
		_delegate = d

	func unselect() -> void:
		_isSelected = false
		_updateState()

	func isSelected() -> bool: return _isSelected
	func getID() -> int: return _index
	func isEndSurveyAnswer() -> bool: return _info.isSubmit()
	func getNextQuestionId(): return _info.getNextQuestionId() if _info else null
	func getRemoveQuestionIds() -> Array: return _info.getRemoveQuestionIds() if _info else []


## SurveyQuestionUI (layout Res.ccs_survey_SurveyQuestion): "Câu n. question" + the choices (one column) or a text box.
## Zero-size node, origin = the top centre of _pnl.
class QuestionUI extends BaseNode:
	var _info: SurveyData.SurveyQuestion = null
	var _index := 0
	var _answers: Array = []  # AnswerUI
	var _editBox: EditBox = null

	func _init() -> void:
		super()
		syncAllChild(Res.ccs_survey_SurveyQuestion)

	func setInfo(info: SurveyData.SurveyQuestion, index: int) -> void:
		if info == null:
			return
		_info = info
		_index = index
		var t := ui("_txtQuestion") as Label
		Utility._settings(t).font_size = 26
		t.text = "Câu " + str(index) + ". " + info.getQuestion()
		TextUtils.adjustFontSizeWithArea(t, Vector2((ui("_pnl") as Control).size.x + 30, 110))
		if info.isTextQuestion():
			addEditBox()
		else:
			syncAnswers(info.getAnswers())

	func addEditBox() -> void:
		var pa: Control = ui("_pnlAnswer")
		_editBox = EditBox.new()
		pa.add_child(_editBox)
		_editBox.position = pa.size * 0.5

	func syncAnswers(answers: Array) -> void:
		_answers = []
		var pa: Control = ui("_pnlAnswer")
		for c in pa.get_children():
			c.queue_free()
		for i in answers.size():
			var a := AnswerUI.new()
			pa.add_child(a)
			a.setInfo(answers[i], i, _info.isMultiChoice())
			a.setDelegate(self)
			_answers.append(a)
		var dy := 55.0 if answers.size() >= 5 else 70.0
		EventUiUtils.layoutGrid(_answers, Vector2(pa.size.x * 0.5 - 5, pa.size.y * 0.28), 100, dy, 1)

	func unselectAll() -> void:
		for a in _answers:
			if a:
				a.unselect()

	func getContentSize() -> Vector2:
		return (ui("_pnl") as Control).size

	func getSelectedAnswers() -> Array:
		var ids := []
		for a in _answers:
			if a and a.isSelected():
				ids.append(a.getID())
		return ids

	func isEmpty() -> bool:
		if _info.isTextQuestion():
			return getTextOptional() == ""
		return getSelectedAnswers().is_empty()

	func isEndSurvey() -> bool:
		for a in _answers:
			if a and a.isSelected() and a.isEndSurveyAnswer():
				return true
		return false

	func getNextQuestionId():
		if not _info.isFilterNextQuestion():
			return null
		for a in _answers:
			if a and a.isSelected():
				return a.getNextQuestionId()
		return null

	func getRemoveQuestionIds() -> Array:
		var ids := []
		for a in _answers:
			if a and a.isSelected():
				ids.append_array(a.getRemoveQuestionIds())
		return ids

	func getParentQuestionId(): return _info.getParentQuestionId() if _info else null
	func getID() -> String: return _info.getID() if _info else ""
	func getInfo() -> SurveyData.SurveyQuestion: return _info
	func isTextQuestion() -> bool: return _info != null and _info.isTextQuestion()
	func getTextOptional() -> String: return _editBox.getString() if _editBox else ""
	func getAnswerUIs() -> Array: return _answers
	func getEditBox() -> EditBox: return _editBox


## SurveyEditBox (layout Ccs.SurveyEditBox): a text box over the edit-box image, hint shown while empty and not focused,
## at most MAX_LENGTH - 1 characters, bad words filtered. Zero-size node, origin = the box centre.
class EditBox extends BaseNode:
	const MAX_LENGTH := 100
	var _editBox: TextEdit = null

	func _init() -> void:
		super()
		syncAllChild(Ccs.SurveyEditBox)
		_addEditBox()

	func _addEditBox() -> void:
		var img: Control = ui("_imgEditBox")
		var hint := ui("_txtHint") as Label
		_editBox = TextEdit.new()
		_editBox.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		_editBox.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		_editBox.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var ls := Utility._settings(hint)
		if ls.font:
			_editBox.add_theme_font_override("font", ls.font)
		_editBox.add_theme_font_size_override("font_size", ls.font_size)
		_editBox.add_theme_color_override("font_color", ls.font_color.darkened(0.3))
		# the hint's area (anchors are not laid out yet: from the image's size)
		_editBox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_editBox.offset_left = hint.offset_left
		_editBox.offset_right = hint.offset_right - img.size.x
		_editBox.offset_top = img.size.y + hint.offset_top
		_editBox.offset_bottom = hint.offset_bottom
		img.mouse_filter = Control.MOUSE_FILTER_PASS
		img.add_child(_editBox)
		hint.visible = true
		hint.text = "Nhập ý kiến của bạn ở đây..."
		_editBox.focus_entered.connect(func(): hint.visible = false)
		_editBox.focus_exited.connect(func():
			_editBox.text = BadWordConfig.filterBadWord(_editBox.text).substr(0, MAX_LENGTH - 1)
			hint.visible = _editBox.text == "")
		_editBox.text_changed.connect(func():
			if _editBox.text.length() > MAX_LENGTH - 1:
				_editBox.text = _editBox.text.substr(0, MAX_LENGTH - 1)
				_editBox.set_caret_column(_editBox.text.length()))

	func getString() -> String:
		return BadWordConfig.filterBadWord(_editBox.text).substr(0, MAX_LENGTH - 1)

	func setString(s: String) -> void:
		_editBox.text = s
		ui("_txtHint").visible = s == ""
