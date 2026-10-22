## Event35Widgets — the small parts of Event35Popup and the lobby / room icon:
## - ItemWidget: view/Event35ItemWidget.js (an ItemCell on layout Ccs.Event35ItemWidget: icon + amount in a row)
## - BuffBadgeWidget: view/Event35ItemBuffWidget.js (the "x1.25" badge of a buff pedestal)
## - BuffTokenWidget: view/Event35BuffTokenWidget.js
## - PedestalWidget: view/Event35PedestalWidget.js (a chest + its gifts in a column + the buff badge)
## - Progress: view/Event35Progress.js (torches to the next milestone)
## - Icon: view/Event35Icon.js (torch icon + the bullets-to-next-free-torch bar)
## Widgets are zero-size nodes, origin = the centre of their container (UIUtils.setContainer).
class_name Event35Widgets
extends RefCounted


## the popup if it has the method (hints are shown by the popup)
static func _popupWith(method: String) -> Node:
	var popup = Event35Manager.getInstance().getPopup()
	return popup if popup and popup.has_method(method) else null


static func _zeroSize(n: BaseNode, ccs: String) -> void:
	n.syncAllChild(ccs)
	n.size = Vector2.ZERO
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(n._rootNode)


## AnimationUtils.updateValue(node, from, to, duration, {onProgress})
static func updateValue(node: Node, from: float, to: float, duration: float, onProgress: Callable) -> Tween:
	var t := node.create_tween()
	t.tween_method(func(v: float): onProgress.call(v), from, to, duration)
	return t


# ──────────────────────── Event35ItemWidget ────────────────────────

class ItemWidget extends ItemCell:
	const ICON_MAX_SIZE := 40.0

	var _gift: ItemGiftData = null
	var _tipEnabled := true
	var countTween: Tween = null

	static func create35() -> ItemWidget:
		var w := ItemWidget.new()
		w._initCCS()
		return w

	## ItemCell._initCCS on the compact layout (same node names)
	func _initCCS() -> void:
		syncAllChild(Ccs.Event35ItemWidget)
		size = Vector2.ZERO
		LayoutUtils.freezeAnchors(_rootNode)
		_pnlBackground = ui("_pnlBackground")
		_imgBgr = ui("_imgBgr")
		_imgItem = ui("_imgItem")
		_txtDays = ui("_txtDays")
		_txtAmount = ui("_txtAmount")
		_txtAmount.text = "x0"
		_txtDays.visible = false
		_txtDays.text = "0d"
		_imgBgr.visible = false
		# _wireTip: the whole background takes the tap (no scale animation)
		_pnlBackground.mouse_filter = Control.MOUSE_FILTER_STOP
		_pnlBackground.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
				_onTapped())

	## the label is anchored on its left (ignoreContentAdaptWithSize): it only grows to the right
	func setAmount(itemAmount) -> void:
		_amount = float(itemAmount) if itemAmount != null else 0.0
		_txtAmount.text = GameUtils.formatTextAmountItem(_id, _amount, _maxChar)
		_txtAmount.visible = _amount > 0
		_txtAmount.size = _txtAmount.get_minimum_size()

	func _setScaleItem(_itemId: int) -> void:
		pass

	## boostPct: the next milestone buff, multiplies the shown amount (a preview, the server pays the real one)
	func setGift(gift: ItemGiftData, boostPct: float = 0) -> void:
		_gift = gift
		if not _gift:
			visible = false
			return
		visible = true
		setID(_gift.getID())
		_imgItem.pivot_offset = _imgItem.size * 0.5
		EventUiUtils.fitMin(_imgItem, ICON_MAX_SIZE, ICON_MAX_SIZE)
		var amount := _boostedAmount(_gift, boostPct)
		var days := _gift.getDays()
		setAmount(amount)
		setDays(days)
		_txtAmount.visible = days <= 0 and amount > 0

	func getBoostedAmount(boostPct: float) -> float:
		return _boostedAmount(_gift, boostPct) if _gift else 0.0

	static func _boostedAmount(gift: ItemGiftData, boostPct: float) -> float:
		var amount := gift.getAmount()
		if boostPct > 0:
			amount = floorf(amount * (100 + boostPct) / 100)
		return amount

	func getGift() -> ItemGiftData: return _gift
	func setTipEnabled(enable: bool) -> void: _tipEnabled = enable

	func setTouchEnabled(enable: bool) -> void:
		_pnlBackground.mouse_filter = Control.MOUSE_FILTER_STOP if enable else Control.MOUSE_FILTER_IGNORE

	func _onTapped() -> void:
		if not _tipEnabled or not _gift:
			return
		var popup := Event35Widgets._popupWith("showItemHintAtNode")
		if popup:
			popup.showItemHintAtNode(_gift.getID(), 5, _imgItem, 20)


