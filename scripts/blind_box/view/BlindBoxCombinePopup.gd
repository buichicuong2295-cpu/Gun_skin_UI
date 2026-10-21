## BlindBoxCombinePopup — ported from src/game/blind-box/view/BlindBoxCombinePopup.js (layout Ccs.BlindBoxCombinePopup,
## nested BlindBoxCombineAnim): the gun pieces combine into a box (timeline "Combine"), then it hides, asks the
## inventory again and ends the opening flow (the queue's done).
class_name BlindBoxCombinePopup
extends PopupBehavior

var _onCloseDoneCallback := Callable()
var _flowFinished := false


func _init() -> void:
	super()
	syncAllChild(Ccs.BlindBoxCombinePopup)
	_initPopup()
	ui("_combineAnim").visible = false


## (the JS ignores the box id)
func setBoxID(_boxId: int) -> void:
	pass


func setOnCloseDoneCallback(cb: Callable) -> void:
	_onCloseDoneCallback = cb


func _onBtnCloseClicked() -> void:
	pass


func show_popup() -> void:
	super()
	var anim: Control = ui("_combineAnim")
	anim.visible = true
	var ap := anim.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var done := func():
		if is_instance_valid(self):
			hide_popup()
			LobbyModule.getInstance().sendUpdateInventory()
	if ap and ap.has_animation("Combine"):
		ap.play("Combine")
		ap.animation_finished.connect(func(_a): done.call(), CONNECT_ONE_SHOT)
	else:
		get_tree().create_timer(1.0).timeout.connect(done)


func _finishOpeningFlow() -> void:
	if _flowFinished:
		return
	_flowFinished = true
	BlindBoxManager.getInstance().cleanupBlindBoxOpeningFlow()
	var cb := _onCloseDoneCallback
	_onCloseDoneCallback = Callable()
	if cb.is_valid():
		cb.call()


func _onHideDone() -> void:
	super()
	_finishOpeningFlow()


func _exit_tree() -> void:
	_finishOpeningFlow()
