## Event30NodeMode — ported from src/game/event/event30/view/Event30NodeMode.js (Event30NodeMode + Event30ButtonMode)
## mode carousel (NodePayBehavior): token cost per turn.
class_name Event30NodeMode
extends NodePayBehavior

const TIME_ACTION := 0.3
const BUTTON_WIDTH := 180.0  # Event30ButtonMode.WIDTH

var _modeId := 0


static func adoptFrom(placeholder: Control) -> Event30NodeMode:
	var c := Event30NodeMode.new()
	EventUiUtils.adopt(c, placeholder)
	c._bindNodePay()
	UIUtils.setCocosWidth(c._layout, 120)
	EventUiUtils.setX(c._btnNext, 140)
	EventUiUtils.setX(c._btnPrev, -140)
	return c


func _getButtonWidth() -> float: return BUTTON_WIDTH
func _getPageTurnActionTime() -> float: return TIME_ACTION


func _ready() -> void:
	_syncData()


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


func _addBtn(modeData: EventExchangeData.ModeData, index: int) -> void:
	var btn := ButtonMode.create()
	btn.setIndex(index)
	btn.setData(modeData)
	_btns.append(btn)
	_node.add_child(btn)


func _adjust(currentMode: int) -> void:
	_adjustToMode(currentMode)


func _onSwitchButton() -> void:
	var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	if button:
		var modeId: int = button.getModeId()
		Event30Manager.getInstance().getData().setCurrentMode(modeId)
		var popup = Event30Manager.getInstance().getPopup()
		if popup:
			popup.changeMode(modeId)


func _checkCanSwitchBtn() -> bool:
	return Event30Manager.getInstance().getNetwork().canSendCmd(ProtoCmd.EVENT_30_TURN)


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

	func setData(modeData: EventExchangeData.ModeData) -> void:
		_modeId = modeData.getID()
		_txtMode.text = MeowUtils.formatNumber(modeData.getCost())
		LabelStyle.setFontSize(_txtMode, 40)
