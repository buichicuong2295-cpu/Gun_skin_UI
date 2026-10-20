## Event22NodeMode — ported from src/game/event/event22/view/Event22NodeMode.js (Event22NodeMode + Event22ButtonMode,
## layout Res.ccs_event_event22_NodeMode): mode carousel (NodePayBehavior), each mode = token cost with the token icon.
class_name Event22NodeMode
extends NodePayBehavior

const TIME_ACTION := 0.3
const BUTTON_WIDTH := 320.0  # Event22ButtonMode.WIDTH

var _modeId := 0


static func create() -> Event22NodeMode:
	var n := Event22NodeMode.new()
	n.syncAllChild(Res.ccs_event_event22_NodeMode)
	n.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(n._rootNode)
	n._bindNodePay()
	UIUtils.setCocosWidth(n._layout, 260)
	EventUiUtils.setX(n._btnNext, 125)
	EventUiUtils.setX(n._btnPrev, -125)
	return n


func _getButtonWidth() -> float: return BUTTON_WIDTH
func _getPageTurnActionTime() -> float: return TIME_ACTION


func _ready() -> void:
	_syncData()


func _syncData() -> void:
	_clearBtns()
	var data := Event22Data.getInstance()
	var index := 0
	for mode in data.getModes():
		if mode:
			var btn := ButtonMode.create()
			btn.setIndex(index)
			btn.setData(mode)
			_btns.append(btn)
			_node.add_child(btn)
			index += 1
	_doLayout(data.getCurrentMode())
	_updateBtnState()


func _adjust(currentMode: int) -> void:
	_adjustToMode(currentMode)


func _onSwitchButton() -> void:
	var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	if button:
		var modeId: int = button.getModeId()
		Event22Data.getInstance().setCurrentMode(modeId)
		var popup = Event22Module.getInstance().getPopup()
		if popup:
			popup.changeMode(modeId)


func _checkCanSwitchBtn() -> bool:
	return Event22NetworkHandler.getInstance().canSendCmd(PacketId.EVENT22_TURN)


# ──────────────────────── Event22ButtonMode ────────────────────────

## an empty (texture-less, zero-size) button holding "cost + token icon"
class ButtonMode extends Control:
	var _modeId := 0
	var _index := 0
	var _txtMode: TextWithIcon

	static func create() -> ButtonMode:
		var b := ButtonMode.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b._txtMode = TextWithIcon.create("", Utility.getDefaultFont(), 40, ItemUtils.getItemImage(ItemConstants.ITEM_ID.EVENT_22_TOKEN))
		b._txtMode.enableOutline(Color("#000000"), 2)
		LabelStyle.enableShadow(b._txtMode._text, Color("#000000"), Vector2(1, -1))
		b._txtMode.setIconScale(0.6)
		b.add_child(b._txtMode)
		return b

	func setIndex(index: int) -> void: _index = index
	func getIndex() -> int: return _index
	func getModeId() -> int: return _modeId

	func setData(modeData: EventExchangeData.ModeData) -> void:
		_modeId = modeData.getID()
		_txtMode.setString(MeowUtils.formatNumber(modeData.getCost()))
