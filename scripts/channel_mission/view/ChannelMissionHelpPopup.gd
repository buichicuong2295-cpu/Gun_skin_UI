## ChannelMissionHelpPopup — ported from src/game/channelMission/view/channelMissionHelpPopup.js
## (JS class channelMissionHelpPopup, layout Res.missionHelpLayer)
## The payment guide: a page per channel (ZaloPay, Zing card, ATM) + the quiz page (the server's MISSION_QUIZ_INFO
## questions; no question: no page), arrows / a swipe turn the pages, dots show the page, the title names the channel.
## Quiz: OK checks every answer — all right: MISSION_SUBMIT(1) and the done mark; a wrong one: "retry" locks the
## questions until pressed. setDoQuest(true) (the "read the guide" mission): the page is fixed, a 15 s countdown, then
## the check mark and MISSION_SUBMIT(0, channel). Close / a tap outside / back closes it.
class_name ChannelMissionHelpPopup
extends PopupBehavior

const CHANNEL := ShopConstant.CHANNEL
const QUIZ_STATUS := ChannelMissionConstants.QUIZ_STATUS
const PAGE_NAMES := ["_pageZLP", "_pageZing", "_pageAM", "_pageQuiz"]
const SCROLL_THRESHOLD := 0.25  # setCustomScrollThreshold: a swipe of a quarter page turns it
const SCROLL_TIME := 0.3
const QUIZ_PAGE := 3
const VIEW_TIME := 15.0

var _mapChannel: Array = [CHANNEL.ZLP, CHANNEL.ZING, CHANNEL.ATM, CHANNEL.QUIZ]
var _status: int = QUIZ_STATUS.IDLE
var _curPageId := -1
var _numPage := 0
var _pages: Array = []  # Control
var _pageWidth := 0.0
var _questions: Array = []  # ChannelMissionQuiz
var _dots: Array = []  # TextureRect
var _curDot: TextureRect = null
var _pageTouchEnabled := true
var _dragFrom = null  # Vector2 while a swipe is held
var _scrollTween: Tween = null
var _timeViewer := 0.0
var _timerOn := false
var _timerAcc := 0.0

var _imgPopup: Control
var _lbTitle: Label
var _lbTimer: Label
var _pageViewContent: Control
var _imgCheck: Control
var _panelDots: Control
var _btnLeft: BaseButton
var _btnRight: BaseButton
var _pageQuiz: Control
var _btnOk: BaseButton
var _lbBtnOk: Label
var _imgStatus: Control


func _init() -> void:
	super()
	syncAllChild(Res.missionHelpLayer)
	_imgPopup = ui("_imgPopup")
	_lbTitle = ui("_lbTitle")
	_lbTimer = ui("_lbTimer")
	_pageViewContent = ui("_pageViewContent")
	_imgCheck = ui("_imgCheck")
	_panelDots = ui("_panelDots")
	_btnLeft = ui("_btnLeft")
	_btnRight = ui("_btnRight")
	_pageQuiz = ui("_pageQuiz")
	_btnOk = ui("_btnOk")
	_lbBtnOk = ui("_lbBtnOk")
	_imgStatus = ui("_imgStatus")
	_initPopup(150)  # initBlackBacground: black 150
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_btnOk.pressed.connect(onclickOk)
	_btnLeft.pressed.connect(handleTouch.bind(_btnLeft))
	_btnRight.pressed.connect(handleTouch.bind(_btnRight))
	_initPageView()
	addQuiz()
	addDotPage()
	_pageQuiz.z_index = 1
	initState()
	localize()
	set_process(false)


func localize() -> void:
	_lbBtnOk.text = Localization.text("txt_confirm")


func initState() -> void:
	_lbTimer.visible = false
	_imgCheck.visible = false
	_panelDots.visible = true
	_status = QUIZ_STATUS.IDLE


