## Event36Tool — ported from src/game/event/event36/view/Event36Tool.js (layout Ccs.Event36Tool)
## A dive tool box (mine detector: reveals whether the next tier is safe; buoy: survives one bomb): name, price
## (token / diamond, or free), uses left this turn, state (available / used, waiting for the dive / used / locked),
## an info call out. Tapping an available tool sends its request.
class_name Event36Tool
extends BaseNode

const Type := {MINE_DETECTOR = "mineDetector", BUOY = "buoy"}
const CostType := {TOKEN = "token", DIAMOND = "diamond"}
const State := {AVAILABLE = "available", USED_BEFORE_DIVE = "usedBeforeDive", USED_AFTER_DIVE = "usedAfterDive",
	LOCKED = "locked"}

const ICON_TOKEN := "event36_token.png"
const ICON_DIAMOND := "common_small_diamond.png"
const PRICE_FONT_SIZE := 26
const PRICE_OUTLINE_COLOR := Color8(23, 54, 120)
const PRICE_OUTLINE_SIZE := 1
const PRICE_ICON_DX := 4.0
const STATE_TEXT_MAX_WIDTH := 125.0
const SAFE_PERCENT_MAX := 100.0
const INFO_CALLOUT_AUTO_HIDE_TIME := 3.0

var _type := ""
var _name := ""
var _icon := ""
var _price := 0.0
var _amount := 0.0
var _freeAmount := 0.0
var _usedCount := 0.0
var _limitCount := 0.0
var _costType: String = CostType.TOKEN
var _eventData: Event36Data = null
var _tierData: Event36TierData = null
var _normalTierList: Array = []
var _isFreeDive := false
var _available := false
var _active := false

var _imgBox: Control
var _imgBoxShadow: Control
var _imgIconTool: Control
var _imgIconShadow: Control
var _txtToolName: Label
var _txtPrice: TextWithIcon = null
var _txtRemain: Node
var _txtUsed: Label
var _txtUnavailable: Label
var _imgCheck: Control
var _imgLock: Control
var _layoutInfoBox: Control
var _infoCallOut: GuiCallOut = null
var _spineFx: EventSpine = null
var _holderFx: Control


static func adoptFrom(placeholder: Control) -> Event36Tool:
	var t := Event36Tool.new()
	EventUiUtils.adopt(t, placeholder)
	t._bind()
	return t


static func create() -> Event36Tool:
	var t := Event36Tool.new()
	t.syncAllChild(Ccs.Event36Tool)
	t.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(t._rootNode)
	t._bind()
	return t


func _bind() -> void:
	_imgBox = _nodes.get("_imgBox")
	_imgBoxShadow = _nodes.get("_imgBoxShadow")
	_imgIconTool = _nodes.get("_imgIconTool")
	_imgIconShadow = _nodes.get("_imgIconShadow")
	_txtToolName = _nodes.get("_txtToolName")
	_txtRemain = _nodes.get("_txtRemain")
	_txtUsed = _nodes.get("_txtUsed")
	_txtUnavailable = _nodes.get("_txtUnavailable")
	_imgCheck = _nodes.get("_imgCheck")
	_imgLock = _nodes.get("_imgLock")
	_layoutInfoBox = _nodes.get("_layoutInfoBox")
	_holderFx = _nodes.get("_spineFx")
	if _holderFx:
		_spineFx = EventSpine.attach(_holderFx, Res.spine_event36_fx_board, "animation", true)
	_initCCS()
	_initEvents()


## _txtPrice becomes a TextWithIcon at the layout text's place
func _initCCS() -> void:
	var txtPrice: Control = _nodes.get("_txtPrice")
	if not txtPrice:
		return
	var parent := txtPrice.get_parent()
	_txtPrice = TextWithIcon.create("", Utility.getDefaultFont(), PRICE_FONT_SIZE, ICON_TOKEN)
	_txtPrice.name = "_txtPriceIcon"
	_txtPrice.enableOutline(PRICE_OUTLINE_COLOR, PRICE_OUTLINE_SIZE)
	_txtPrice.setDx(PRICE_ICON_DX)
	parent.add_child(_txtPrice)
	parent.move_child(_txtPrice, txtPrice.get_index() + 1)
	_txtPrice.set_meta(&"_src", txtPrice)
	_placePrice()
	txtPrice.visible = false
	_initInfoCallOut()


## setPosition(txtPrice.getPosition()): the centre of the layout text (laid out in the tree)
func _placePrice() -> void:
	var src: Control = _txtPrice.get_meta(&"_src")
	if is_instance_valid(src):
		_txtPrice.position = src.position + src.size * 0.5


