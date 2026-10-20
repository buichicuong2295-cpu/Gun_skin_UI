## PopupConfirmWithEmo — ported from src/popup/view/PopupConfirmWithEmo.js
## Message + emoticon + Yes / No. Touch-outside and back key only work once the show animation is done
## (listeners added in the showPopup callback, like JS). Back key also calls the cancel func.
class_name PopupConfirmWithEmo
extends BaseNode

var imagePannel: Control
var imageEmo: TextureRect
var labelMessage: Label
var labelYes: Label
var labelNo: Label
var btnYes: BaseButton
var btnNo: BaseButton
var btnClose: BaseButton

var _noFunc: Callable
var _yesFunc: Callable
var _cancelFunc: Callable
var _closeFunc: Callable
var isLock := false
var _listening := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_onTouch)
	syncAllChild(Res.PopConfirmWithEmo)
	updateChild()
	initBlackBacground()
	localize()
	initState()
	imagePannel.mouse_filter = Control.MOUSE_FILTER_STOP


func updateChild() -> void:
	imagePannel = ui("imagePannel")
	imageEmo = ui("imageEmo")
	labelMessage = ui("labelMessage")
	labelYes = ui("labelYes")
	labelNo = ui("labelNo")
	btnYes = ui("btnYes")
	btnNo = ui("btnNo")
	btnClose = ui("btnClose")


func initState() -> void:
	setBtnCloseVisible(false)
	Utility.setTextBtnOrange(labelYes)
	Utility.setTextBtnOrange(labelNo)


func initBlackBacground() -> void:
	var layer := ColorRect.new()
	layer.name = "black_layer"
	layer.color = Color8(0, 0, 0, 150)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := size if size != Vector2.ZERO else get_viewport_rect().size
	layer.size = s * 1.5
	layer.position = (_rootNode.size - layer.size) * 0.5
	_rootNode.add_child(layer)
	_rootNode.move_child(layer, 0)


func localize() -> void:
	labelYes.text = Localization.text("ok_text")
	labelNo.text = Localization.text("cancel_text")


func onTouchEndEvent(sender: Control) -> void:
	if sender == btnClose:
		onBtnCloseClicked()
	elif sender == btnYes:
		onBtnYesClicked()
	elif sender == btnNo:
		onBtnNoClicked()


func _onTouch(event: InputEvent) -> void:
	if not _listening or isLock:
		return
	var released: bool = (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and not event.pressed)
	if released:
		onBtnCloseClicked()


func _unhandled_input(event: InputEvent) -> void:
	if _listening and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		onBackKeyPressed()


func onBackKeyPressed() -> void:
	runActionDisappear()
	if _cancelFunc.is_valid():
		_cancelFunc.call()


func onBtnCloseClicked() -> void:
	runActionDisappear()
	if _closeFunc.is_valid():
		var f := _closeFunc
		_closeFunc = Callable()
		f.call()


func onBtnYesClicked() -> void:
	runActionDisappear()
	if _yesFunc.is_valid():
		var f := _yesFunc
		_yesFunc = Callable()
		f.call()


func onBtnNoClicked() -> void:
	runActionDisappear()
	if _noFunc.is_valid():
		var f := _noFunc
		_noFunc = Callable()
		f.call()


func setMessage(message: String) -> void:
	labelMessage.text = message


func getMessage() -> String:
	return labelMessage.text


func setEmo(file_name: String, tex_type: int = 0) -> void:
	UIUtils.loadTexture(imageEmo, file_name, tex_type)


func setBtnCloseVisible(v: bool) -> void:
	btnClose.visible = v


func setNoFunc(f: Callable) -> void:
	_noFunc = f


func setYesFunc(f: Callable) -> void:
	_yesFunc = f


func setCloseFunc(f: Callable) -> void:
	_closeFunc = f


func setCancelFunc(f: Callable) -> void:
	_cancelFunc = f


func setStringYes(s: String) -> void:
	labelYes.text = s


func setStringNo(s: String) -> void:
	labelNo.text = s


func setBtnFontSize(fontSize: int) -> void:
	Utility._settings(labelNo).font_size = fontSize  # LabelSettings win over theme overrides
	Utility._settings(labelYes).font_size = fontSize


## single-button layouts move the remaining button to the centre (positions as in JS)
func setBtnYesVisible(v: bool) -> void:
	btnYes.visible = v
	UIUtils.setCocosX(btnNo, imagePannel.size.x * (0.6986 if v else 0.5))


func setBtnNoVisible(v: bool) -> void:
	btnNo.visible = v
	UIUtils.setCocosX(btnYes, imagePannel.size.x * (0.3102 if v else 0.5))


func runActionAppear(delay = 0.0, _callback: Callable = Callable()) -> void:
	visible = false
	var start := func():
		visible = true
		ActionGame.showPopup(_rootNode, func(): _listening = true)
	if delay > 0:
		get_tree().create_timer(delay).timeout.connect(start)
	else:
		start.call()


func runActionDisappear() -> void:
	_listening = false
	ActionGame.scaleOut(btnClose)
	ActionGame.hidePopup(_rootNode, queue_free)