## the page view: the clipped content, its pages side by side; a swipe turns the page (EVENT_TURNING)
func _initPageView() -> void:
	_pageViewContent.clip_contents = true
	_pageViewContent.mouse_filter = Control.MOUSE_FILTER_STOP
	_pageViewContent.gui_input.connect(_onPageViewInput)
	_pageWidth = _pageViewContent.size.x
	_pages = []
	for n in PAGE_NAMES:
		var p := ui(n) as Control
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		_pages.append(p)


func _onPageViewInput(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not _pageTouchEnabled:
		accept_event()
		return
	if mb.pressed:
		_dragFrom = mb.position
	elif _dragFrom != null:
		var dx: float = mb.position.x - _dragFrom.x
		_dragFrom = null
		if dx <= -_pageWidth * SCROLL_THRESHOLD and _curPageId < _numPage - 1:
			scrollToPage(_curPageId + 1)
		elif dx >= _pageWidth * SCROLL_THRESHOLD and _curPageId > 0:
			scrollToPage(_curPageId - 1)
	accept_event()


## pageView.scrollToPage(idx) + the turning event (selectPage)
func scrollToPage(idx: int, animated: bool = true) -> void:
	if idx < 0 or idx >= _numPage:
		return
	if _scrollTween and _scrollTween.is_valid():
		_scrollTween.kill()
	if animated and is_inside_tree():
		_scrollTween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		for i in _pages.size():
			_scrollTween.tween_property(_pages[i], "position:x", (i - idx) * _pageWidth, SCROLL_TIME)
	else:
		for i in _pages.size():
			(_pages[i] as Control).position.x = (i - idx) * _pageWidth
	selectPage(idx)


func getCurPageIndex() -> int:
	return _curPageId


func selectPage(id: int) -> void:
	if _curPageId == id:
		return
	_curPageId = id
	var str_ := ""
	if _mapChannel[id] == CHANNEL.QUIZ:
		str_ = Localization.text("TXT_TITLE_QUIZ")
	else:
		var title := Localization.text(ShopConstant.getChannelNameKey(_mapChannel[id]))
		str_ = StrUtils.formatStr(Localization.text("TXT_HELP_PAY_TITLE_FORMAT"), [title.to_upper()])
	_lbTitle.text = str_
	updateStatusLeftRight()
	if _curDot and id < _dots.size():
		_curDot.position = (_dots[id] as Control).position


func onclickOk() -> void:
	if _status == QUIZ_STATUS.REPLAY:
		for q in _questions:
			q.resetStatus()
		_status = QUIZ_STATUS.IDLE
		_lbBtnOk.text = Localization.text("txt_confirm")
		return
	var needReset := false
	var total := 0
	for q in _questions:
		var score: int = q.getScore()
		total += score
		if score == 0:
			needReset = true
	if total == _questions.size():
		_btnOk.visible = false
		_imgStatus.visible = true
		_zoomPopup(_imgStatus, 0.25, 1.25, 0)
		ChannelMissionModule.getInstance().sendSubmitRequest(1, 0)
	elif needReset:
		_status = QUIZ_STATUS.REPLAY
		_lbBtnOk.text = Localization.text("TXT_RESET_QUIZ")
		for q in _questions:
			q.setLock(true)


func _onBtnCloseClicked() -> void:
	onBtnCloseClicked()


func onBtnCloseClicked() -> void:
	if _isShowing or _isHiding:
		return
	runActionDisappear()


func runActionAppear(_node = null, _callback: Callable = Callable()) -> void:
	show_popup()


func runActionDisappear() -> void:
	hide_popup()


func gotoChannel(channel: int) -> void:
	for i in _mapChannel.size():
		if channel == _mapChannel[i] and i < _numPage:
			scrollToPage(i, false)
			break


func setDoQuest(value: bool) -> void:
	_lbTimer.visible = value
	_panelDots.visible = not value
	if value:
		_pageTouchEnabled = false
		_timeViewer = VIEW_TIME
		updateTime(0)
		_timerOn = true
		_timerAcc = 0
		set_process(true)


func _process(dt: float) -> void:
	if not _timerOn:
		return
	_timerAcc += dt
	if _timerAcc >= 1.0:  # schedule(updateTime, 1)
		var step := _timerAcc
		_timerAcc = 0
		updateTime(step)


func updateTime(dt: float) -> void:
	_timeViewer -= dt
	if _timeViewer <= 0:
		_timeViewer = 0
		_timerOn = false
		set_process(false)
		_lbTimer.visible = false
		_imgCheck.visible = true
		_zoomPopup(_imgCheck, 0.25, 1.0, 0)
		ChannelMissionModule.getInstance().sendSubmitRequest(0, _mapChannel[_curPageId])
	setTime()


func setTime() -> void:
	_lbTimer.text = str(floori(_timeViewer))


func addDotPage() -> void:
	_numPage = _pages.size()
	_dots = []
	var cur := _createImage("mission_Dot_02.png")
	var w := cur.size.x + 10
	var centerP := Vector2(_panelDots.size.x * 0.5, _panelDots.size.y * 0.5)
	for i in _numPage:
		var dot := _createImage("mission_Dot_01.png")
		_panelDots.add_child(dot)
		_dots.append(dot)
	_panelDots.add_child(cur)  # zOrder 1: over the page dots
	_curDot = cur
	EventUiUtils.layoutHorizontal(_dots, centerP, w)
	if _curPageId >= 0:
		_curDot.position = (_dots[_curPageId] as Control).position


## ActionUtils.zoomPopup(node, minScale, normalScale): fade in while zooming past the scale, then settle
static func _zoomPopup(node: Control, minScale: float, normalScale: float, delay: float) -> void:
	node.pivot_offset = node.size * 0.5
	node.modulate.a = 0
	node.scale = Vector2.ONE * minScale
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "modulate:a", 1.0, 0.25)
	t.parallel().tween_property(node, "scale", Vector2.ONE * (normalScale + 0.15), 0.25)
	t.tween_property(node, "scale", Vector2.ONE * (normalScale - 0.1), 0.15)
	t.tween_property(node, "scale", Vector2.ONE * normalScale, 0.1)