func _ready() -> void:
	if _txtPrice:
		_placePrice.call_deferred()


func _initInfoCallOut() -> void:
	if not _layoutInfoBox:
		return
	_infoCallOut = GuiCallOut.create("", GuiCallOut.TYPE_TOP_LEFT)
	_layoutInfoBox.add_child(_infoCallOut)
	_infoCallOut.position = _layoutInfoBox.size * 0.5
	_infoCallOut.visible = false


func _initEvents() -> void:
	if _imgBox:
		GameUtils.initPressableWidget(_imgBox, _onToolClicked)
	if _layoutInfoBox:
		GameUtils.initPressableWidget(_layoutInfoBox, _onInfoBoxPressed)


## data: {type, name, icon, price, amount, freeAmount, usedCount, limitCount, costType, eventData, tierData,
## normalTierList, isFreeDive, active}
func setData(data: Dictionary) -> void:
	if data.is_empty():
		return
	_type = str(data.get("type", ""))
	_name = str(data.get("name", ""))
	_icon = str(data.get("icon", ""))
	_price = Event36Constants.toNumber(data.get("price"))
	_amount = Event36Constants.toNumber(data.get("amount"))
	_freeAmount = Event36Constants.toNumber(data.get("freeAmount"))
	_usedCount = Event36Constants.toNumber(data.get("usedCount"))
	_limitCount = Event36Constants.toNumber(data.get("limitCount"))
	_costType = str(data.get("costType", CostType.TOKEN))
	_eventData = data.get("eventData")
	_tierData = data.get("tierData")
	_normalTierList = data.get("normalTierList", [])
	_isFreeDive = bool(data.get("isFreeDive", false))
	_active = bool(data.get("active", false))
	_syncData()


func _syncData() -> void:
	Event36Ui.setText(_txtToolName, _name)
	_syncRemain()
	_syncPrice()
	_syncIcon()
	_syncInfoCallOut()
	_fitStateText()
	_syncAvailable()


func _fitStateText() -> void:
	TextUtils.fitTextWidth(_txtUsed, STATE_TEXT_MAX_WIDTH)
	TextUtils.fitTextWidth(_txtUnavailable, STATE_TEXT_MAX_WIDTH)


func _syncInfoCallOut() -> void:
	if not _infoCallOut:
		return
	_infoCallOut.setString(_getInfoCallOutText())
	_infoCallOut.setType(GuiCallOut.TYPE_TOP_LEFT)


func _getInfoCallOutText() -> String:
	var key := ""
	if _type == Type.BUOY:
		key = "txt_event36_guide_bouy"
	elif _type == Type.MINE_DETECTOR:
		key = "txt_event36_guide_detector"
	return Localization.text(key) if key != "" else _name


func _syncRemain() -> void:
	if not _txtRemain:
		return
	var totalCount := _limitCount
	var remainCount := maxf(0, totalCount - _usedCount)
	var v := not _isFreeRemain() and totalCount > 0
	_txtRemain.visible = v
	Event36Ui.setText(_txtRemain, "%d/%d" % [int(remainCount), int(totalCount)] if v else "")


func _isFreeRemain() -> bool:
	return _isFreePrice()


func _syncPrice() -> void:
	var isFreePrice := _isFreePrice()
	if _txtPrice:
		_txtPrice.setString(Localization.text("FREE") if isFreePrice else MeowUtils.formatNumber(_price, 7, true))
	_syncPriceIcon(not isFreePrice)


func _isFreePrice() -> bool:
	return _freeAmount > 0 or (_isFreeDive and _price <= 0)


func _syncPriceIcon(v: bool) -> void:
	if not _txtPrice:
		return
	_txtPrice.setIconVisible(v)
	if not v:
		return
	_txtPrice.setIcon(_getPriceIcon())
	_txtPrice.setIconScale(0.7)


func _getPriceIcon() -> String:
	return ICON_DIAMOND if _type == Type.BUOY else ICON_TOKEN


func _syncAvailable() -> void:
	_available = _checkAvailable()
	modulate.a = 1
	if _layoutInfoBox:
		_layoutInfoBox.modulate.a = 1
	_syncStateVisible()
	_setVisible(_imgBoxShadow, false)


