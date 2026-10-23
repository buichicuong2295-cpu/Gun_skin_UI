## ChannelMissionAnswer — ported from src/game/channelMission/view/channelMissionAnswer.js (layout Res.missionAnswer)
## One choice of a quiz question: tap = select (the delegate's onClickAnswer), the selected look, the right / wrong
## mark once checked. The node's origin is the centre of _imgBgr (zero-size Cocos root).
class_name ChannelMissionAnswer
extends BaseNode

const COLOR_ACTIVE := Color("#ffffff")
const COLOR_INACTIVE := Color("#96C7FF")

var _delegate = null  # ChannelMissionQuiz
var _id := 0
var _correct := false
var _imgBgr: Control
var _lbContent: Label
var _imgStatus: Control


func _init() -> void:
	super()
	syncAllChild(Res.missionAnswer)
	_imgBgr = ui("_imgBgr")
	_lbContent = ui("_lbContent")
	_imgStatus = ui("_imgStatus")
	_imgBgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgBgr.gui_input.connect(func(e: InputEvent):
		var mb := e as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			onClick())
	_imgStatus.visible = false
	setActive(false)


## setContainer(_imgBgr): the size of the answer
func getContentSize() -> Vector2:
	return _imgBgr.size


func setDelegate(delegate) -> void:
	_delegate = delegate


func onClick() -> void:
	if _delegate:
		_delegate.onClickAnswer(self)


func setContent(text: String) -> void:
	_lbContent.text = text


func setId(id: int) -> void: _id = id
func getId() -> int: return _id


func setActive(value: bool) -> void:
	_imgStatus.visible = false
	UIUtils.loadTexture(_imgBgr, "mission_quiz_1.png" if value else "mission_quiz_2.png")  # with the old size
	Utility.setTextColor(_lbContent, COLOR_ACTIVE if value else COLOR_INACTIVE)


func setCorrect(value: bool) -> void:
	_imgStatus.visible = true
	_correct = value
	Utility.reloadImageTexture(_imgStatus, "check_in_checkbox.png" if value else "check_in_checkbox2.png")


func reset() -> void:
	_imgStatus.visible = false
	setActive(false)


func isCorrect() -> bool:
	return _correct
