## ChannelMissionQuiz — ported from src/game/channelMission/view/channelMissionQuiz.js (layout Res.missionQuiz)
## A quiz question of the help popup: its step badge, text, the choices (ChannelMissionAnswer, 2 a row), one selected;
## getScore checks it (1 right, 0 wrong, -1 none chosen + a toast); the lock covers it while waiting for a reset.
## The node's origin is the centre of _imgBgr (zero-size Cocos root).
class_name ChannelMissionQuiz
extends BaseNode

var _data: ChannelMissionQuestion = null
var _selected: ChannelMissionAnswer = null
var _answer: Array = []  # ChannelMissionAnswer
var _imgBgr: Control
var _imgQuizStep: Control
var _lbQuizContent: Label
var _imgLock: Control


func _init() -> void:
	super()
	syncAllChild(Res.missionQuiz)
	_imgBgr = ui("_imgBgr")
	_imgQuizStep = ui("_imgQuizStep")
	_lbQuizContent = ui("_lbQuizContent")
	_imgLock = ui("_imgLock")
	# z order: the lock over the answers, the step badge on top
	_imgLock.z_index = 1
	_imgQuizStep.z_index = 2
	setLock(false)


## setContainer(_imgBgr): the size of the question
func getContentSize() -> Vector2:
	return _imgBgr.size


func setContent(text: String) -> void:
	_lbQuizContent.text = text


func setStep(step: int) -> void:
	UIUtils.loadTexture(_imgQuizStep, "mission_step_" + str(step) + ".png")  # with the old size


func setData(data: ChannelMissionQuestion) -> void:
	_data = data
	setContent(data.getQuestion())
	setStep(data.getId())
	addListAnswer(data.getChoices())


func addListAnswer(list: Array) -> void:
	_answer = []
	var w := 0.0
	var h := 0.0
	for i in list.size():
		var answer := ChannelMissionAnswer.new()
		_imgBgr.add_child(answer)
		_answer.append(answer)
		answer.setDelegate(self)
		answer.setContent(str(list[i]))
		answer.setId(i + 1)
		w = answer.getContentSize().x * 1.25
		h = answer.getContentSize().y * 1.1
	var centerPoint := Vector2(_imgBgr.size.x * 0.5, _imgBgr.size.y * 0.32)
	EventUiUtils.layoutGrid(_answer, centerPoint, w, h, 2)


func onClickAnswer(answer: ChannelMissionAnswer) -> void:
	if answer == null:
		return
	_selected = answer
	for a in _answer:
		a.setActive(false)
	answer.setActive(true)


func getScore() -> int:
	var idCorrect := _data.getAnswerID() if _data else -1
	if _selected:
		if _selected.getId() == idCorrect:
			_selected.setCorrect(true)
			return 1
		_selected.setCorrect(false)
		return 0
	var pos := Vector2(_imgBgr.size.x * 0.5, _imgBgr.size.y * 0.35)
	ActionUtils.notifyToast(_imgBgr, 1, Localization.text("TXT_NEED_CHOOSE"), 30, pos)
	return -1


func resetStatus() -> void:
	if _selected:
		_selected.reset()
		_selected = null
	setLock(false)


func setLock(value: bool) -> void:
	_imgLock.visible = value