# ──────────────────────── Event35ItemBuffWidget ────────────────────────

class BuffBadgeWidget extends BaseNode:
	var _gift: ItemGiftData = null
	var _tipEnabled := true
	var _imgBuffBadge: Control
	var _txtBuff: Label

	static func create() -> BuffBadgeWidget:
		var w := BuffBadgeWidget.new()
		Event35Widgets._zeroSize(w, Ccs.Event35ItemBuffWidget)
		w._imgBuffBadge = w.ui("_imgBuffBadge")
		w._txtBuff = w.ui("_txtBuff")
		w._imgBuffBadge.mouse_filter = Control.MOUSE_FILTER_STOP
		w._imgBuffBadge.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
				w._onTapped())
		return w

	func setGift(gift: ItemGiftData) -> void:
		_gift = gift
		if not _gift:
			visible = false
			return
		visible = true
		_refreshLabel()

	func getGift() -> ItemGiftData: return _gift
	func setTipEnabled(enable: bool) -> void: _tipEnabled = enable

	func setTouchEnabled(enable: bool) -> void:
		_imgBuffBadge.mouse_filter = Control.MOUSE_FILTER_STOP if enable else Control.MOUSE_FILTER_IGNORE

	## shown as the multiplier ("x1.25"), as the buff copy says
	func _refreshLabel() -> void:
		var pct := getBuffPercent(_gift.getID())
		_txtBuff.text = ("x" + Event35Data.buffMultiplierText(pct)) if pct > 0 else ""

	func _onTapped() -> void:
		if not _tipEnabled or not _gift:
			return
		var popup := Event35Widgets._popupWith("showBuffHintAtNode")
		if popup:
			popup.showBuffHintAtNode(getBuffPercent(_gift.getID()), _imgBuffBadge, 30)

	static func getBuffPercent(itemId: int) -> float:
		match itemId:
			ItemConstants.ITEM_ID.BUFF_25: return 25.0
			ItemConstants.ITEM_ID.BUFF_50: return 50.0
			ItemConstants.ITEM_ID.BUFF_100: return 100.0
		return 0.0

	static func getItemIdByPercent(percent: float) -> int:
		match int(percent):
			25: return ItemConstants.ITEM_ID.BUFF_25
			50: return ItemConstants.ITEM_ID.BUFF_50
			100: return ItemConstants.ITEM_ID.BUFF_100
		return 0

	static func isBuffItem(itemId: int) -> bool:
		return getBuffPercent(itemId) > 0


# ──────────────────────── Event35BuffTokenWidget ────────────────────────

class BuffTokenWidget extends BaseNode:
	var _buffType := 0

	static func create() -> BuffTokenWidget:
		var w := BuffTokenWidget.new()
		Event35Widgets._zeroSize(w, Ccs.Event35BuffTokenWidget)
		return w

	func setBuffType(type: int) -> void:
		_buffType = type
		var label := ""
		match type:
			Event35Data.BUFF_TYPE.GoldBonus25: label = "+25%"
			Event35Data.BUFF_TYPE.GoldBonus50: label = "+50%"
			Event35Data.BUFF_TYPE.GoldBonus100: label = "+100%"
		(ui("_txtBuffValue") as Label).text = label

	func getBuffType() -> int: return _buffType


# ──────────────────────── Event35PedestalWidget ────────────────────────

