## NocIndexMarketTab — ported from src/game/mini-game/menu/nocindex/view/market/NocIndexMarketTab.js
## (+ NocIndexItemSlot / NocIndexItemSlotBehavior of NocIndexItemSlot.js as the inner class ItemSlot)
## The commodities (ScrollList instead of the ck.TableView): name + price (running) + change %, sparkline, owned,
## profit / loss bar, "Tất tay" (buy all) / "Bán sạch" (sell all) quick orders; a tap elsewhere opens the trade popup.
## The Noc character pops on a price tick (happy when it is good news for the position).
## In the tutorial the taps go to NocIndexTutorialManager.handleTradeButton (only the right quick button counts).
class_name NocIndexMarketTab
extends BaseNode

const SLOT_GAP := 3.0
const LIST_PAD := 12.0
const LIST_TOP_OFFSET := 34.0  # extra top padding: room for the offer icon beside the header timer

var _items: Array = []
var _list: ScrollList = null
var _firstTradeBtn: Control = null
var _firstSellBtn: Control = null


static func adoptFrom(placeholder: Control) -> NocIndexMarketTab:
	var t := NocIndexMarketTab.new()
	EventUiUtils.adopt(t, placeholder)
	return t


## size of the body: the panel takes it, the list is built the first time
func fit(sz: Vector2) -> void:
	NocIndexUi.setPanelSize(ui("_panelContainer"), sz)
	_items = NocIndexData.getInstance().getItems()
	_buildList()
	EventBus.addListenerToNode(self, NocIndexConstants.Event.PriceUpdated, func(_d): _refreshLight())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.UpdateAsset, func(_d): _refreshLight())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.TradeExecuted, func(_d): _refreshFull())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.InfoLoaded, func(_d): _reloadFromData())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.SessionEntered, func(_d): _reloadFromData())


func onTabSelected() -> void:
	pass


func _buildList() -> void:
	var panel: Control = ui("_panelContainer")
	if _list:
		_list.queue_free()
	_list = ScrollList.new()
	_list.separation = SLOT_GAP
	_list.item_align = ScrollList.ItemAlign.CENTER
	_list.clip_contents = true
	panel.add_child(_list)
	_list.position = Vector2.ZERO
	_list.size = panel.size
	_list.item_clicked.connect(_onSlotClicked)
	# setPaddings([LIST_PAD + LIST_TOP_OFFSET, 0, LIST_PAD, 0]): the top always leaves room for the offer icon (it
	# reaches down into the list), offer or not, so the list is not rebuilt when the offer changes
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(1, LIST_PAD + LIST_TOP_OFFSET - SLOT_GAP)
	pad.size = pad.custom_minimum_size
	_list.add_item(pad)
	for i in _items.size():
		var slot := ItemSlot.create()
		_list.add_item(slot)
		slot.setInfo(_items[i])
		if i == 0:
			_firstTradeBtn = slot.ui("_btnBuy")
			_firstSellBtn = slot.ui("_btnSell")
	var padB := Control.new()
	padB.custom_minimum_size = Vector2(1, LIST_PAD - SLOT_GAP)
	padB.size = padB.custom_minimum_size
	_list.add_item(padB)


func _reloadFromData() -> void:
	_items = NocIndexData.getInstance().getItems()
	_buildList()


func _slots() -> Array:
	return _list.get_items().filter(func(c): return c is ItemSlot) if _list else []


func _refreshLight() -> void:
	for s in _slots():
		s.refresh()


func _refreshFull() -> void:
	_refreshLight()


func getFirstTradeButton(side: int = 0) -> Control:
	var b := _firstSellBtn if side == NocIndexConstants.TradeSide.SELL else _firstTradeBtn
	return b if is_instance_valid(b) else null


func _onSlotClicked(item: Control) -> void:
	if not item is ItemSlot:
		return
	var slot: ItemSlot = item
	var side := slot._sideAtTouch(slot.get_global_mouse_position())
	if side >= 0:  # -1: the same tap twice (dedupe)
		_onTradeClicked(slot.getItem(), side)


