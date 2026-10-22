## NocIndexTradeSuggestPopup — ported from src/game/mini-game/menu/nocindex/view/market/NocIndexTradeSuggestPopup.js
## (+ NocIndexItemSlotShort.js as the inner class ItemSlotShort; layouts Ccs.NocIndexTradeSuggestPopup /
## NocIndexMarketItemSlotShort) After the free candles: "you got N {candle}" + one card per commodity "Mua x <name>"
## (x = max affordable, grey when not even one); a card closes, goes to the market tab and buys all at once.
class_name NocIndexTradeSuggestPopup
extends NocIndexPopup

const SCENE_NAME := "NocIndexTradeSuggestPopup"
const MAX_CARDS := 3
const CARD_SCALE := 0.85
const CARD_PERCENT_Y := 0.3
const CARD_GAP := 8.0
const CANDLE_FONT_SIZE := 30
const CANDLE_COLOR := "#FFFE47"
const CANDLE_OUTLINE := "#653E21"
const CANDLE_OUTLINE_SIZE := 2
const CANDLE_ICON := "icons/icon_tokennen.png"
const CANDLE_ICON_SCALE := 0.5

var _cards: Array = []


static func create() -> NocIndexTradeSuggestPopup:
	var p := NocIndexTradeSuggestPopup.new()
	p.syncAllChild(Ccs.NocIndexTradeSuggestPopup)
	p._initPopup(180)
	var refresh := func(_d): p._refreshCards()
	EventBus.addListenerToNode(p, NocIndexConstants.Event.PriceUpdated, refresh)
	EventBus.addListenerToNode(p, NocIndexConstants.Event.UpdateAsset, refresh)
	EventBus.addListenerToNode(p, NocIndexConstants.Event.SessionEnded, func(_d): p.hidePopup())
	return p


## "%s" = the candles (HtmlTextBuilder: colour, outline, size + the candle icon)
func setCandle(amount: float) -> NocIndexTradeSuggestPopup:
	var candle := "<font color=%s outline=%s,%d size=%d> %s<img src=#%s scale=%s> </font>" % [CANDLE_COLOR,
		CANDLE_OUTLINE, CANDLE_OUTLINE_SIZE, CANDLE_FONT_SIZE, NocIndexUtils.formatCandle(int(amount)), CANDLE_ICON,
		CANDLE_ICON_SCALE]
	ui("_txtCongrat").setString(StrUtils.formatStr(Localization.text("txt_noc_index_suggest_buy"), [candle]))
	return self


## one card per commodity, side by side centred in _imgPanel at 30 % of its height
func _buildCards() -> void:
	if not _cards.is_empty() or not is_inside_tree():
		return
	var panel: Control = ui("_imgPanel")
	var items := NocIndexData.getInstance().getItems()
	var count := mini(items.size(), MAX_CARDS)
	if count < 1:
		return
	var step := 0.0
	var startX := 0.0
	var y := panel.size.y - panel.size.y * CARD_PERCENT_Y
	for i in count:
		var card := ItemSlotShort.create()
		card.scale = Vector2.ONE * CARD_SCALE
		if step == 0:
			step = card.getWidth() * CARD_SCALE + CARD_GAP
			startX = panel.size.x * 0.5 - step * (count - 1) / 2.0
		panel.add_child(card)
		card.position = Vector2(startX + step * i, y)
		card.setItem(items[i])
		card.setOnBuy(_onBuy)
		_cards.append(card)


func _refreshCards() -> void:
	for c in _cards:
		if is_instance_valid(c):
			c.refresh()


## quantity computed again here (the price may have ticked)
func _onBuy(item: NocIndexData.Item, _qty: int) -> void:
	if not item:
		return
	hidePopup()
	var scene = NocIndexManager.getInstance().getScene()
	if scene:
		scene._switchTab(NocIndexConstants.Tab.MARKET)
	var qty := NocIndexUtils.maxBuy(NocIndexData.getInstance().getDisplayCandle(), item.getCurrentPrice())
	if qty < 1:
		NocIndexTradeAction.showNotEnoughCandle()
		return
	NocIndexTradeAction.submit(item, NocIndexConstants.TradeSide.BUY, qty)


func showPopup(parent: Node = null) -> void:
	_showIn(SCENE_NAME, 102, parent)
	_buildCards()  # in the tree: _imgPanel has its real size


## a card: name, icon, "x<max>", total price (candle icon + number centred), grey + untouchable when unaffordable
class ItemSlotShort extends BaseNode:
	const PRICE_GAP := 4.0
	const GRAY_COLOR := Color8(130, 130, 130)

	var _item: NocIndexData.Item = null
	var _onBuyCb: Callable = Callable()
	var _qty := 0
	var _affordable := false

	static func create() -> ItemSlotShort:
		var s := ItemSlotShort.new()
		s.syncAllChild(Ccs.NocIndexMarketItemSlotShort)
		NocIndexUi.pressable(s.ui("_panelContainer"), s._onTap)
		return s

	func getWidth() -> float:
		return (ui("_panelContainer") as Control).size.x

	func setOnBuy(cb: Callable) -> void: _onBuyCb = cb
	func getItem() -> NocIndexData.Item: return _item
	func getQty() -> int: return _qty
	func isAffordable() -> bool: return _affordable

	func setItem(item: NocIndexData.Item) -> void:
		_item = item
		if item and item.getIcon() != "":
			Utility.reloadImageTexture(ui("_imgIcon"), item.getIcon())
		refresh()

	func refresh() -> void:
		if not _item:
			return
		var price := _item.getCurrentPrice()
		var mx := NocIndexUtils.maxBuy(NocIndexData.getInstance().getDisplayCandle(), price)
		_affordable = mx >= 1
		_qty = mx if _affordable else 1
		(ui("_txtName") as Label).text = _item.getName()
		(ui("_txtBuyAmount") as Label).text = "x" + str(_qty)
		var txt: Label = ui("_txtPrice")
		txt.text = NocIndexUtils.formatCandle(ceilf(_qty * price))
		var cy := txt.position.y + txt.size.y * 0.5  # anchor (0, 0.5): the text size keeps the centre y
		txt.size = txt.get_combined_minimum_size()
		txt.position.y = cy - txt.size.y * 0.5
		_layoutPriceRow()
		_applyAffordable()

	## [icon][gap][price] centred in the card, y kept
	func _layoutPriceRow() -> void:
		var panel: Control = ui("_panelContainer")
		var icon: Control = ui("_imgPriceIcon")
		var txt: Label = ui("_txtPrice")
		var iconW := icon.size.x * icon.scale.x
		var left := (panel.size.x - (iconW + PRICE_GAP + txt.size.x)) * 0.5
		icon.position.x = left + iconW * 0.5 - icon.pivot_offset.x
		txt.position.x = left + iconW + PRICE_GAP

	func _applyAffordable() -> void:
		var c := Color.WHITE if _affordable else GRAY_COLOR
		for n in ["_imgBg", "_imgIcon", "_imgAmount", "_txtBuyAmount", "_imgPriceIcon", "_txtName", "_txtPrice"]:
			(ui(n) as CanvasItem).self_modulate = c
		(ui("_panelContainer") as Control).mouse_filter = Control.MOUSE_FILTER_STOP if _affordable else Control.MOUSE_FILTER_IGNORE

	func _onTap() -> void:
		if _affordable and _item and _onBuyCb.is_valid():
			_onBuyCb.call(_item, _qty)
