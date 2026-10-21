## TutorialPopup — ported from src/game/tutorial_new/view/TutorialPopup.js (layout Ccs.TutorialPopup)
## class_name TutorialConfirmPopup: event 27 / 28 / 33 have an inner class TutorialPopup (a global one would hide it).
## "Do you want to learn how to play?" with the mermaid teacher (spine): OK / Skip, each with its callback. It closes
## by itself when the tutorial finishes (TUT_VERSION_2_FINISHED). The JS lobby no longer shows it (commented out).
class_name TutorialConfirmPopup
extends PopupBehavior

const POPUP_NAME := "TutorialPopup"

var _yesFunc := Callable()
var _closeFunc := Callable()


static func showPopup(parent: Node, yesCallback: Callable, noCallback: Callable) -> TutorialConfirmPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := TutorialConfirmPopup.new()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.setOkCallback(yesCallback)
	popup.setNoCallback(noCallback)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.TutorialPopup)
	_initPopup(150)
	_addSpine(ui("_nodeChar"))
	(ui("_txtOk") as Label).text = Localization.text("txt_ok")
	(ui("_txtNo") as Label).text = Localization.text("txt_skip")
	(ui("_btnOk") as BaseButton).pressed.connect(onBtnOkClicked)
	(ui("_btnNo") as BaseButton).pressed.connect(onBtnNoClicked)


## the mermaid teacher (res.spine.tien_ca_atlas, 0.5, "animation" looping)
static func _addSpine(nodeChar: Control) -> SpineSprite:
	var spine := SpineUtils.createFromAtlas(Res.spine_tien_ca_atlas)
	if spine == null:
		return null
	spine.name = "spine"
	spine.scale = Vector2.ONE * 0.5
	spine.get_animation_state().set_animation("animation", true, 0)
	nodeChar.add_child(spine)
	return spine


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.TUT_VERSION_2_FINISHED, func(_d): _onTutorialFinished())


func _onTutorialFinished() -> void:
	_close()


func setMessage(_mess: String) -> void:
	(ui("_txtMess") as Label).text = Localization.text("txt_tut_mess_confirm")


func setNoCallback(callback: Callable) -> void:
	_closeFunc = callback


func onBtnNoClicked() -> void:
	if _closeFunc.is_valid():
		var f := _closeFunc
		_closeFunc = Callable()
		f.call()
	_close()


func setOkCallback(callback: Callable) -> void:
	_yesFunc = callback


func onBtnOkClicked() -> void:
	if _yesFunc.is_valid():
		var f := _yesFunc
		_yesFunc = Callable()
		f.call()
	_close()
