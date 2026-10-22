## NocIndexTradePopup — ported from src/game/mini-game/menu/nocindex/view/market/NocIndexTradePopup.js
## (+ NocIndexTradeBody as the inner class TradeBody; layouts Ccs.NocIndexTradePopup / NocIndexTradeBody)
## Buy / sell one commodity: header (icon, name, price), big chart, owned / cost / profit-loss, prev / next item,
## and the body: 50 % / 100 % (both columns), Buy and Sell columns with their own quantity, +/- (hold = faster) and
## confirm (cost / gain in candles). No fee (v5): buy max = candles / price, sell max = owned.
## TODO(tutorial): setBlockManualClose / setGuidedConfirmOnly targets
class_name NocIndexTradePopup
extends PopupBehavior

const SCENE_NAME := "NocIndexTradePopup"

var _item: NocIndexData.Item = null
var _chartWidget: NocIndexChartWidget = null
var _pnlProfitColor := Color.WHITE
var _nodeTrade: TradeBody = null
var _blockManualClose := false
var _lockTimer: Timer = null


static func create() -> NocIndexTradePopup:
	var p := NocIndexTradePopup.new()
	p.syncAllChild(Ccs.NocIndexTradePopup)
	NocIndexUi.preferOwnNodes(p)
	p._initPopup(180)
	p._initTrade()
	return p


func _initTrade() -> void:
	_nodeTrade = TradeBody.adoptFrom(ui("_nodeTrade"))
	NocIndexUi.pressable(ui("_btnLeft"), func(): _navigate(-1))
	NocIndexUi.pressable(ui("_btnRight"), func(): _navigate(1))
	(ui("_txtPriceLabel") as Label).text = Localization.text("txt_noc_index_price_current")
	(ui("_txtOwnedTitle") as Label).text = Localization.text("txt_noc_index_owned")
	(ui("_txtCostTitle") as Label).text = Localization.text("txt_noc_index_cost")
	_pnlProfitColor = Utility._settings(ui("_txtPnl")).font_color
	_attachChartWidget()
	_nodeTrade.setOnTraded(hidePopup)
	EventBus.addListenerToNode(self, NocIndexConstants.Event.PriceUpdated, func(_d):
		_refreshHeader()
		_nodeTrade.refresh())


## the chart fills _imgMask minus 20 px, centred on _nodeChart
func _attachChartWidget() -> void:
	var mask: Control = ui("_imgMask")
	var sz := Vector2(560, 200)
	if mask:
		sz = mask.size - Vector2(20, 20)
	_chartWidget = NocIndexChartWidget.create(sz)
	(ui("_nodeChart") as Control).add_child(_chartWidget)
	if hasUi("_imgMask2"):
		CCZOrder.setLocalZOrder(ui("_imgMask2"), 1)  # over the chart, inside _nodeChart only


func setItem(item: NocIndexData.Item) -> void:
	_item = item
	_nodeTrade.setItem(item)
	_refresh()


func refresh() -> void:
	_refresh()


func _activeBody() -> TradeBody:
	return _nodeTrade


## the next / previous commodity (wraps), not while an order waits
func _navigate(dir: int) -> void:
	if not _item or _nodeTrade._tradePending:
		return
	var items := NocIndexData.getInstance().getItems()
	if items.size() <= 1:
		return
	var idx := -1
	for i in items.size():
		if items[i].getID() == _item.getID():
			idx = i
			break
	if idx < 0:
		return
	var next := (idx + dir + items.size()) % items.size()
	if next != idx:
		setItem(items[next])


func _refresh() -> void:
	if not _item:
		return
	_refreshHeader()
	_nodeTrade.refresh()


func _refreshHeader() -> void:
	if not _item:
		return
	(ui("_txtName") as Label).text = _item.getName()
	NocIndexUtils.tweenLabelNumber(self, ui("_txtPrice"), _item.getCurrentPrice(), NocIndexUtils.PRICE_ANIM_SEC, NocIndexUtils.formatPrice)
	if _item.getIcon() != "":
		Utility.reloadImageTexture(ui("_imgIcon"), _item.getIcon())
	_refreshOwned()
	var data := NocIndexData.getInstance()
	_chartWidget.setTimeRange(data.getSessionStartTs(), data.getSessionEndTs())
	_chartWidget.setHistory(_item.getPriceHistory())
	_chartWidget.setCurrentPrice(_item.getCurrentPrice())


