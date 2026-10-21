## GuiShopTab — ported from src/game/shop/ui/GuiShopTab.js (+ GuiShopPannelGifts / GuiShopGift as inner classes)
## One pay channel's page in the shop: the Zing card form (Zing tab) or the channel's gifts on top, then its packs,
## 3 per row, in a ScrollList (packs holding an offer first; only packs >= the min price). Offers: a bonus-%
## offer gives every pack its bonus, the others mark the cheapest pack >= the offer price.
## A Control of the tab size (the shop's tab content area); built on first show.
class_name GuiShopTab
extends Control

const MAX_ITEMS_PER_ROW := 3
const CHANNEL := ShopConstant.CHANNEL

var shopType := 0
var channel := 0
var minPrice: float = 0
var listPacks: Array = []  # GuiShopPack
var packsInfo: Array = []
var bonus: float = 0
var _tabInfo: PaymentChannelInfo = null
var _isPaymentPacksCreated := false
var _rowIds: Dictionary = {}  # price -> row index
var _rowHeight: float = 0
var listView: ScrollList = null
var guiShopPannelZingCard: ZingCardPanel = null
var guiShopPannelGift: PannelGifts = null


static func create(type: int, tabSize: Vector2, tabInfo: PaymentChannelInfo) -> GuiShopTab:
	var t := GuiShopTab.new()
	t.shopType = type
	t._tabInfo = tabInfo
	t.channel = tabInfo.channel
	t.name = "_pnlTabChannel" + str(tabInfo.channel)
	t.size = tabSize
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func setMinPrice(p: float) -> void: minPrice = p
func setChannel(c: int) -> void: channel = c


func show_() -> void:
	visible = true
	if not _isPaymentPacksCreated:
		initWithTabInfo(_tabInfo)
	for i in listPacks.size():
		var p = listPacks[i]
		if p and is_instance_valid(p):
			p.modulate.a = 0
			var t: Tween = p.create_tween()
			t.tween_interval(i * 0.05)
			t.tween_property(p, "modulate:a", 1.0, 0.1)


func initWithTabInfo(tabInfo: PaymentChannelInfo) -> void:
	var top := 0.0
	if tabInfo.channel == CHANNEL.ZING:
		guiShopPannelZingCard = ZingCardPanel.create(shopType)
		add_child(guiShopPannelZingCard)
		guiShopPannelZingCard.position = Vector2(size.x * 0.5, guiShopPannelZingCard.getPannelHeight() * 0.5 - 15)
		top = guiShopPannelZingCard.getPannelHeight()
	elif tabInfo.haveGift():
		guiShopPannelGift = PannelGifts.create(tabInfo.getListGifts())
		add_child(guiShopPannelGift)
		guiShopPannelGift.position = Vector2(size.x * 0.5, guiShopPannelGift.getPannelHeight() * 0.5 - 15)
		top = guiShopPannelGift.getPannelHeight()
	addListView(top)
	addPaymentPacks(tabInfo.listPacks, tabInfo.bonus)
	_isPaymentPacksCreated = true
	syncDataOffer()


func addListView(top: float) -> void:
	listView = ScrollList.new()
	listView.name = "_listPacks"
	listView.separation = 0
	listView.position = Vector2(0, top)
	listView.size = Vector2(size.x, size.y - top)
	add_child(listView)


## the packs (offer ones first, then by price), in rows of 3
func addPaymentPacks(infos: Array, b: float) -> void:
	infos = ShopConstant.checkAndFilterPacks(infos, shopType)
	var offers: Array = OfferData.getInstance().getOffersForShop()
	if offers:
		offers = offers.duplicate()
		offers.sort_custom(func(a, c): return a and c and a.getPrice() > c.getPrice())
		for o in offers:
			if o.getPrice() < 1:
				continue
			for p in infos:
				if p and p.price >= o.getPrice() and not p.has_offer:
					p.has_offer = true
					break
	infos = infos.duplicate()
	var noOffer := ShopConstant.checkNoOfferShopType(shopType)
	infos.sort_custom(func(a, c):
		if not noOffer and a.has_offer != c.has_offer:
			return a.has_offer
		return a.price < c.price)
	packsInfo = infos
	bonus = b
	listPacks = []
	listView.clear_items()
	var row: Control = null
	var rowIndex := -1
	var count := 0
	for i in infos.size():
		var info: PaymentPackageInfo = infos[i]
		if info.getPrice() < minPrice:
			continue
		var pack := GuiShopPack.create(shopType, info, i, self)
		pack.setBonus(b)
		listPacks.append(pack)
		var inRow := count % MAX_ITEMS_PER_ROW
		if inRow == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(listView.size.x, pack.getPackHeight())
			row.size = row.custom_minimum_size
			listView.add_item(row)
			rowIndex += 1
		row.add_child(pack)
		var w := pack.getPackWidth()
		var x: float = [w * 0.5, row.size.x * 0.5, row.size.x - w * 0.5][inRow]
		pack.position = Vector2(x, row.size.y * 0.5) - pack.size * 0.5
		_rowIds[info.price] = rowIndex
		if _rowHeight == 0:
			_rowHeight = pack.getPackHeight()
		count += 1