static func _createImage(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = ResMgr.getTexture(frame)
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	return img


func handleTouch(sender: BaseButton) -> void:
	if sender == _btnLeft:
		var pageId := _curPageId - 1
		if pageId < 0:
			pageId = _numPage - 1
		scrollToPage(pageId)
	elif sender == _btnRight:
		var pageId := _curPageId + 1
		if pageId > _numPage - 1:
			pageId = 0
		scrollToPage(pageId)


func updateStatusLeftRight() -> void:
	if _curPageId == _numPage - 1:
		_btnRight.disabled = true
		_btnLeft.disabled = false
	elif _curPageId == 0:
		_btnLeft.disabled = true
		_btnRight.disabled = false
	else:
		_btnLeft.disabled = false
		_btnRight.disabled = false


## the quiz page: a ChannelMissionQuiz per question, top-down from 97% of the page; no question: no quiz page
func addQuiz() -> void:
	var questionData := ChannelMissionData.getInstance().getQuestions()
	_questions = []
	if questionData.is_empty():
		_pages.erase(_pageQuiz)
		_pageQuiz.get_parent().remove_child(_pageQuiz)
		_pageQuiz.queue_free()
		_pageQuiz = Control.new()  # the JS keeps a dangling reference; a detached stand-in here
		return
	var pageSize := Vector2(_pageQuiz.offset_right - _pageQuiz.offset_left, _pageQuiz.offset_bottom - _pageQuiz.offset_top)
	var by := pageSize.y * 0.97
	for i in questionData.size():
		var question := ChannelMissionQuiz.new()
		_pageQuiz.add_child(question)
		_questions.append(question)
		question.setData(questionData[i])
		var h := question.getContentSize().y
		EventUiUtils.setPos(question, Vector2(pageSize.x * 0.5, by - i * (h + 15) - h * 0.5))


func getQuestions() -> Array:
	return _questions


func getNumPage() -> int:
	return _numPage