## owned / average cost / profit-loss of the shown item (x0 when not held)
func _refreshOwned() -> void:
	var owned := _item.getOwnedQty()
	(ui("_txtOwnedQty") as Label).text = "x" + NocIndexUtils.formatCandle(owned)
	(ui("_txtCostNum") as Label).text = NocIndexUtils.formatPrice(_item.getAvgCost())
	var pnl := _item.getPnl()
	var pnlRate := _item.getPnlRate()
	(ui("_txtPnlTitle") as Label).text = Localization.text("txt_noc_index_profit" if pnl >= 0 else "txt_noc_index_loss")
	var txt: Label = ui("_txtPnl")
	txt.text = NocIndexUtils.formatCandle(absf(pnl)) + " (" + ("+" if pnlRate >= 0 else "") + String.num(pnlRate * 100, 2).pad_decimals(2) + "%)"
	Utility.setTextColor(txt, _pnlProfitColor if pnl >= 0 else NocIndexUtils.colorTextDown())


func _ready() -> void:
	super()
	_lockTimer = Timer.new()
	_lockTimer.wait_time = 0.5
	add_child(_lockTimer)
	_lockTimer.timeout.connect(_nodeTrade.updateLockState)
	_lockTimer.start()


func hidePopup() -> void:
	_isShowing = false
	hide_popup()
	var scene = NocIndexManager.getInstance().getScene()
	if scene:
		scene.repositionNewsNotify(false)


func setBlockManualClose(v: bool) -> void:
	_blockManualClose = v


func setGuidedConfirmOnly(v: bool) -> void:
	_nodeTrade.setGuidedConfirmOnly(v)


func _onBtnCloseClicked() -> void:
	if _blockManualClose:
		return
	_close()


func playHideAnimation(callback: Callable) -> void:
	callback.call()


## in the NocIndex scene, once
func showPopup() -> void:
	var parent := NocIndexManager.getInstance().getScene()
	if not is_instance_valid(parent) or parent.has_node(SCENE_NAME):
		return
	name = SCENE_NAME
	z_index = 101
	parent.add_child(self)
	show_popup()
	parent.repositionNewsNotify(true)


