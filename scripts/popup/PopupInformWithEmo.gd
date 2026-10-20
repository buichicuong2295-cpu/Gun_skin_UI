## PopupInformWithEmo — ported from src/popup/view/PopupInformWithEmo.js
## Message + emoticon + OK button. Tap outside / back key close it unless locked; Enter = OK.
## Layout: Res.PopInformWithEmo (native version; web used PopInformWithEmo1).
class_name PopupInformWithEmo
extends BaseNode

var imagePannel: Control
var imageEmo: TextureRect
var labelMessage: Label
var labelOk: Label
var textMessage: CustomRichText  # "text_Message" -> CustomRichText (BaseNode.syncAllChild)
var btnOk: BaseButton
var btnClose: BaseButton

var _okFunc: Callable
var _onClosed: Callable
var _onHide: Callable
var _appearCallFunc: Callable
var isLock := false
var _isShowing := false
var _isHiding := false
var _originMessage := ""


func _init(lock: bool = false) -> void:
	super()
	isLock = lock


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # initTouchListener: swallow every touch, close on release
	gui_input.connect(_onTouch)
	syncAllChild(Res.PopInformWithEmo)
	updateChild()
	initBlackBacground()
	localize()
	initState()
	imagePannel.mouse_filter = Control.MOUSE_FILTER_STOP  # imagePannel.setSwallowTouches/setTouchEnabled(true)
	setRichTextEnabled(false)


func updateChild() -> void:
	imagePannel = ui("imagePannel")
	imageEmo = ui("imageEmo")
	labelMessage = ui("labelMessage")
	labelOk = ui("labelOk")
	textMessage = ui("textMessage")
	btnOk = ui("btnOk")
	btnClose = ui("btnClose")


func initState() -> void:
	setBtnCloseVisible(false)
	Utility.setTextBtnOrange(labelOk)


func localize() -> void:
	labelOk.text = Localization.text("txt_ok")


## black layer 150 alpha, 1.5x the popup size, behind the layout (inside the root node, so it scales with it)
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


func onTouchEndEvent(sender: Control) -> void:
	if sender == btnClose:
		onBtnCloseClicked()
	elif sender == btnOk:
		onBtnOkClicked()


func _onTouch(event: InputEvent) -> void:
	var released: bool = (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and not event.pressed)
	if released and not isLock:
		onBtnCloseClicked()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not isLock:
			runActionDisappear()
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		onBtnOkClicked()


func onBtnCloseClicked() -> void:
	if _isShowing:
		return
	if not isLock:
		runActionDisappear()
		if _onClosed.is_valid():
			_onClosed.call()


func onBtnOkClicked() -> void:
	if not isLock:
		runActionDisappear()
	if _okFunc.is_valid():
		_okFunc.call()


func setMessage(message: String) -> void:
	_originMessage = message
	labelMessage.text = message
	if textMessage:
		textMessage.setString(message)


## setEmo(fileName, texType): sprite-frame or file name; empty hides the emoticon
func setEmo(file_name: String, _tex_type: int = 0) -> void:
	if imageEmo == null:
		return
	if file_name == "":
		imageEmo.visible = false
		return
	imageEmo.visible = true
	var tex := ResMgr.getTexture(file_name)
	if tex:
		imageEmo.texture = tex


func setBtnCloseVisible(v: bool) -> void:
	btnClose.visible = v


func setButtonText(t: String) -> void:
	labelOk.text = t


func setAppearCallFunc(f: Callable) -> void:
	_appearCallFunc = f


func setOkFunc(f: Callable) -> void:
	_okFunc = f


func onClosed(f: Callable) -> void:
	_onClosed = f


func setHideCallback(f: Callable) -> void:
	_onHide = f


func setIsLock(value: bool) -> void:
	isLock = value
	btnClose.visible = not isLock


func setRichTextEnabled(enabled: bool) -> void:
	labelMessage.visible = not enabled
	textMessage.visible = enabled


func setFontSize(font_size: int) -> void:
	labelMessage.label_settings = labelMessage.label_settings.duplicate() if labelMessage.label_settings else LabelSettings.new()
	labelMessage.label_settings.font_size = font_size


func runActionAppear(_node = null, _callback: Callable = Callable()) -> void:
	_isShowing = true
	ActionGame.showPopup(_rootNode, func():
		if _appearCallFunc.is_valid():
			_appearCallFunc.call()
		_isShowing = false)


func runActionDisappear() -> void:
	if _isHiding:
		return
	if _onHide.is_valid():
		var cb := _onHide
		_onHide = Callable()
		cb.call()
	_isHiding = true
	ActionGame.scaleOut(btnClose)
	ActionGame.hidePopup(_rootNode, func():
		_isHiding = false
		queue_free())
