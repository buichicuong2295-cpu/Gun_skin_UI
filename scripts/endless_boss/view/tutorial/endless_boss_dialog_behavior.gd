## EndlessBossDialogBehavior — ported from src/game/endless-boss/view/tutorial/EndlessBossDialogBehavior.js
## A step of a tutorial stage: stage / step ids (its place on the tutorial layer: "stage_<stage>_<step>"),
## message, delay before it shows, delay before it reports done, the shown / finished callbacks.
class_name EndlessBossDialogBehavior
extends BaseNode

var _message := ""
var _firstDelayTime := 0.0
var _delayTime := 0.0
## callback(stageID, stepID, isSkip)
var _callback: Callable = Callable()
var _callbackShow: Callable = Callable()
var _stageID := 0
var _stepID := 0
var _skip := false


func _setIds(stageID: int, stepID: int) -> void:
	_stageID = stageID
	_stepID = stepID


func setVisibleSkip(_v: bool) -> void:
	pass


func getStageKey() -> String:
	return "stage_%d_%d" % [_stageID, _stepID]


func isMe(stageID: int, stepID: int) -> bool:
	return _stageID == stageID and _stepID == stepID


func setCallbackFinished(cb: Callable) -> void: _callback = cb
## when the dialog really shows (after the first delay)
func setCallbackShow(cb: Callable) -> void: _callbackShow = cb


func callbackShow() -> void:
	if _callbackShow.is_valid():
		_callbackShow.call(self)


func setMessage(message: String) -> void: _message = message
func setFirstDelayTime(t: float) -> void: _firstDelayTime = t
func setDelayTime(t: float) -> void: _delayTime = t


func startShow() -> void:
	pass


func startPlay() -> void:
	if _firstDelayTime > 0:
		visible = false
		get_tree().create_timer(_firstDelayTime).timeout.connect(func():
			if is_instance_valid(self):
				startShow())
	else:
		startShow()


func finished() -> void:
	if _delayTime > 0:
		get_tree().create_timer(_delayTime).timeout.connect(func():
			if is_instance_valid(self):
				callback())
		return
	callback()


func callback() -> void:
	if _callback.is_valid():
		var cb := _callback
		_callback = Callable()
		cb.call(_stageID, _stepID, _skip)


func clearNodeHighLight() -> void:
	pass