## 1 pedestal of a milestone: the chest by variant, the gifts in a column (_items), the buff badge (_itemBuff)
class PedestalWidget extends BaseNode:
	## the NPC stands in the pedestal behind the chest (drawn before _layout)
	const NPC_Z_ORDER := -1
	const ITEM_SCALE := 1.0
	const ITEM_ROW_HEIGHT := 36.0
	const CLAIMED_REWARD_OPACITY := 204

	var _chest: Event35Data.ChestInfo = null
	var _itemWidgets: Array = []  # ItemWidget[]
	var _buffWidget: BuffBadgeWidget = null
	var _isMilestoneClaimed := false
	var _isOpened := false
	var _isDimmed := false
	var _rewardBoostPct := 0.0
	var _layout: Control
	var _imgChest: Control
	var _imgChestBlack: Control
	var _itemBuff: Control
	var _imgBgRewards: Control
	var _items: Control

	## the layout's nested instance (placeholder in the milestone widget)
	static func adoptFrom(placeholder: Control) -> PedestalWidget:
		var p := PedestalWidget.new()
		EventUiUtils.adopt(p, placeholder)
		# the layout previews the pedestals at 35 % opacity: the node's own opacity (setOpacity(255) in _refresh)
		p.modulate = p._rootNode.modulate
		p._rootNode.modulate = Color.WHITE
		p._layout = p.ui("_layout")
		p._imgChest = p.ui("_imgChest")
		p._imgChestBlack = p.ui("_imgChestBlack")
		p._itemBuff = p.ui("_itemBuff")
		p._imgBgRewards = p.ui("_imgBgRewards")
		p._items = p.ui("_items")
		return p

	func getRewardBoostPercent() -> float: return _rewardBoostPct

	func setRewardBoostPercent(pct: float) -> void:
		if _rewardBoostPct == pct:
			return
		_rewardBoostPct = pct
		if _chest:
			_refreshGifts()

	func setChest(chest: Event35Data.ChestInfo) -> void:
		_chest = chest
		_refresh()

	func getChest() -> Event35Data.ChestInfo: return _chest

	func setMilestoneClaimed(claimed: bool) -> void:
		_isMilestoneClaimed = claimed
		_refreshChest()

	func setOpened(opened: bool) -> void:
		if _isOpened == opened:
			return
		_isOpened = opened
		_refreshChest()

	func isOpened() -> bool: return _isOpened
	func getItemsNode() -> Control: return _items
	func getItemWidgets() -> Array: return _itemWidgets
	func getBuffWidget() -> BuffBadgeWidget: return _buffWidget if is_instance_valid(_buffWidget) else null
	func getChestNode() -> Control: return _imgChest

	func setDimmed(dim: bool) -> void:
		_isDimmed = dim
		_refreshChest()

	func _refresh() -> void:
		if not _chest:
			visible = false
			return
		visible = true
		modulate.a = 1
		_refreshChest()
		_refreshGifts()

	func _refreshChest() -> void:
		if not _imgChest or not _chest:
			return
		var variant := _chest.getVariant()
		var texture := Event35Data.getChestOpened(variant) if _isOpened else Event35Data.getChestClosed(variant)
		Utility.reloadImageTexture(_imgChest, texture)
		if _imgChestBlack:
			Utility.reloadImageTexture(_imgChestBlack, texture)
			# only the pedestals NOT landed on of a claimed milestone are darkened
			_imgChestBlack.visible = _isMilestoneClaimed and _isDimmed
		if _imgBgRewards:
			_imgBgRewards.modulate.a = (CLAIMED_REWARD_OPACITY if _isMilestoneClaimed else 255) / 255.0
		if _itemBuff:
			_itemBuff.visible = not _isMilestoneClaimed

	## the buff item -> _itemBuff, the other gifts -> _items (one column)
	func _refreshGifts() -> void:
		if not _items:
			return
		_clearItems()
		_clearBuff()
		for gift in _chest.getGifts():
			if gift:
				_addGiftItem(gift)
		var buffItemId := BuffBadgeWidget.getItemIdByPercent(_chest.getBuffValue())
		if buffItemId:
			_addBuffItem(Event35Data.ChestInfo.createGift({"itemId": buffItemId, "amount": 1}))
		_layoutItemsColumn()

	func _addGiftItem(gift: ItemGiftData) -> void:
		var widget := ItemWidget.create35()
		widget.scale = Vector2(ITEM_SCALE, ITEM_SCALE)
		widget.setGift(gift, _rewardBoostPct)
		_items.add_child(widget)
		_itemWidgets.append(widget)

	func _addBuffItem(gift: ItemGiftData) -> void:
		if not _itemBuff:
			return
		_clearBuff()
		var widget := BuffBadgeWidget.create()
		widget.setGift(gift)
		_itemBuff.add_child(widget)
		_buffWidget = widget

	func _clearItems() -> void:
		for w in _itemWidgets:
			if is_instance_valid(w):
				w.queue_free()
		_itemWidgets = []

	func _clearBuff() -> void:
		if is_instance_valid(_buffWidget):
			_buffWidget.queue_free()
		_buffWidget = null

	## one column centred on the origin of _items
	func _layoutItemsColumn() -> void:
		var n := _itemWidgets.size()
		if n == 0:
			return
		var startY := (n - 1) * ITEM_ROW_HEIGHT * 0.5
		for i in n:
			EventUiUtils.setPos(_itemWidgets[i], Vector2(0, startY - i * ITEM_ROW_HEIGHT))


