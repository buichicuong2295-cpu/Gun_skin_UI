## Event36NodeMode — ported from src/game/event/event36/view/Event36NodeMode.js (Event36NodeMode +
## Event36ButtonMode): the paid bet levels as a carousel (NodePayBehavior); the centred one's "dive now" button
## selects the level (when needed) and dives. Switching previews the level and asks the server to select it.
class_name Event36NodeMode
extends NodePayBehavior

const TIME_ACTION := 0.3

var _betLevelId := 0
var _isSliding := false


static func adoptFrom(placeholder: Control) -> Event36NodeMode:
	var c := Event36NodeMode.new()
	EventUiUtils.adopt(c, placeholder)
	c._bindNodePay()
	return c


static func create() -> Event36NodeMode:
	var c := Event36NodeMode.new()
	c.syncAllChild(Ccs.Event36NodeMode)
	c.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(c._rootNode)
	c._bindNodePay()
	return c


func _getButtonWidth() -> float: return ButtonMode.WIDTH
func _getPageTurnActionTime() -> float: return TIME_ACTION


func _ready() -> void:
	_syncData()


func _syncData() -> void:
	if not _node:
		return
	_isSliding = false
	_clearBtns()
	var data := Event36Manager.getInstance().getData()
	var index := 0
	for betLevel in data.getBetLevels():
		if _shouldShowBetLevel(betLevel):
			_addBtn(betLevel, index)
			index += 1
	_doLayout(data.getSelectedBetLevelId())
	_updateBtnState()


func _shouldShowBetLevel(betLevel: Event36BetLevelData) -> bool:
	return betLevel != null and betLevel.getTokenPerTurn() > 0


func _addBtn(betLevelData: Event36BetLevelData, index: int) -> void:
	if not betLevelData:
		return
	var btn := ButtonMode.create()
	btn.setIndex(index)
	_btns.append(btn)
	_node.add_child(btn)
	btn.setData(betLevelData)


func _adjust(selectedBetLevelId: int) -> void:
	if _btns.size() < 1:
		return
	var button = _btns[0]
	if selectedBetLevelId:
		var b = getBtnByBetLevelId(selectedBetLevelId)
		if b:
			button = b
	_node.position.x += -EventUiUtils.getPos(button).x
	_index = button.getIndex()


func _onSwitchButton() -> void:
	var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	_isSliding = false
	_updateBtnState()
	if not button:
		return
	EventBus.dispatchCustomEvent(Event36Constants.Event.PreviewBetLevelChanged, button.getBetLevelId())
	var manager := Event36Manager.getInstance()
	if manager.getData().isDiving():
		return
	if not manager.getNetwork().canSendCmd(ProtoCmd.EVENT_36_SELECT_BET_LEVEL):
		return
	manager.requestSelectBetLevel(button.getBetLevelId())


func _onBtnNextClicked(isAuto: bool = false) -> void:
	if _isSliding or not _checkCanSwitchBtn():
		return
	_isSliding = true
	_updateBtnState()
	super(isAuto)


func _onBtnPrevClicked(isAuto: bool = false) -> void:
	if _isSliding or not _checkCanSwitchBtn():
		return
	_isSliding = true
	_updateBtnState()
	super(isAuto)


func _checkCanSwitchBtn() -> bool:
	return true


func _updateBtnState() -> void:
	super()
	Event36Ui.setAllChildGray(_btnPrev, _btnPrev.disabled)
	Event36Ui.setAllChildGray(_btnNext, _btnNext.disabled)
	_updateDiveTouchState()


func _updateDiveTouchState() -> void:
	for i in _btns.size():
		var btn = _btns[i]
		if is_instance_valid(btn):
			btn.setDiveTouchEnabled(not _isSliding and i == _index)


func getBtnByBetLevelId(betLevelId: int):
	for btn in _btns:
		if is_instance_valid(btn) and btn.getBetLevelId() == betLevelId:
			return btn
	return null


func getCurrentBetLevelId() -> int:
	var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	return button.getBetLevelId() if button else 0


func enableChangeMode(enable: bool) -> void:
	if not enable:
		_btnPrev.disabled = true
		_btnNext.disabled = true
	else:
		_updateBtnState()


