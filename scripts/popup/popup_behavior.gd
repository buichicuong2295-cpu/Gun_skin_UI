## PopupBehavior — ported from src/popup/view/PopupBehavior.js (and RootPopup.js, same behaviour)
## Black background (alpha 180), zoom-in show / fade+scale hide, close on a tap that no widget takes
## (non-touchable widgets are MOUSE_FILTER_IGNORE, see csd2tscn), close on back key (Esc / Android back),
## while showing or hiding every close request is ignored (same guard as _onBtnCloseClicked).
## Subclass: call _initPopup() after syncAllChild(); set _btnClose / _layoutClose from ui(...) before if needed.
## JS show()/hide() are show_popup()/hide_popup() here: CanvasItem already has show()/hide().
class_name PopupBehavior
extends BaseNode

const BGR_ALPHA := 180

var _isShowing := false
var _isHiding := false
var _hideCallback: Callable
var _closeCallback: Callable
var _bgr: ColorRect = null
var _bgrOpacity: float = BGR_ALPHA / 255.0
var _isKeepOnHide := false
var _ignoreAction := false
var _closeEnabled := false  # listeners active (removeEventListeners turns them off)
var _btnClose: BaseButton = null
var _btnClosePanel: Control = null  # a _btnClose that is a touchable panel, not a button
var _layoutClose: Control = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## ovr_rootNode: node animated by show/hide
func ovr_rootNode() -> Control:
	return _rootNode


## _initPopup(bgr_alpha): background, back key, close button, close layout, listeners
func _initPopup(bgr_alpha: int = BGR_ALPHA) -> void:
	_initBgr(bgr_alpha)
	if _btnClose == null and hasUi("_btnClose"):
		_btnClose = ui("_btnClose") as BaseButton
		# some layouts make the close "button" a touchable panel (ccui.Layout / ImageView in the CCS): press it too
		var closeWidget := ui("_btnClose") as Control
		if _btnClose == null and closeWidget and closeWidget.get_signal_connection_list("gui_input").is_empty():
			GameUtils.initPressableWidget(closeWidget, _onBtnCloseClicked)
			_btnClosePanel = closeWidget
	if _btnClose:
		_btnClose.pressed.connect(_onBtnCloseClicked)
	for n in ["_layoutClose", "_layoutBack", "_btnBack"]:
		if _layoutClose == null and hasUi(n):
			_layoutClose = ui(n) as Control
	if _layoutClose:
		_layoutClose.mouse_filter = Control.MOUSE_FILTER_STOP
		_layoutClose.gui_input.connect(_onTapRelease.bind(_onBtnCloseClicked))
	_initEventListeners()


## UIUtils.addBlackLayer(this, alpha): full-screen black layer behind the layout, takes the "outside" taps
func _initBgr(bgr_alpha: int = BGR_ALPHA) -> void:
	_bgr = ColorRect.new()
	_bgr.color = Color(0, 0, 0, 1)
	_bgrOpacity = bgr_alpha / 255.0
	_bgr.modulate.a = _bgrOpacity
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr.gui_input.connect(_onTapRelease.bind(_onBtnCloseClicked))
	add_child(_bgr)
	move_child(_bgr, 0)


## _closeOnTouch: EventUtils.onTouched(this, swallow = true) takes every touch on the screen that no widget of the
## popup swallowed. The black layer (_bgr) gets the taps on the popup's empty parts; the popup node itself (full rect,
## STOP) ends the bubbling of the MOUSE_FILTER_PASS widgets (lists, rows): the press never reaches the lobby carousel
## / room touch (_unhandled_input) behind. The layout root takes no input (csd2tscn), so nothing else stops it.
func _initEventListeners() -> void:
	_closeEnabled = true
	mouse_filter = Control.MOUSE_FILTER_STOP


## removeListener(_touchEvent): the popup no longer swallows (embedded views, hide animation)
func removeEventListeners() -> void:
	_closeEnabled = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Back key: topmost popup gets _unhandled_input first (reverse tree order), like Cocos node-priority listeners
func _unhandled_input(event: InputEvent) -> void:
	if _closeEnabled and visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_onBtnCloseClicked()


func _onTapRelease(event: InputEvent, action: Callable) -> void:
	if not _closeEnabled:
		return
	var released: bool = (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and not event.pressed)
	if released:
		action.call()


func _onBtnCloseClicked() -> void:
	if _isShowing or _isHiding:
		return
	_close()


func _close() -> void:
	_onClose()
	hide_popup()


func _onClose() -> void:
	if _closeCallback.is_valid():
		_closeCallback.call()


func _onHide() -> void:
	if _hideCallback.is_valid():
		_hideCallback.call()


## show()
func show_popup() -> void:
	if _isShowing or _isHiding:
		return
	visible = true
	_isShowing = true
	if ovr_rootNode() and not _ignoreAction:
		playShowAnimation(_onShowDone)
	else:
		_onShowDone()


func playShowAnimation(callback: Callable) -> void:
	ActionGame.doZoomIn(ovr_rootNode(), 0.0, callback)
	if _bgr:
		_bgr.modulate.a = 0.0
		_bgr.create_tween().tween_property(_bgr, "modulate:a", _bgrOpacity, 0.2)


func _onShowDone() -> void:
	_isShowing = false
	_initEventListeners()


## hide()
func hide_popup() -> void:
	if not is_inside_tree() or _isShowing or _isHiding:
		return
	_isHiding = true
	_onHide()
	removeEventListeners()
	if ovr_rootNode() and not _ignoreAction:
		playHideAnimation(_onHideDone)
	else:
		_onHideDone()


func playHideAnimation(callback: Callable) -> void:
	ActionGame.hidePopup(ovr_rootNode(), callback)
	if _bgr:
		_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)


func _onHideDone() -> void:
	_isHiding = false
	if not _isKeepOnHide:
		queue_free()
	else:
		visible = false


func setCloseCallback(callback: Callable) -> void:
	_closeCallback = callback


func setHideCallback(callback: Callable) -> void:
	_hideCallback = callback


func setKeepOnHide(is_keep: bool) -> void:
	_isKeepOnHide = is_keep


func setBtnCloseVisible(v: bool) -> void:
	if _btnClose:
		_btnClose.visible = v
	elif _btnClosePanel:
		_btnClosePanel.visible = v


func setIgnoreAction(ignore: bool) -> void:
	_ignoreAction = ignore