# ──────────────────────── Event35Progress ────────────────────────

class Progress extends BaseNode:
	const ANIM_DURATION := 0.6

	var _maxProgressWidth := 0.0
	var _nextMilestoneClickHandler: Callable = Callable()
	var _animData: Event35Data = null
	var _animFrom := 0.0
	var _animTo := 0.0
	var _animElapsed := 0.0
	var _animDoneFn: Callable = Callable()
	var _animating := false
	var _imgProgressFull: Control
	var _txtProgress: Label
	var _txtIndex: Label
	var _imgTokenIcon: Control
	var _imgNextMilestone: Control

	static func adoptFrom(placeholder: Control) -> Progress:
		var p := Progress.new()
		EventUiUtils.adopt(p, placeholder)
		p._imgProgressFull = p.ui("_imgProgressFull")
		p._maxProgressWidth = p._imgProgressFull.size.x
		p._txtProgress = p.ui("_txtProgress")
		p._imgNextMilestone = p.ui("_imgNextMilestone")
		p._txtIndex = p._imgNextMilestone.get_node("_txtIndex")
		# the layout names both the torch icon and the next milestone arrow "Image_3_0": the circle "Image_3"
		# round the torch is the anchor
		p._imgTokenIcon = p.ui("_pnlBackground").get_node("Image_3")
		GameUtils.initPressableWidget(p._imgNextMilestone, p._onNextMilestoneClicked)
		return p

	## the torch icon at the start of the bar: where the claimed torches fly
	func getTokenIconNode() -> Control:
		return _imgTokenIcon

	func setNextMilestoneClickHandler(handler: Callable) -> void:
		_nextMilestoneClickHandler = handler

	func _onNextMilestoneClicked() -> void:
		if _nextMilestoneClickHandler.is_valid():
			_nextMilestoneClickHandler.call()

	func syncData(data: Event35Data, displayToken: float = -1) -> void:
		_stopProgressAnim()
		_render(data, displayToken)

	## the bar runs from fromToken to toToken (the milestone flips each time a threshold is passed)
	func playProgressFrom(data: Event35Data, fromToken: float, toToken: float, onDone: Callable = Callable()) -> void:
		_stopProgressAnim()
		if not data or toToken <= fromToken:
			_render(data, toToken)
			if onDone.is_valid():
				onDone.call()
			return
		_animData = data
		_animFrom = fromToken
		_animTo = toToken
		_animElapsed = 0
		_animDoneFn = onDone
		_render(data, fromToken)
		_animating = true

	func _process(dt: float) -> void:
		if not _animating:
			return
		_animElapsed += dt
		var percent: float = min(1.0, _animElapsed / ANIM_DURATION)
		_render(_animData, _animFrom + (_animTo - _animFrom) * percent)
		if percent < 1:
			return
		var onDone := _animDoneFn
		_stopProgressAnim()
		if onDone.is_valid():
			onDone.call()

	func _stopProgressAnim() -> void:
		_animating = false
		_animData = null
		_animDoneFn = Callable()
		_animElapsed = 0

	func _render(data: Event35Data, displayToken: float = -1) -> void:
		var milestones: Array = data.getMilestones() if data else []
		if milestones.is_empty():
			visible = false
			return
		visible = true
		var current: float = max(0.0, data.getToken() if displayToken < 0 else displayToken)
		var milestone := data.getProgressMilestone(current)
		if not milestone:
			_imgProgressFull.visible = true
			UIUtils.setCocosWidth(_imgProgressFull, _maxProgressWidth)
			_txtProgress.visible = false
			_txtIndex.text = "MAX"
			return
		var target: float = max(0.0, milestone.getAccumulateToken())
		var percent: float = clampf(current / target, 0, 1) if target > 0 else 1.0
		var width := _maxProgressWidth if percent >= 1 else _maxProgressWidth * percent
		_imgProgressFull.visible = width > 0
		UIUtils.setCocosWidth(_imgProgressFull, width)
		_txtProgress.visible = true
		_txtProgress.text = MeowUtils.formatNumber(floorf(current), 13, true) + "/" + MeowUtils.formatNumber(target, 13, true)
		var index := milestones.find(milestone)
		_txtIndex.text = Localization.text("txt_event35_milestone_index").replace("%s", str(max(index, 0) + 1))


