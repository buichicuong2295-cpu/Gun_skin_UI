## Event36TutorialPopup — ported from src/game/event/event36/view/Event36TutorialPopup.js (layout
## Ccs.Event36TutorialPopup, EventTutorialPopup behaviour with 3 steps): the step texts outlined, the steps pop in one
## after another once shown; OK / back key / tap outside closes. (EventTutorialPopup expects 4 steps.)
class_name Event36TutorialPopup
extends PopupBehavior

const STEP_OUTLINE_HTML_COLOR := "#0C3660"
const STEP_3_OUTLINE_HTML_COLOR := "#8C0000"
const STEP_OUTLINE_SIZE := 1

var inShow := false
var nodes: Array = []


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event36TutorialPopup)
	_initPopup(220)
	_localize()
	_initData()


func _initData() -> void:
	inShow = false
	nodes = []
	for n in ["_nodeStep_1", "_nodeStep_2", "_nodeStep_3"]:
		if _nodes.get(n):
			nodes.append(_nodes[n])
	_hideNodes()


func onTouchEndEvent(sender: Control) -> void:
	if sender == _nodes.get("_btnOk"):
		_onBtnCloseClicked()


func _localize() -> void:
	var txtOk: Label = _nodes.get("_txtOk")
	if txtOk:
		txtOk.text = Localization.text("txt_ok").to_upper()
	_setStep("_txtStep_1", _getOutlinedText(_getTextStep1(), STEP_OUTLINE_HTML_COLOR))
	_setStep("_txtStep_2", _getOutlinedText(_getTextStep2(), STEP_OUTLINE_HTML_COLOR))
	_setStep("_txtStep_3", _getOutlinedText(_getTextStep3(), STEP_3_OUTLINE_HTML_COLOR))


## the step texts are HtmlText in the JS layout (the converter may leave a plain Label: it gets one)
func _setStep(nodeName: String, text: String) -> void:
	var node: Node = _nodes.get(nodeName)
	if not node:
		return
	node = Event36Ui.asHtml(node)
	_nodes[nodeName] = node
	Event36Ui.setText(node, text)


static func _getOutlinedText(text: String, outlineColor: String) -> String:
	return "<font outline=" + outlineColor + "," + str(STEP_OUTLINE_SIZE) + ">" + text + "</font>"


func _getTextStep1() -> String:
	return Localization.text("txt_event36_tut_1")


func _getTextStep2() -> String:
	return Localization.text("txt_event36_tut_2")


func _getTextStep3() -> String:
	return Localization.text("txt_event36_tut_3")


func _hideNodes() -> void:
	for node in nodes:
		node.scale = Vector2.ZERO


func _showNodes() -> void:
	var dt := 0.2
	var duration := 0.2
	for i in nodes.size():
		var node: Control = nodes[i]
		if is_instance_valid(node):
			var t := node.create_tween()
			t.tween_interval(i * (dt + duration))
			t.tween_property(node, "scale", Vector2.ONE, duration)


func _onShowDone() -> void:
	super()
	_showNodes()