func _syncStateVisible() -> void:
	var state := _getState()
	var showUsedBeforeDive: bool = state == State.USED_BEFORE_DIVE
	var showUsedAfterDive: bool = state == State.USED_AFTER_DIVE
	var showLock: bool = state == State.LOCKED
	_setVisible(_txtPrice, state == State.AVAILABLE)
	_setVisible(_imgCheck, showUsedBeforeDive)
	_setVisible(_imgIconShadow, showUsedAfterDive)
	_setVisible(_txtUsed, showUsedAfterDive)
	_setVisible(_txtUnavailable, showLock)
	_setVisible(_imgLock, showLock)
	_syncSpineFx(showUsedBeforeDive)


func _getState() -> String:
	if _available:
		return State.AVAILABLE
	if not _isUsedThisTurn():
		return State.LOCKED
	return State.USED_BEFORE_DIVE if _isWaitingForDiveAfterUse() else State.USED_AFTER_DIVE


func getState() -> String:
	return _getState()


func _isWaitingForDiveAfterUse() -> bool:
	return _active


func _syncSpineFx(v: bool) -> void:
	_setVisible(_holderFx, v)


## the start of the token flight from the tool
func getIconNode() -> Control:
	return _imgIconTool if _imgIconTool else self


func _syncIcon() -> void:
	if not _imgIconTool or _icon == "":
		return
	UIUtils.loadTexture(_imgIconTool, _icon)
	if _imgIconShadow:
		UIUtils.loadTexture(_imgIconShadow, _icon)


func _onToolClicked() -> void:
	if not _checkAvailable():
		return
	var manager := Event36Manager.getInstance()
	var network := manager.getNetwork()
	if _type == Type.MINE_DETECTOR:
		if not network.canSendCmd(ProtoCmd.EVENT_36_USE_MINE_DETECTOR):
			return
		manager.requestUseMineDetector()
	elif _type == Type.BUOY:
		if not network.canSendCmd(ProtoCmd.EVENT_36_USE_BUOY):
			return
		manager.requestUseBuoy()


func _onInfoBoxPressed() -> void:
	if _infoCallOut:
		_infoCallOut.toggle(INFO_CALLOUT_AUTO_HIDE_TIME)


func _checkAvailable() -> bool:
	if _isActiveFreeDive():
		return false
	if _type == Type.MINE_DETECTOR:
		if _isNextTierAlwaysSafe() or _hasRevealedNextTier() or _isUsedThisTurn():
			return false
		if _freeAmount > 0:
			return true
		return _amount > 0 and _hasEnoughCost()
	if _type == Type.BUOY:
		if _isPriceUnavailable() or _isNextTierAlwaysSafe() or _hasRevealedNextTier() or _isUsedThisTurn():
			return false
		return _freeAmount > 0 or (_amount > 0 and _hasEnoughCost())
	return false


func _isActiveFreeDive() -> bool:
	return _eventData != null and _eventData.isDiving() and _eventData.isCurrentDiveFreeDive()


func _isUsedThisTurn() -> bool:
	return _limitCount > 0 and _usedCount >= _limitCount


func _hasRevealedNextTier() -> bool:
	var tools := _eventData.getTools() if _eventData else null
	return tools != null and tools.getRevealedNextTier() > 0


func _isPriceUnavailable() -> bool:
	return _type == Type.BUOY and _price <= 0 and not _isFreeDive


func _isNextTierAlwaysSafe() -> bool:
	var tierData := _getNextTierData()
	return tierData != null and Event36Constants.toNumber(tierData.getSafePercent()) >= SAFE_PERCENT_MAX


func _getNextTierData() -> Event36TierData:
	if not _tierData:
		return null
	var nextTierIndex := _tierData.getIndex() + 1
	var tierData := _getTierDataFromList(nextTierIndex, _normalTierList)
	if tierData:
		return tierData
	if not _eventData:
		return null
	var currentDive := _eventData.getCurrentDive()
	if currentDive:
		tierData = _eventData.getTierRewardInfoForDive(currentDive, nextTierIndex)
		if tierData:
			return tierData
	return _eventData.getTierInfoByIndex(nextTierIndex)


static func _getTierDataFromList(tierIndex: int, tierList: Array) -> Event36TierData:
	for tier in tierList:
		if tier and tier.getIndex() == tierIndex:
			return tier
	return null


func _hasEnoughCost() -> bool:
	if _price <= 0:
		return true
	if _costType == CostType.DIAMOND:
		return _getUserDiamond() >= _price
	return _eventData != null and _eventData.getToken() >= _price


static func _getUserDiamond() -> float:
	return Event36Constants.toNumber(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0))


static func _setVisible(node: CanvasItem, v: bool) -> void:
	if is_instance_valid(node):
		node.visible = v