func resetBonus() -> void:
	for p in listPacks:
		if p and is_instance_valid(p):
			p.resetBonus()


func setBonus(b: float) -> void:
	for p in listPacks:
		if p and is_instance_valid(p):
			p.setBonus(b)


func _findPackForOffer(offer) -> GuiShopPack:
	if offer == null or offer.getPrice() < 1:
		return null
	if offer.getGroup() == OfferConstant.GROUP.ZALO_PAY and channel != CHANNEL.ZALOPAY:
		return null
	for p in listPacks:
		if p and p.price >= offer.getPrice():
			return null if p.hasOffer() else p
	return null


func _resetOfferData() -> void:
	for p in listPacks:
		if p and is_instance_valid(p):
			p.removeOffer()


func syncDataOffer() -> void:
	var offers: Array = OfferData.getInstance().getOffersForShop()
	if offers == null or not _isPaymentPacksCreated:
		return
	offers = offers.duplicate()
	offers.sort_custom(func(a, c): return a and c and a.getPrice() > c.getPrice())
	_resetOfferData()
	var bonusOffer = getBonusPercentOffer(offers)
	if bonusOffer:
		setBonus(bonusOffer.getBonusPercent())
	else:
		highlightPacks(offers)


func getBonusPercentOffer(offers: Array):
	for o in offers:
		if o and o.isBonusPercent(ShopModuleData.getInstance().getShopType()):
			return o
	return null


func highlightPacks(offers: Array) -> void:
	for o in offers:
		var p := _findPackForOffer(o)
		if p:
			p.setOffer(o)


## scrollToPackPrice: the row of the pack of that price (or the cheapest one above it) near the top
func scrollToPackPrice(price: float) -> void:
	if listView == null:
		return
	var rowIndex = _rowIds.get(price)
	if rowIndex == null:
		var p := findPackApproximatePrice(price)
		if p:
			rowIndex = _rowIds.get(p.price)
	if rowIndex == null or rowIndex == 0:
		return
	listView.scroll_to(rowIndex * _rowHeight - 5)


func findPackApproximatePrice(price: float) -> GuiShopPack:
	var best: GuiShopPack = null
	for p in listPacks:
		if p and (best == null or (p.price < best.price and p.price >= price)):
			best = p
	return best


func getListPacks() -> Array:
	return listPacks


## refresh the ZaloPay discounts (ShopModule.onZaloPayPromotionResponse)
func refreshZaloPayPromotion() -> void:
	if channel != CHANNEL.ZALOPAY:
		return
	for p in listPacks:
		if p and is_instance_valid(p):
			p._checkZalopayPromotion()


## GuiShopPannelGifts (layout Res.GShopPannelGifts): "gifts with every pack" and the gifts (GuiShopGift) side by side.
## Zero-size node, origin = the panel centre.
class PannelGifts extends BaseNode:
	static func create(gifts: Array) -> PannelGifts:
		var p := PannelGifts.new()
		p._build(gifts)
		return p

	func _build(gifts: Array) -> void:
		syncAllChild(Res.GShopPannelGifts)
		(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		var hint := ui("labelHint") as Label
		hint.text = Localization.text("shop_gift_hint").to_upper()
		# (the panel is tinted black: the gifts go on the root, over it, not inside it)
		var panel: Control = ui("imagePannel")
		var holder: Control = _rootNode
		var items := []
		var widths := []
		var total := 0.0
		for g in gifts:
			var gi := ShopGift.create(g)
			holder.add_child(gi)
			items.append(gi)
			widths.append(gi.getWidth())
			total += gi.getWidth()
		total += maxi(items.size() - 1, 0) * 50
		var x := panel.size.x * 0.5 - total * 0.5
		for i in items.size():
			x += widths[i] * 0.5
			items[i].position = panel.position + Vector2(x, panel.size.y * 0.7)
			x += widths[i] * 0.5 + 50

	func getPannelHeight() -> float:
		var p: Control = ui("imagePannel")
		return (p.offset_bottom - p.offset_top) * p.scale.y


## GuiShopGift (layout Res.GShopGift): a gift icon (0.7) and its amount. Zero-size node.
class ShopGift extends BaseNode:
	static func create(g) -> ShopGift:
		var s := ShopGift.new()
		s.syncAllChild(Res.GShopGift)
		var img: Control = s.ui("imageIconGift")
		Utility.reloadImageTexture(img, ItemUtils.getItemImage(g.getItemID()))
		img.scale = Vector2.ONE * 0.7
		(s.ui("labelNumGift") as Label).text = g.getValueDisplay()
		return s

	func getWidth() -> float:
		var l := ui("labelNumGift") as Label
		var img: Control = ui("imageIconGift")
		return maxf(l.get_minimum_size().x, img.size.x)
