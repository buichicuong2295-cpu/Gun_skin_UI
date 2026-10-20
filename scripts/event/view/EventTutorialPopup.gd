## EventTutorialPopup — ported from src/game/event/view/EventTutorialPopup.js (base tutorial of events 22 / 30...)
## 4 steps (_nodeStep_1..4 with rich text _txtStep_1..4) that pop in one after another once the popup is shown;
## OK / back key / tap outside closes. Subclasses: _getCCSFile + _getTextStep1..4.
## The JS web-only shift of the rich texts (!cc.sys.isNative) is not applied: the native look is the target.
class_name EventTutorialPopup
extends PopupBehavior

var nodes: Array = []
var _txtSteps: Array = []  # CustomRichText


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(_getCCSFile())
	_initPopup(220)
	_localize()
	nodes = [ui("_nodeStep_1"), ui("_nodeStep_2"), ui("_nodeStep_3"), ui("_nodeStep_4")]
	_hideNodes()


## subclass override
func _getCCSFile() -> String:
	return ""


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnOk"):
		_onBtnCloseClicked()


func _localize() -> void:
	(ui("_txtOk") as Label).text = Localization.text("txt_ok").to_upper()
	var texts := [_getTextStep1(), _getTextStep2(), _getTextStep3(), _getTextStep4()]
	for i in 4:
		var node: Node = ui("_txtStep_%d" % (i + 1))
		# layout labels flagged HtmlText are already rich texts (BaseNode)
		var rich: Node = CustomRichText.createFromText(node as Label) if node is Label else node
		rich.setString(texts[i])
		_txtSteps.append(rich)


## subclass override
func _getTextStep1() -> String: return ""
func _getTextStep2() -> String: return ""
func _getTextStep3() -> String: return ""
func _getTextStep4() -> String: return ""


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


func _onHideDone() -> void:
	super()
	_hideNodes()


func _onShowDone() -> void:
	super()
	_showNodes()