## NocIndexTradeBody: 50 % / 100 % + the Buy and Sell columns
class TradeBody extends BaseNode:
	const DEFAULT_QTY_KEY := "50"
	const DEFAULT_QTY_PERCENT := 0.5
	const LOCKED_OPACITY := 160
	const GRAY_COLOR := Color8(130, 130, 130)
	const HOLD_DELAY := 0.35
	const HOLD_INTERVAL := 0.14
	const HOLD_INTERVAL_MIN := 0.035
	const HOLD_ACCEL := 0.82
	const HOLD_STEP_UP := 8
	const HOLD_STEP_MAX_POW := 7

	var _item: NocIndexData.Item = null
	var _qtyBuy := 1
	var _qtySell := 1
	var _guidedConfirmOnly := false
	var _onTradedCb: Callable = Callable()
	var _tradePending := false
	var _qtySelKey = null
	var _holdSide := 0
	var _holdDelta := 0
	var _holdTime := 0.0
	var _holdNext := 0.0
	var _holdInterval := 0.0
	var _holdTicks := 0
	var _holding := false
	var _qtyOriginalColors := {}

	static func adoptFrom(placeholder: Control) -> TradeBody:
		var b := TradeBody.new()
		EventUiUtils.adopt(b, placeholder)
		b._initBody()
		return b

	func _initBody() -> void:
		var S := NocIndexConstants.TradeSide
		_initStepButton(ui("_btnMinusBuy"), S.BUY, -1)
		_initStepButton(ui("_btnPlusBuy"), S.BUY, 1)
		_initStepButton(ui("_btnMinusSell"), S.SELL, -1)
		_initStepButton(ui("_btnPlusSell"), S.SELL, 1)
		(ui("_txtQty50") as Label).text = "50%"
		(ui("_txtQtyMax") as Label).text = "100%"
		(ui("_txtBuy") as Label).text = Localization.text("txt_noc_index_buy")
		(ui("_txtSell") as Label).text = Localization.text("txt_noc_index_sell")
		(ui("_txtAmountLb") as Label).text = Localization.text("txt_noc_index_trade_amount")
		_qtySelKey = null
		_updateQtySelection()
		updateLockState()

	func onTouchEndEvent(sender: Control) -> void:
		var S := NocIndexConstants.TradeSide
		if sender == ui("_btnQty50"):
			_onQtyPercent(0.5)
		elif sender == ui("_btnQtyMax"):
			_onQtyPercent(1)
		elif sender == ui("_btnBuy"):
			_onConfirm(S.BUY)
		elif sender == ui("_btnSell"):
			_onConfirm(S.SELL)

	func setOnTraded(fn: Callable) -> void: _onTradedCb = fn

	func setItem(item: NocIndexData.Item) -> void:
		_item = item
		_qtySelKey = DEFAULT_QTY_KEY
		_applyPercent(DEFAULT_QTY_PERCENT)
		_recompute()

	func refresh() -> void: _recompute()

	func setGuidedConfirmOnly(v: bool) -> void:
		_guidedConfirmOnly = v
		for n in ["_btnQty50", "_btnQtyMax"]:
			(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if v else Control.MOUSE_FILTER_STOP
		updateLockState()

	func _maxOf(side: int) -> int:
		if not _item:
			return 0
		if side == NocIndexConstants.TradeSide.BUY:
			return NocIndexUtils.maxBuy(NocIndexData.getInstance().getDisplayCandle(), _item.getCurrentPrice())
		return _item.getOwnedQty()

	func _qtyOf(side: int) -> int:
		return _qtyBuy if side == NocIndexConstants.TradeSide.BUY else _qtySell

	func _setQtyOf(side: int, qty: int) -> void:
		if side == NocIndexConstants.TradeSide.BUY:
			_qtyBuy = qty
		else:
			_qtySell = qty

	## max 0 still shows x1 (the buttons are greyed)
	func _clampQty(side: int, qty: int) -> int:
		var mx := _maxOf(side)
		if mx < 1:
			return 1
		return maxi(1, mini(mx, qty if qty else 1))

	func _onQtyPercent(percent: float) -> void:
		_qtySelKey = str(roundi(percent * 100))
		_applyPercent(percent)
		_recompute()

	func _applyPercent(percent: float) -> void:
		var S := NocIndexConstants.TradeSide
		_qtyBuy = maxi(1, floori(_maxOf(S.BUY) * percent))
		_qtySell = maxi(1, floori(_maxOf(S.SELL) * percent))

	## false = at the limit (the auto repeat stops)
	func _step(side: int, delta: int) -> bool:
		var mx := _maxOf(side)
		if mx < 1:
			return false
		var qty := _qtyOf(side)
		var next := maxi(1, mini(mx, qty + delta))
		if next == qty:
			return false
		_setQtyOf(side, next)
		_qtySelKey = null
		_recompute()
		return true

	## press = one step + click sound, hold = auto repeat getting faster and bigger
	func _initStepButton(btn: BaseButton, side: int, delta: int) -> void:
		btn.button_down.connect(func():
			_step(side, delta)
			_startHold(side, delta))
		btn.button_up.connect(_stopHold)

	func _startHold(side: int, delta: int) -> void:
		_holdSide = side
		_holdDelta = delta
		_holdTime = 0
		_holdTicks = 0
		_holdNext = HOLD_DELAY
		_holdInterval = HOLD_INTERVAL
		_holding = true

	func _stopHold() -> void:
		_holding = false

	func _process(dt: float) -> void:
		if not _holding:
			return
		_holdTime += dt
		while _holdTime >= _holdNext:
			var p := mini(_holdTicks / HOLD_STEP_UP, HOLD_STEP_MAX_POW)
			if not _step(_holdSide, _holdDelta * (1 << p)):
				_stopHold()
				return
			_holdTicks += 1
			_holdNext += _holdInterval
			_holdInterval = maxf(HOLD_INTERVAL_MIN, _holdInterval * HOLD_ACCEL)

	func _recompute() -> void:
		if not _item:
			return
		var S := NocIndexConstants.TradeSide
		_qtyBuy = _clampQty(S.BUY, _qtyBuy)
		_qtySell = _clampQty(S.SELL, _qtySell)
		_renderSide(S.BUY, ui("_txtQtyBuy"), ui("_txtBuyAmount"))
		_renderSide(S.SELL, ui("_txtQtySell"), ui("_txtSellAmount"))
		updateLockState()
		_updateQtySelection()

	func _renderSide(side: int, txtQty: Label, txtAmount: Label) -> void:
		var qty := _qtyOf(side)
		txtQty.text = "x" + MeowUtils.formatNumber(qty, 13, true)
		txtAmount.text = MeowUtils.formatNumber(qty * _item.getCurrentPrice(), 7, true)

	func updateLockState() -> void:
		var S := NocIndexConstants.TradeSide
		_applySide(S.BUY, ui("_btnBuy"), ui("_btnMinusBuy"), ui("_btnPlusBuy"))
		_applySide(S.SELL, ui("_btnSell"), ui("_btnMinusSell"), ui("_btnPlusSell"))

	## max 0: confirm faded, +/- grey; else +/- locked at the limits; everything locked while an order waits
	func _applySide(side: int, btnConfirm: Control, btnMinus: Control, btnPlus: Control) -> void:
		var mx := _maxOf(side)
		var qty := _qtyOf(side)
		var tradable := not _tradePending and mx >= 1
		_setButtonState(btnConfirm, tradable, LOCKED_OPACITY)
		# buying without candles can still be tapped (asks to top up)
		if side == NocIndexConstants.TradeSide.BUY:
			btnConfirm.mouse_filter = Control.MOUSE_FILTER_IGNORE if _tradePending else Control.MOUSE_FILTER_STOP
		var canEdit := tradable and not _guidedConfirmOnly
		_setButtonState(btnMinus, canEdit and qty > 1, 255)
		_setButtonState(btnPlus, canEdit and qty < mx, 255)

	func _setButtonState(btn: Control, enabled: bool, disabledOpacity: int) -> void:
		btn.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		btn.modulate = Color.WHITE if enabled else Color(GRAY_COLOR, disabledOpacity / 255.0)

	func _updateQtySelection() -> void:
		_setQtyBtnSelected(ui("_btnQty50"), ui("_txtQty50"), _qtySelKey == "50")
		_setQtyBtnSelected(ui("_btnQtyMax"), ui("_txtQtyMax"), _qtySelKey == "100")

	## the tick on the chosen % button; its label in the profit colour (else the authored one)
	func _setQtyBtnSelected(btn: Control, txt: Label, sel: bool) -> void:
		var img := btn.get_node_or_null("_imgSelected")
		if img:
			img.visible = sel
		var s := Utility._settings(txt)
		if not _qtyOriginalColors.has(txt):
			_qtyOriginalColors[txt] = s.font_color
		s.font_color = NocIndexConstants.Color_PROFIT if sel else _qtyOriginalColors[txt]

	## the order with the quantity of the tapped column; locked until the result
	func _onConfirm(side: int) -> void:
		if not _item or _tradePending:
			return
		var qty := mini(_qtyOf(side), _maxOf(side))
		if qty < 1:
			if side == NocIndexConstants.TradeSide.BUY:
				NocIndexTradeAction.showNotEnoughCandle()
			return
		_tradePending = true
		updateLockState()
		var sent := NocIndexTradeAction.submit(_item, side, qty, func(ok):
			if not is_instance_valid(self):
				return
			_tradePending = false
			if ok:
				if _onTradedCb.is_valid():
					_onTradedCb.call()
				return
			_recompute())
		if not sent:
			_tradePending = false
			updateLockState()
