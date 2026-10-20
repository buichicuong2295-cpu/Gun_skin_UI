## Event22RewardLayerSpecial — ported from src/game/event/event22/view/Event22RewardLayer.js (Event22RewardLayerSpecial,
## layout Res.ccs_event_event22_RewardPopup): turn rewards (2 x 2) under spot lights, with the exchange history list.
class_name Event22RewardLayerSpecial
extends InboxRewardLayer

var _imgHistoryContainer: Control
var _scrollViewHistory: Control
var _effectSpotLight: EffectSpotLight = null
var _histories: Array = []
var _historyList: ScrollList = null


func _getCCSFile() -> String:
	return Res.ccs_event_event22_RewardPopup


func _initCCS() -> void:
	super()
	_imgHistoryContainer = ui("_imgHistoryContainer")
	_scrollViewHistory = ui("_scrollViewHistory")


func _init_() -> void:
	super()
	_initEffectSpotLight()


func _localize() -> void:
	super()
	if _imgTitle:
		Utility.reloadImageTexture(_imgTitle, "ChucMung_5.png")


func _initEffectSpotLight() -> void:
	_effectSpotLight = EffectSpotLight.create()
	add_child(_effectSpotLight)
	move_child(_effectSpotLight, 1)  # z -1: behind the layout, above the black layer


func _ready() -> void:
	super()
	var s := _layerSize()
	_effectSpotLight.setY(s.y * 0.3)
	_effectSpotLight.position = Vector2(s.x * 0.5, s.y)  # Cocos (width * 0.5, 0)


func show_layer() -> void:
	super()
	_effectSpotLight.run()
	Sound.playSoundEffect(SoundEffects.victory_1)


func getDelegate() -> Object:
	return Event22Module.getInstance().getPopup()


func getMaxItems() -> int:
	return 4


func getNCol() -> int:
	return 2


func getNRow() -> int:
	return 2


func getCenterPoint() -> Vector2:
	var s := _layerSize()
	return Vector2(s.x * 0.5, s.y * 0.57)


func setItems(items: Array) -> void:
	_itemsData = items.map(_toReward)
	_clearItems()
	var n := _itemsData.size()
	var nScale := 1.0 if n > 2 else 1.2
	for item in _itemsData:
		if not item:
			continue
		var cell := ItemCell.create()
		cell.setID(item.getID())
		cell.setAmount(item.getAmount())
		cell.scale = Vector2(nScale, nScale)
		Event22Utils.formatItemCell(cell, Vector2(100, 100))
		LabelStyle.setFontSize(cell._txtAmount, 28)
		cell._refitAmount()
		cell.setItemClickedCallback(func(c: ItemCell):
			_hintDelegate.showItemHintAtNode(c.getID(), 5, c.getImgItem(), 50))
		add_child(cell)
		_items.append(cell)
	_gridArgs = [150 * nScale, 150 * nScale, getNCol(), getNRow()]
	_layoutItems()


func _layoutItems() -> void:
	if _gridArgs.is_empty():
		return
	var s := _layerSize()
	var center := Vector2(s.x * 0.5, s.y * 0.5) if _items.size() <= 2 else getCenterPoint()
	EventUiUtils.layoutGrid(_items, center, _gridArgs[0], _gridArgs[1], _gridArgs[2], _gridArgs[3])


## histories: Event22NetworkHandler.ExchangeResult[] — one 420 x 70 row each, top to bottom
func setHistory(histories: Array) -> void:
	_histories = []
	if _scrollViewHistory is ScrollContainer:
		(_scrollViewHistory as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		(_scrollViewHistory as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	for c in _scrollViewHistory.get_children():
		c.queue_free()
	var modeData := Event22Data.getInstance().getCurrentModeData()
	var rows := []
	for history in histories:
		if not history:
			continue
		var milestone := HistoryMilestone.create()
		var milestoneData = modeData.getExchangeGiftById(history.exchangeGiftId) if modeData else null
		if milestoneData:
			milestone.setInfo(milestoneData, history.xValue)
		var row := Control.new()
		row.custom_minimum_size = Vector2(_scrollViewHistory.size.x, 70)
		row.size = row.custom_minimum_size
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(milestone)
		milestone.position = row.size * 0.5
		rows.append(row)
		_histories.append(milestone)
	_historyList = ScrollList.new()
	_historyList.separation = 0
	_historyList.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_historyList.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scrollViewHistory.add_child(_historyList)
	_addHistoryRows.call_deferred(rows)


func _addHistoryRows(rows: Array) -> void:
	if is_instance_valid(_historyList):
		for r in rows:
			_historyList.add_item(r)


func _collectItems() -> void:
	super()
	RewardActions.fadeTo(_imgHistoryContainer, 0.3, 0)


# ──────────────────────── Event22HistoryMilestone (layout Res.ccs_event_event22_HistoryMilestone) ────────────────────────

class HistoryMilestone extends BaseNode:
	var _info = null
	var _tokens: Array = []

	static func create() -> HistoryMilestone:
		var m := HistoryMilestone.new()
		m.syncAllChild(Res.ccs_event_event22_HistoryMilestone)
		m.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(m._rootNode)
		return m

	func getID() -> int:
		return _info.getID() if _info else -1

	func setInfo(info, multi: float) -> void:
		_info = info
		var txtMulti: Label = ui("_txtMulti")
		txtMulti.text = "x" + MeowUtils.formatNumber(multi, 7, true)
		TextUtils.fitTextWidth(txtMulti, 50)
		setTokens(info.getTokens())

	func setTokens(tokens: Array) -> void:
		_tokens = []
		var node: Control = ui("_nodeTokens")
		for c in node.get_children():
			c.queue_free()
		for token in tokens:
			for k in int(token.getAmount()):
				var item := ItemCell.create()
				item.setID(token.getID())
				item.setAmount(1)
				_tokens.append(item)
				node.add_child(item)
				Event22Utils.formatItemCell(item, Vector2(80, 80))
				item._txtAmount.visible = false
		EventUiUtils.layoutHorizontal(_tokens, Vector2.ZERO, 70)