# ──────────────────────── Event35Icon ────────────────────────

class Icon extends EventItem:
	const REDDOT_Y_RATIO := 0.08

	var _iconView: BaseNode = null
	var _loadingBar: Range = null

	func _init() -> void:
		super()
		_id = EventConstant.EVENT_ID.EVENT_35
		refreshProgress()

	func getBtnFileName() -> String:
		return Event35Data.getIcon()

	## the icon is the Event35Icon layout (torch + progress bar); its _imgIcon is the button
	func _addBtn() -> void:
		_iconView = BaseNode.new()
		Event35Widgets._zeroSize(_iconView, Ccs.Event35Icon)
		_iconView.name = "_iconView"
		add_child(_iconView)
		_iconView.position = Vector2(size.x * 0.5, size.y * 0.5)
		var img: TextureRect = _iconView.ui("_imgIcon")
		_btn = TextureButton.new()
		_btn.name = "_btn"
		_btn.texture_normal = img.texture
		_btn.ignore_texture_size = true
		_btn.stretch_mode = TextureButton.STRETCH_SCALE
		_btn.size = img.size
		_btn.pivot_offset = img.pivot_offset
		_btn.position = img.position
		img.add_sibling(_btn)
		img.visible = false
		GameUtils.initPressableWidget(_btn, onBtnClicked)
		_loadingBar = _iconView.ui("_loadingBar") as Range

	func onBtnClicked(_sender = null) -> void:
		Event35Manager.getInstance().showPopup()

	## the red dot lower than the other events: the torch flame points to the top right
	func adjust() -> void:
		var x := size.x * 0.55 + _btn.size.x * _btn.scale.x * 0.35
		var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * REDDOT_Y_RATIO
		_place(_reddot, x, y)
		_setTimeTextPos(size.x * 0.5, _timeTextY() - 5)

	func getDefaultSize() -> Vector2:
		return Vector2(99, 80)

	## the bar = bullets to the next free torch (Event35Data adds each shot between the server pushes)
	func refreshProgress() -> void:
		if not _loadingBar:
			return
		var progress := Event35Manager.getInstance().getData().getFreeTokenProgress()
		_loadingBar.value = clampf(progress * 100, 0, 100)

	func _onEarnToken() -> void:
		setRedDotVisible(Event35Manager.getInstance().getData().hasReddot())
		refreshProgress()

	func _enter_tree() -> void:
		Event35Manager.getInstance().setIcon(self)

	func _ready() -> void:
		super()
		var refresh := func(_d = null): refreshProgress()
		for ev in [Event35Data.EVENT_FREE_TOKEN_PROGRESS, Event35Data.EVENT_CONTENT_HYDRATED,
				Event35Data.EVENT_UPDATE_TOKEN, Event35Data.EVENT_CYCLE_RESET]:
			EventBus.addListenerToNode(self, ev, refresh)
		refreshProgress()

	func _exit_tree() -> void:
		if Event35Manager.getInstance().getIcon() == self:
			Event35Manager.getInstance().setIcon(null)
