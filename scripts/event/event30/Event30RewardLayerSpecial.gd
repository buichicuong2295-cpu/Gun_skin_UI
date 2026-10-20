## Event30RewardLayerSpecial — ported from src/game/event/event30/view/Event30RewardLayer.js
## (Event30RewardLayerSpecial, layout Ccs.Event30RewardLayer): turn rewards (max 4 per row) on a popup with the
## exchange history (Event30HistoryMilestone per exchanged gift) in a horizontal list.
class_name Event30RewardLayerSpecial
extends InboxRewardLayer

var _imgPopup: Control
var _imgRibbon: Control
var _imgHistoryContainer: Control
var _scrollViewHistory: Control
var _nodeGifts: Control
var _spineParticle: EventSpine
var _holderParticle: Control
var _histories: Array = []
var _historyList: ScrollList = null


func _getCCSFile() -> String:
	return Ccs.Event30RewardLayer


func _initCCS() -> void:
	super()
	_imgPopup = ui("_imgPopup")
	_imgRibbon = ui("_imgRibbon")
	_imgHistoryContainer = ui("_imgHistoryContainer")
	_scrollViewHistory = ui("_scrollViewHistory")
	_nodeGifts = ui("_nodeGifts")
	_holderParticle = ui("_spineParticle")
	_spineParticle = EventSpine.attach(_holderParticle, Res.spine_event30_particle_fx)


func _localize() -> void:
	super()
	# Utility.reloadImageTexture(this._imgTitle, "ChucMung_5.png"): this layout has no _imgTitle
	TextUtils.fitTextWidth(_txtClaim, _btnClaim.size.x * 0.9)


func getRootNodeForAnim() -> Control:
	return _imgPopup


func show_layer() -> void:
	Sound.playSoundEffect(SoundEffects.event30_reward)
	var duration := 0.1
	var prepareTime := 0.4
	var delay := 0.0
	for i in _items.size():
		delay = prepareTime + i * 0.1
		RewardActions.scaleIn(_items[i], duration, delay, 0.2)
	var t := create_tween()
	t.tween_interval(duration * 2 + delay)
	t.tween_callback(_onLoadDone)
	var t2 := create_tween()
	t2.tween_interval(0.2)
	t2.tween_callback(func():
		_holderParticle.visible = true
		_spineParticle.setAnimation(0, "idle", true))
	RewardActions.scaleIn(_imgRibbon, 0.1)


func getMaxItems() -> int:
	return 4


func getNCol() -> int:
	return 4


func getNRow() -> int:
	return 2


func getCenterPoint() -> Vector2:
	var s := _layerSize()
	return Vector2(s.x * 0.5, s.y * 0.57)


## items: RewardItemData[]; cells formatted like Event22Utils.formatItemCell (80 x 80), laid out on _nodeGifts
func setItems(items: Array) -> void:
	_itemsData = items.map(_toReward)
	_clearItems()
	for item in _itemsData:
		if not item:
			continue
		var cell := ItemCell.create()
		cell.setID(item.getID())
		cell.setAmount(item.getAmount())
		EventRewardUtils.formatItemCell(cell, Vector2(80, 80))  # Event22Utils.formatItemCell
		LabelStyle.setFontSize(cell._txtAmount, 30)
		cell._refitAmount()
		LabelStyle.setTextColor(cell._txtAmount, Color("#FFFFFF"))
		LabelStyle.enableOutline(cell._txtAmount, Color("#000000"), 2)
		LabelStyle.enableShadow(cell._txtAmount, Color("#000000"), Vector2(1, -1), 0)
		cell.setItemClickedCallback(func(c: ItemCell):
			_hintDelegate.showItemHintAtNode(c.getID(), 5, c.getImgItem(), 50))
		add_child(cell)
		_items.append(cell)
	_gridArgs = [135.0, 150.0, getNCol(), getNRow()]
	_layoutItems()


func _layoutItems() -> void:
	if _gridArgs.is_empty() or not _nodeGifts:
		return
	EventUiUtils.layoutGrid(_items, EventUiUtils.getPos(_nodeGifts), _gridArgs[0], _gridArgs[1], _gridArgs[2], _gridArgs[3])


## histories: ica.proto.event30.ExchangeGiftResult[] {exchangedGiftId, multiplier}
func setHistory(histories: Array) -> void:
	_histories = []
	if _scrollViewHistory is ScrollContainer:
		(_scrollViewHistory as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		(_scrollViewHistory as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	for c in _scrollViewHistory.get_children():
		c.queue_free()
	var modeData := Event30Manager.getInstance().getData().getCurrentModeData()
	var width := 115.0
	var holders := []
	for history in histories:
		if not history:
			continue
		var milestone := HistoryMilestone.create()
		var milestoneData = modeData.getExchangeGiftById(int(history.get("exchangedGiftId", 0))) if modeData else null
		if milestoneData:
			milestone.setInfo(milestoneData, float(history.get("multiplier", 0)))
		# one fixed-size slot per entry (the milestone origin is its centre)
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(width, _scrollViewHistory.size.y)
		slot.size = slot.custom_minimum_size
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(milestone)
		milestone.position = slot.size * 0.5
		holders.append(slot)
		_histories.append(milestone)
	var nCol := _histories.size()
	_historyList = ScrollList.new()
	_historyList.axis = ScrollList.Axis.HORIZONTAL
	_historyList.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_historyList.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_historyList.item_align = ScrollList.ItemAlign.CENTER
	_scrollViewHistory.add_child(_historyList)
	# nCol < 4: centred (meow.utils.layoutGrid), else left to right from the start
	if nCol < 4 and nCol > 0:
		var pad := Control.new()
		pad.custom_minimum_size = Vector2((_scrollViewHistory.size.x - nCol * width) * 0.5, 1)
		pad.size = pad.custom_minimum_size
		holders.push_front(pad)
	_addHistoryItems.call_deferred(holders)


func _addHistoryItems(holders: Array) -> void:
	if not is_instance_valid(_historyList):
		return
	for h in holders:
		_historyList.add_item(h)


func _collectItems() -> void:
	super()
	RewardActions.fadeTo(_imgHistoryContainer, 0.3, 0)


func _onBtnClaimClicked() -> bool:
	if not _isShownDone or _isClaiming:
		return false
	_isClaiming = true
	_collectItems()
	_bgr.modulate.a = 0.5
	RewardActions.fadeTo(_imgRibbon, 0.1, 0)
	RewardActions.scaleOut(_btnClaim, 0.1)
	return true


# ──────────────────────── Event30HistoryMilestone (layout Ccs.Event30HistoryMilestone) ────────────────────────

class HistoryMilestone extends BaseNode:
	var _info = null

	static func create() -> HistoryMilestone:
		var m := HistoryMilestone.new()
		m.syncAllChild(Ccs.Event30HistoryMilestone)
		m.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(m._rootNode)
		return m

	func getID() -> int:
		return _info.getID() if _info else -1

	func setInfo(info, multi: float) -> void:
		_info = info
		var txtMulti: Label = ui("_txtMulti")
		txtMulti.text = "x" + MeowUtils.formatNumber(multi, 7, true)
		txtMulti.visible = multi > 1
		TextUtils.fitTextWidth(txtMulti, 50)
		var token = info.getTokens()[0]
		var img: Control = ui("_imgToken")
		Utility.reloadImageTexture(img, ItemUtils.getItemImage(token.getID()))
		EventUiUtils.fitMin(img, 80, 80)
		(ui("_txtXValue") as Label).text = "x" + MeowUtils.formatNumber(token.getAmount(), 3, true)
