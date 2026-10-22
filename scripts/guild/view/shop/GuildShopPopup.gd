## GuildShopPopup — ported from src/game/guild/view/guild-shop/GuildShopPopup.js (layout Ccs.GuildShopPopup;
## + ck.TableViewDelegate): the guild shop: my contribute points, the items by required guild level in rows of 3
## (ck.TableView -> ScrollList of rows, cells 191 x 350, margin 10, centred). Tap an item: not enough points ->
## GuildGetContributeGuildPopup (how to get points), else GuildShopBuyPopup. A buy (onBuyItemSuccess, from the guild
## lobby) updates my points and flies the item into the inventory icon. GUILD_SHOP_INFO_UPDATED refreshes the cells.
class_name GuildShopPopup
extends PopupBehavior

const MAX_COL := 3
const CELL_SIZE := Vector2(191, 350)
const ITEMS_MARGIN := 10.0

var _popupShopBuy: GuildShopBuyPopup = null
var _shopItems: Array = []  # GuildShopItemData
var _scroll: ScrollList = null
var _itemWidgets: Array = []  # GuildShopItemWidget


static func create() -> GuildShopPopup:
	return GuildShopPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildShopPopup)
	GuildQuestUi.applyTextures(self, "GuildShopPopup")
	_initPopup()
	_initState()
	_localize()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


## the table needs its anchored size: built once in the tree
func _ready() -> void:
	super()
	_initTableView()
	syncData()
	EventBus.addListenerToNode(self, CustomEvent.GUILD_SHOP_INFO_UPDATED, func(_d): _syncShopInfo())


func _initState() -> void:
	(ui("_imgInventory") as CanvasItem).modulate.a = 0
	# the background takes the taps (a full-screen layer: no close on outside tap)
	(ui("_layoutBg") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _initTableView() -> void:
	var sv := ui("_tableViewItems") as ScrollContainer
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll = ScrollList.new()
	_scroll.size = sv.size
	_scroll.custom_minimum_size = sv.size  # (the ScrollContainer sizes its children)
	_scroll.separation = ITEMS_MARGIN
	sv.add_child(_scroll)


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_guild_lobby_shop_button").to_upper()


func _sortedShopItems() -> Array:
	var shopItems: Array = GuildManager.getInstance().getShopItems().duplicate()
	shopItems.sort_custom(func(a, b): return a.getRequiredGuildLevel() < b.getRequiredGuildLevel())
	return shopItems


func syncData() -> void:
	_setMyPoint(GuildManager.getInstance().getMyPoint())
	_loadItems(_sortedShopItems())


func _syncShopInfo() -> void:
	if _scroll == null:
		return
	var shopItems := _sortedShopItems()
	var oldLength := _shopItems.size()
	_setMyPoint(GuildManager.getInstance().getMyPoint())
	_shopItems = shopItems
	if oldLength != _shopItems.size():
		reloadData()
	else:
		updateVisibleCells()


func _setMyPoint(myPoint: float) -> void:
	(ui("_txtPoint") as Label).text = GuildUtils.formatNumber(myPoint)


func _loadItems(items: Array) -> void:
	_shopItems = items
	reloadData()


## ck.TableView.reloadData: rows of MAX_COL cells, the row content centred
func reloadData() -> void:
	_scroll.clear_items()
	_itemWidgets = []
	var w := _scroll.size.x
	var contentW := MAX_COL * CELL_SIZE.x + (MAX_COL - 1) * ITEMS_MARGIN
	var x0 := (w - contentW) * 0.5
	var row: Control = null
	for idx in _shopItems.size():
		if idx % MAX_COL == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(w, CELL_SIZE.y)
			row.size = row.custom_minimum_size
			_scroll.add_item(row)
		var item := tableItemAtIndex(idx)
		row.add_child(item)
		var col := idx % MAX_COL
		# the cell (191 x 350) holds the item at its bottom-left, like the JS pooling cell
		item.position = Vector2(x0 + col * (CELL_SIZE.x + ITEMS_MARGIN), CELL_SIZE.y - item.size.y)
		_itemWidgets.append(item)


func updateVisibleCells() -> void:
	for idx in _itemWidgets.size():
		updateItemWhenViewable(_itemWidgets[idx], idx)


func cellSizeForTable() -> Vector2:
	return CELL_SIZE


func updateItemWhenViewable(item: GuildShopItemWidget, idx: int) -> void:
	if idx < _shopItems.size():
		item.setData(_shopItems[idx])


func numberOfCellsInTableView() -> int:
	return _shopItems.size()


func tableItemAtIndex(idx: int) -> GuildShopItemWidget:
	var item := GuildShopItemWidget.create()
	item.setBuyPressedCallback(_onBuyItemPressed)
	updateItemWhenViewable(item, idx)
	return item


func getItemWidgets() -> Array:
	return _itemWidgets


func _onBuyItemPressed(widget: GuildShopItemWidget) -> void:
	var data := widget.getData()
	var myPoint := GuildManager.getInstance().getMyPoint()
	if myPoint < data.getPointCost():
		var cls := GuildQuestUi.globalClass("GuildGetContributeGuildPopup")
		if cls:
			PopupManager.showLayerClass(cls)
		else:
			PopupManager.showPopupInform("txt_guild_not_enough_contribute_point", "emo_2.png")
		return
	_popupShopBuy = GuildShopBuyPopup.showGuildPopup(data, data.getPointCost())


func getPopupShopBuy() -> GuildShopBuyPopup:
	return _popupShopBuy if _popupShopBuy and is_instance_valid(_popupShopBuy) else null


func onBuyItemSuccess(myPoint: float, item: ItemGiftData) -> void:
	_setMyPoint(myPoint)
	if getPopupShopBuy():
		_popupShopBuy.hide_popup()
	var inv := ui("_imgInventory") as CanvasItem
	inv.create_tween().tween_property(inv, "modulate:a", 1.0, 0.2)
	GameUtils.collectItem(item.getID(), item.getAmount(), null, inv, self, 0.0, func():
		if is_instance_valid(inv):
			inv.create_tween().tween_property(inv, "modulate:a", 0.0, 0.2))