# ──────────────────────── Event36ButtonMode (layout Ccs.Event36ButtonMode) ────────────────────────

class ButtonMode extends BaseNode:
	const WIDTH := 233.0
	const TEXT_SIZE := 30
	const TEXT_OUTLINE_SIZE := 1
	const ICON_TOKEN := "event36_token.png"
	const ICON_SCALE := 0.8
	const TEXT_ICON_DX := 4.0
	const PLAY_ICON_SPACING := 5.0
	const PLAY_ICON_OFFSET_Y := -4.0

	var _betLevelId := 0
	var _index := 0
	var _btn: Control
	var _imgPlay: Control
	var _txtPlay: Control
	var _imgPlayIcon: Control
	var _txtMode: TextWithIcon

	static func create() -> ButtonMode:
		var b := ButtonMode.new()
		b.syncAllChild(Ccs.Event36ButtonMode)
		b.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(b._rootNode)
		b._btn = b._nodes.get("_btn")
		b._imgPlay = b._nodes.get("_imgPlay")
		b._txtPlay = b._nodes.get("_txtPlay")
		b._imgPlayIcon = b._nodes.get("_imgPlayIcon")
		b._initCCS()
		b._initEvents()
		b._layoutPlayIcon()
		return b

	func _getTextContainer() -> Control:
		if _imgPlay:
			return _imgPlay
		return _btn if _btn else self

	func _initCCS() -> void:
		var container := _getTextContainer()
		_txtMode = TextWithIcon.create("", Utility.getDefaultFont(), TEXT_SIZE, ICON_TOKEN)
		_txtMode.enableOutline(Color("#000000"), TEXT_OUTLINE_SIZE)
		_txtMode.enableShadow(Color("#000000"), Vector2(1, 1))
		_txtMode.setIconScale(ICON_SCALE)
		_txtMode.setDx(TEXT_ICON_DX)
		container.add_child(_txtMode)
		var p := Vector2(0, -15) if container == self else Vector2(container.size.x * 0.5, container.size.y * 0.5 - 15)
		EventUiUtils.setPos(_txtMode, p)

	func _initEvents() -> void:
		if _btn:
			_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE  # setTouchEnabled(false)
			if _btn is Button:
				(_btn as Button).flat = true  # loadButtonTextures(_btn, "", "", ""): a button with no image
		if _imgPlay:
			GameUtils.initPressableWidget(_imgPlay, _onImgPlayPressed)

	func _onImgPlayPressed() -> void:
		var manager := Event36Manager.getInstance()
		var data := manager.getData()
		var network := manager.getNetwork()
		if not network.canSendCmd(ProtoCmd.EVENT_36_DIVE):
			return
		if data.isDiving():
			return
		var missingToken := manager.getMissingDiveTokenByBetLevelId(_betLevelId)
		if missingToken > 0:
			manager.showPopupOutOfToken(missingToken)
			return
		if data.getSelectedBetLevelId() != _betLevelId:
			if not network.canSendCmd(ProtoCmd.EVENT_36_SELECT_BET_LEVEL):
				return
			data.setPendingDiveBetLevelId(_betLevelId)
			manager.requestSelectBetLevel(_betLevelId)
		manager.requestDive()

	func setDiveTouchEnabled(enable: bool) -> void:
		Event36Ui.setTouchEnabled(_imgPlay, enable)

	func setIndex(index: int) -> void: _index = index
	func getIndex() -> int: return _index
	func getBetLevelId() -> int: return _betLevelId
	## NodePayBehavior.getBtnByModeId / getCurrentModeId
	func getModeId() -> int: return _betLevelId

	func setData(betLevelData: Event36BetLevelData) -> void:
		_betLevelId = betLevelData.getID()
		_txtMode.setString(MeowUtils.formatNumber(betLevelData.getTokenPerTurn()))
		_txtMode.setFontSize(TEXT_SIZE)
		_layoutPlayIcon()

	func _layoutPlayIcon() -> void:
		Event36Ui.layoutIconAfterText(_txtPlay, _imgPlayIcon, PLAY_ICON_SPACING, PLAY_ICON_OFFSET_Y)
