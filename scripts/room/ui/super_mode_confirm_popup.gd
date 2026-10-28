## SuperModeConfirmPopup — ported from src/game/room/ui/super-mode/SuperModeConfirmPopup.js (GuiConfirmAction):
## "items in use will be turned off to change the mode" with OK / Cancel / close and a "don't ask again (today)" box.
class_name SuperModeConfirmPopup
extends BaseNode

static var _inst: SuperModeConfirmPopup = null

var dontAskAgain := false
var _onOk := Callable()
var _onCancel := Callable()
var _bgr: Control
var _title: Control
var _imgDontAskAgain: Control


## the open popup, null once it hides or left the tree without hiding (disconnect, screen change)
static func getCurrent() -> SuperModeConfirmPopup:
	return _inst if is_instance_valid(_inst) and _inst.is_inside_tree() else null


func _init() -> void:
	super()
	name = "SuperModeConfirmPopup"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # showDisable
	syncAllChild(Res.superModeConfirmPopup)
	_bgr = ui("imageBgr")
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_title = ui("textTitle")
	_imgDontAskAgain = ui("imageDontAskAgain")
	(ui("labelDontAskAgain") as Label).text = Localization.text("txt_dont_ask_again")
	(ui("labelBtnOkTitle") as Label).text = Localization.text("ok_text")
	(ui("labelBtnCancel") as Label).text = Localization.text("cancel_text")
	_addDim()
	enableDontAskAgain(false)


func _addDim() -> void:
	var dim := ColorRect.new()
	dim.name = "black_layer"
	dim.color = Color8(0, 0, 0, 150)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	CCZOrder.addChild(self, dim, -1)  # showDisable: addChild(fog, -1)


## showGui(message, onOk, onCancel): on the current screen (z 200), zooms in
func showGui(message: String, onOk: Callable = Callable(), onCancel: Callable = Callable()) -> void:
	_inst = self
	_onOk = onOk
	_onCancel = onCancel
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	if get_parent():
		get_parent().remove_child(self)
	z_index = RoomScene.layerZ(200)  # getCurrScreen().addChild(this, 200): a RoomLayer child
	parent.add_child(self)
	setMessage(message)
	ActionGame.showPopup(_rootNode)


## a newer request while the popup is open: its OK / Cancel now run the newest one
func setCallbacks(onOk: Callable, onCancel: Callable) -> void:
	_onOk = onOk
	_onCancel = onCancel


func setMessage(message: String) -> void:
	if _title is CustomRichText:
		(_title as CustomRichText).setString(message)
	elif _title is Label:
		(_title as Label).text = message


func enableDontAskAgain(enable: bool) -> void:
	dontAskAgain = enable
	if _imgDontAskAgain:
		_imgDontAskAgain.visible = enable


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnOk"):
		_close(_onOk)
	elif sender == ui("btnCancel"):
		_close(_onCancel)
	elif sender == ui("btnClose"):
		_close(Callable())
	elif sender == ui("btnDontAskAgain"):
		enableDontAskAgain(not dontAskAgain)


## hideGui: the callback runs first (it reads dontAskAgain), then the popup leaves
func _close(cb: Callable) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cb.is_valid():
		cb.call()
	if _inst == self:
		_inst = null
	ActionGame.hidePopup(_rootNode, queue_free)