## side given = a quick button (order at once); none = the trade popup
func _onTradeClicked(item: NocIndexData.Item, side: int) -> void:
	if not item:
		return
	if NocIndexData.getInstance().isTutorialActive():
		NocIndexTutorialManager.getInstance().handleTradeButton(item, side)
		return
	if side:
		_quickTrade(item, side)
		return
	var popup := NocIndexTradePopup.create()
	popup.setItem(item)
	popup.showPopup()


## buy = all in (max buying power), sell = sell all
func _quickTrade(item: NocIndexData.Item, side: int) -> void:
	var S := NocIndexConstants.TradeSide
	if side == S.SELL:
		NocIndexTradeAction.submit(item, S.SELL, item.getOwnedQty())
		return
	var qty := NocIndexUtils.maxBuy(NocIndexData.getInstance().getDisplayCandle(), item.getCurrentPrice())
	if qty < 1:
		NocIndexTradeAction.showNotEnoughCandle()
		return
	NocIndexTradeAction.submit(item, S.BUY, qty)


## NocIndexItemSlot: one commodity row (size of its panel; the layout centred in it)
class ItemSlot extends BaseNode:
	const SPINE_PLAY_COUNT := 2
	const DISABLED_OPACITY := 130
	const CLICK_DEDUPE_MS := 250

	var _item: NocIndexData.Item = null
	var _chart: NocIndexChartWidget = null
	var _spine: SpineSprite = null
	var _spinePlaysLeft := 0
	var _lastTradeAt := 0

	static func create() -> ItemSlot:
		var s := ItemSlot.new()
		s.syncAllChild(Ccs.NocIndexMarketItemSlot)
		s._initSlot()
		return s

	func _initSlot() -> void:
		var panel: Control = ui("_panelContainer")
		size = panel.size
		custom_minimum_size = panel.size
		_rootNode.position = panel.size * 0.5
		mouse_filter = Control.MOUSE_FILTER_PASS
		# the buttons are visuals: the side comes from where the slot was tapped
		for n in ["_btnTrade", "_btnBuy", "_btnSell"]:
			if hasUi(n):
				(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(ui("_txtBuy") as Label).text = Localization.text("txt_noc_index_all_in")
		(ui("_txtSell") as Label).text = Localization.text("txt_noc_index_sell_all")
		if hasUi("_txtOwnedLabel"):
			(ui("_txtOwnedLabel") as Label).text = Localization.text("txt_noc_index_owned")
		_initChart()
		_initSpine()

	## the character, hidden until a price tick; hides again after SPINE_PLAY_COUNT loops
	func _initSpine() -> void:
		var sp := SpineUtils.createFromAtlas(Res.spine_noc_char_atlas)
		if not sp:
			return
		var node: Control = ui("_nodeSpine")
		node.add_child(sp)
		node.visible = false
		_spine = sp
		sp.animation_completed.connect(func(_a, _b, _c):
			_spinePlaysLeft -= 1
			if _spinePlaysLeft <= 0 and is_instance_valid(node):
				node.visible = false)

	## happy when the tick is good news for the position (held + up), else idle
	func _refreshSpineAnim() -> void:
		if not _spine or not _item or not _shouldShowSpine():
			return
		var owned := _item.getOwnedQty() > 0
		_showSpine("happy" if (_item.getLastTickChangeRate() > 0) == owned else "idle")

	## only on held items; holding nothing: one on the item that rose most this tick
	func _shouldShowSpine() -> bool:
		if _item.getLastTickChangeRate() == 0:
			return false
		if _item.getOwnedQty() > 0:
			return true
		var topId := 0
		var topRate := 0.0
		for it in NocIndexData.getInstance().getItems():
			if it.getOwnedQty() > 0:
				return false
			var r: float = it.getLastTickChangeRate()
			if r > topRate:
				topRate = r
				topId = it.getID()
		return topId != 0 and topId == _item.getID()

	func _showSpine(n: String) -> void:
		_spinePlaysLeft = SPINE_PLAY_COUNT
		(ui("_nodeSpine") as Control).visible = true
		var st := _spine.get_animation_state()
		st.set_animation(n, false, 0)
		for i in range(1, SPINE_PLAY_COUNT):
			st.add_animation(n, 0, false, 0)

	## the sparkline takes the size of _imgMask (centred on _nodeChart), the mask hides
	func _initChart() -> void:
		var mask: Control = ui("_imgMask")
		var sz := mask.size if mask else Vector2(147, 129)
		mask.visible = false
		_chart = NocIndexChartWidget.create(sz, true)
		(ui("_nodeChart") as Control).add_child(_chart)
		if hasUi("_imgMask2"):
			CCZOrder.setLocalZOrder(ui("_imgMask2"), 1)  # over the chart, inside _nodeChart only

	func _updateChart() -> void:
		var data := NocIndexData.getInstance()
		_chart.setTimeRange(data.getSessionStartTs(), data.getSessionEndTs())
		_chart.setHistory(_item.getPriceHistory())
		_chart.setCurrentPrice(_item.getCurrentPrice())

	func setInfo(item: NocIndexData.Item) -> void:
		_item = item
		refresh()

	func refresh() -> void:
		if not _item:
			return
		(ui("_txtName") as Label).text = _item.getName()
		NocIndexUtils.tweenLabelNumber(self, ui("_txtPrice"), _item.getCurrentPrice(), NocIndexUtils.PRICE_ANIM_SEC, NocIndexUtils.formatPrice)
		var owned := _item.getOwnedQty()
		(ui("_txtOwnedQty") as Label).text = "x" + NocIndexUtils.formatCandle(owned)
		(ui("_btnSell") as Control).modulate.a = 1.0 if owned > 0 else DISABLED_OPACITY / 255.0
		if _item.getIcon() != "":
			Utility.reloadImageTexture(ui("_imgIcon"), _item.getIcon())
		var rate := _item.getLastTickChangeRate()
		var diff: Label = ui("_txtDiff")
		diff.text = ("+" if rate > 0 else "") + String.num(rate * 100, 2).pad_decimals(2) + "%"
		Utility.setTextColor(diff, NocIndexUtils.colorTextByDelta(rate))
		# profit / loss only when held
		var pnlBg: Control = ui("_imgPnlBg")
		pnlBg.visible = owned > 0
		var pnl := _item.getPnl()
		var pnlRate := _item.getPnlRate()
		(ui("_txtPnlLabel") as Label).text = Localization.text("txt_noc_index_profit" if pnl >= 0 else "txt_noc_index_loss")
		(ui("_txtPnl") as Label).text = NocIndexUtils.formatCandle(absf(pnl)) + " (" + ("+" if pnlRate >= 0 else "") \
			+ String.num(pnlRate * 100, 2).pad_decimals(2) + "%)"
		NocIndexUtils.applyPnlBgFrame(pnlBg, pnl)
		_refreshSpineAnim()
		_updateChart()

	func getItem() -> NocIndexData.Item:
		return _item

	## a quick button under the finger -> its side; sell all only when something is held
	func _sideAtTouch(globalPos: Vector2) -> int:
		var now := Time.get_ticks_msec()
		if now - _lastTradeAt < CLICK_DEDUPE_MS:
			return -1
		_lastTradeAt = now
		var S := NocIndexConstants.TradeSide
		if _hit(ui("_btnBuy"), globalPos):
			return S.BUY
		if _hit(ui("_btnSell"), globalPos) and _item and _item.getOwnedQty() > 0:
			return S.SELL
		return 0

	func _hit(btn: Control, globalPos: Vector2) -> bool:
		return is_instance_valid(btn) and btn.is_visible_in_tree() and btn.get_global_rect().has_point(globalPos)
