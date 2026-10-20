## Event30NodeMode — ported from src/game/event/event30/view/Event30NodeMode.js (Event30NodeMode + Event30ButtonMode)
## with NodePayBehavior (src/ui/NodePayBehavior.js): a carousel of mode buttons (token cost per turn), prev / next
## slide the strip by one button width.
class_name Event30NodeMode
extends BaseNode

const TIME_ACTION := 0.3
const BUTTON_WIDTH := 180.0  # Event30ButtonMode.WIDTH

var _btns: Array = []  # ButtonMode[]
var _index := 0
var _btnWidth := BUTTON_WIDTH
var _pageTurnActionTime := TIME_ACTION
var _modeId := 0
var _layout: Control
var _node: Control
var _btnPrev: BaseButton
var _btnNext: BaseButton


static func adoptFrom(placeholder: Control) -> Event30NodeMode:
	var c := Event30NodeMode.new()
	EventUiUtils.adopt(c, placeholder)
	c._ctor()
	return c


func _ctor() -> void:
	_layout = ui("_layout")
	_node = ui("_node")
	_btnPrev = ui("_btnPrev")
	_btnNext = ui("_btnNext")
	UIUtils.setCocosWidth(_layout, 120)
	_layout.clip_contents = false
	EventUiUtils.setX(_btnNext, 140)
	EventUiUtils.setX(_btnPrev, -140)


func _ready() -> void:
	_syncData()


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnNext:
		_onBtnNextClicked()
	elif sender == _btnPrev:
		_onBtnPrevClicked()


# ──────────────────────── NodePayBehavior ────────────────────────

func _clearBtns() -> void:
	for btn in _btns:
		if is_instance_valid(btn):
			btn.queue_free()
	_btns = []
	EventUiUtils.setX(_node, _layout.size.x * 0.5)


func _onBtnNextClicked() -> void:
	if not _checkCanSwitchBtn():
		return
	_doActionFade(true)
	_index += 1
	_moveNodeBy(-_btnWidth)
	_updateBtnState()


func _onBtnPrevClicked() -> void:
	if not _checkCanSwitchBtn():
		return
	_doActionFade(false)
	_index -= 1
	_moveNodeBy(_btnWidth)
	_updateBtnState()


func _moveNodeBy(dx: float) -> void:
	var t := _node.create_tween()
	t.tween_property(_node, "position:x", _node.position.x + dx, _pageTurnActionTime) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(_onSwitchButton)


func _updateBtnState() -> void:
	_btnPrev.disabled = not (_index > 0)
	_btnNext.disabled = not (_index < _btns.size() - 1)
	_btnPrev.visible = _btns.size() > 1
	_btnNext.visible = _btns.size() > 1


func selectIndex(index: int) -> void:
	index = clampi(index, 0, _btns.size() - 1)
	_index = index
	EventUiUtils.setX(_node, _layout.size.x * 0.5 - EventUiUtils.getPos(_btns[index]).x)
	_updateBtnState()


func _doActionFade(isNext: bool) -> void:
	var btn = _btns[_index] if _index < _btns.size() else null
	var ni := _index + 1 if isNext else _index - 1
	var newBtn = _btns[ni] if ni >= 0 and ni < _btns.size() else null
	if btn:
		btn.modulate.a = 1
		var t: Tween = btn.create_tween()
		t.tween_interval(_pageTurnActionTime * 0.2)
		t.tween_property(btn, "modulate:a", 0.0, _pageTurnActionTime * 0.8)
	if newBtn:
		newBtn.modulate.a = 0
		var t2: Tween = newBtn.create_tween()
		t2.tween_interval(_pageTurnActionTime * 0.2)
		t2.tween_property(newBtn, "modulate:a", 1.0, _pageTurnActionTime * 0.8)


func _doLayout(selectedChannel: int) -> void:
	EventUiUtils.layoutHorizontal(_btns, Vector2(0, 5), _btnWidth)
	_adjust(selectedChannel)


# ──────────────────────── Event30NodeMode ────────────────────────

func _syncData() -> void:
	_clearBtns()
	var data := Event30Manager.getInstance().getData()
	var index := 0
	for mode in data.getModes():
		if mode:
			_addBtn(mode, index)
			index += 1
	_doLayout(data.getCurrentMode())
	_updateBtnState()


func _addBtn(modeData: Event30Data.ModeData, index: int) -> void:
	var btn := ButtonMode.create()
	btn.setIndex(index)
	btn.setData(modeData)
	_btns.append(btn)
	_node.add_child(btn)


func _adjust(currentMode: int) -> void:
	if _btns.is_empty():
		return
	var button: ButtonMode = _btns[0]
	if currentMode:
		var b := getBtnByModeId(currentMode)
		if b:
			button = b
	_node.position.x += -EventUiUtils.getPos(button).x
	_index = button.getIndex()


func _onSwitchButton() -> void:
	var data := Event30Manager.getInstance().getData()
	var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	if button:
		var modeId: int = button.getModeId()
		data.setCurrentMode(modeId)
		var popup = Event30Manager.getInstance().getPopup()
		if popup:
			popup.changeMode(modeId)


func _checkCanSwitchBtn() -> bool:
	return Event30Manager.getInstance().getNetwork().canSendCmd(ProtoCmd.EVENT_30_TURN)


func getBtnByModeId(modeId: int) -> ButtonMode:
	for btn in _btns:
		if btn and btn.getModeId() == modeId:
			return btn
	return null


func getCurrentModeId() -> int:
	var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	return button.getModeId() if button else 0


func enableChangeMode(enable: bool) -> void:
	if not enable:
		_btnPrev.disabled = true
		_btnNext.disabled = true
	else:
		_updateBtnState()


# ──────────────────────── Event30ButtonMode (layout Ccs.Event30ButtonMode) ────────────────────────

class ButtonMode extends BaseNode:
	var _modeId := 0
	var _index := 0
	var _btn: Control
	var _txtMode: Label

	static func create() -> ButtonMode:
		var b := ButtonMode.new()
		b.syncAllChild(Ccs.Event30ButtonMode)
		b.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(b._rootNode)
		b._btn = b.ui("_btn")
		b._btn.mouse_filter = Control.MOUSE_FILTER_IGNORE  # setTouchEnabled(false)
		b._txtMode = Utility.createText("", 40)
		LabelStyle.enableOutline(b._txtMode, Color("#000000"), 2)
		LabelStyle.enableShadow(b._txtMode, Color("#000000"), Vector2(1, -1))
		b._btn.add_child(b._txtMode)
		Utility.setCenter(b._txtMode, Vector2(b._btn.size.x * 0.5, b._btn.size.y * 0.5 - 10), b._btn.size.y)
		return b

	func setIndex(index: int) -> void: _index = index
	func getIndex() -> int: return _index
	func getModeId() -> int: return _modeId

	func setData(modeData: Event30Data.ModeData) -> void:
		_modeId = modeData.getID()
		_txtMode.text = MeowUtils.formatNumber(modeData.getCost())
		LabelStyle.setFontSize(_txtMode, 40)
