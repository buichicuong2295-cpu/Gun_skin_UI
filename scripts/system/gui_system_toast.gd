## GuiSystemToast — ported from src/game/system/ui/GuiSystemToast.js (layout Res.gSystemToast)
## The top-of-screen toast behind PoolFunction SYSTEM_SHOW_TOAST / SYSTEM_HIDE_ALL_TOAST (SystemModule.showSystemToast /
## hideSystemAllToast): fades in on the running scene, stays NOTIFY_COUNT_DOWN s, fades out; texts queue while showing.
##   JS: PoolFunction.doFunc(PoolFunction.SYSTEM_SHOW_TOAST, text)  ->  GD: GuiSystemToast.showSystemToast(text)
class_name GuiSystemToast
extends BaseNode

const NOTIFY_COUNT_DOWN := 1.5  # gc.NOTIFY_COUNT_DOWN

static var _inst: GuiSystemToast = null

var _isShow := false
var _queueText: Array = []
var _timer: SceneTreeTimer = null
var _tween: Tween = null


static func getInstance() -> GuiSystemToast:
	if not is_instance_valid(_inst):
		_inst = GuiSystemToast.new()
	return _inst


## SystemModule.showSystemToast(text)
static func showSystemToast(text: String) -> void:
	getInstance().showGui(text)


## SystemModule.hideSystemAllToast()
static func hideSystemAllToast() -> void:
	if not is_instance_valid(_inst):
		return
	_inst._queueText.clear()
	_inst.hideGui()


func _init() -> void:
	super()
	syncAllChild(Res.gSystemToast)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label: Label = ui("labelInfo")
	Utility._settings(label).font = Utility.getDefaultFont()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _inst == self:
		_inst = null


func showGui(text: String) -> void:
	if _isShow:
		_queueText.append(text)
		return
	_isShow = true
	if get_parent():
		get_parent().remove_child(self)
	var parent := PopupManager.getParentForPopup()
	if not is_instance_valid(parent):
		return
	z_index = 200
	parent.add_child(self)
	# (winW / 2 - bgr.width / 2, winH - 100 - bgr.height / 2): Cocos position of the layer's bottom-left
	var win := GameUtils.getWinSize(self)
	var bgr: Control = ui("imageBgr")
	position = Vector2(win.x * 0.5 - bgr.size.x * 0.5, win.y - (win.y - 100 - bgr.size.y * 0.5) - size.y)
	if text.length() > 100:  # Utility.getDisplayTextByMaxLength(text, 100)
		text = text.substr(0, 97) + "..."
	(ui("labelInfo") as Label).text = text
	_doIn()
	_doCountDownTime()


func _doCountDownTime() -> void:
	var timer := get_tree().create_timer(NOTIFY_COUNT_DOWN)
	_timer = timer
	timer.timeout.connect(func():
		if _timer == timer and is_instance_valid(self) and _isShow:
			_doOut())


func _doIn() -> void:
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)


func _doOut() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.2)
	_tween.tween_callback(hideGui)


func hideGui() -> void:
	_isShow = false
	_timer = null
	if _tween:
		_tween.kill()
		_tween = null
	if get_parent() == null:
		return
	get_parent().remove_child(self)
	_checkQueue()


func _checkQueue() -> void:
	if _queueText.is_empty():
		return
	showGui(_queueText.pop_front())
