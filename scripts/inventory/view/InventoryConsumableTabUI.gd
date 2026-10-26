## InventoryConsumableTabUI — ported from src/game/inventory/view/InventoryConsumableTabUI.js
## (layout Ccs.InventoryConsumableTabUI) + InventoryItemInfoBehavior + InventoryItemInfo.js (the `_itemInfo` sub-layout).
## Info panel on top (icon, name, HtmlText description, find more / try), grid of consumables below (InventoryTabUI).
## The node's origin is the panel's bottom centre.
## TODO(GĐ3): buff fish target.
class_name InventoryConsumableTabUI
extends BaseNode

var _tab: InventoryTabUI = null
var _itemId := 0
var _progressBar: InventoryItemsProgress = null  # blind box pieces: have / needed


func _init(width: float = 640, height: float = 1000) -> void:
	super()
	syncAllChild(Ccs.InventoryConsumableTabUI)
	_tab = InventoryTabUI.new(ui("_tab"))
	_tab.setGroup(ItemConstants.GROUP.CONSUMABLE)
	ui("_imgBG2").visible = false  # InventoryItemInfo.setVisibleBg(false)
	_adjustWithSize(width, height)


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_EXCHANGE_INFO_UPDATE, _onBlindBoxExchangeInfoUpdate)


## the exchange list came (again, after a reconnect): a piece's info reads it ({number}, the progress)
func _onBlindBoxExchangeInfoUpdate(_v = null) -> void:
	var config := ItemsManager.getInstance().getItemConfig(_itemId)
	if config and config.getCategory() == ItemConstants.CATEGORY.BB_GUN_PIECE:
		setItemInfo(config)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnTry"):
		tryItem()
	elif sender == ui("_btnFindMore"):
		findMore()


## _pnl resized around its bottom centre; the grid gets what the info panel leaves
func _adjustWithSize(width: float, height: float) -> void:
	var pnl: Control = ui("_pnl")
	pnl.offset_left = -width * 0.5
	pnl.offset_right = width * 0.5
	pnl.offset_top = -height
	pnl.offset_bottom = 0
	_tab.setPanelSize(width, height - (ui("_pnlInfo") as Control).size.y)


func reload(items: Array) -> void:
	items = sortItems(items)
	_tab.reload(items)
	if items.size() > 0 and items[0]:
		showItemInfo(items[0].getId())


## blind box fragments first, then VIP coupon / offer coupon with amount, then amount descending
func sortItems(items: Array) -> Array:
	var priorityIds := [ItemConstants.ITEM_ID.VIP_COUPON, ItemConstants.ITEM_ID.OFFER_COUPON_01]
	var frag := ItemConstants.ITEM_ID.BLIND_BOX_GUN_SKIN_FRAGMENT
	ItemsManager._stableSort(items, func(a: ItemData, b: ItemData) -> float:
		if a.getId() == frag:
			return -1
		if b.getId() == frag:
			return 1
		if priorityIds.has(a.getId()) and a.getAmount() > 0:
			return -1
		if priorityIds.has(b.getId()) and b.getAmount() > 0:
			return 1
		return b.getAmount() - a.getAmount())
	return items


func showItemInfo(itemId: int) -> void:
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	if config == null:
		return
	hideTip()
	_itemId = itemId
	setIcon(config.getIcon())
	setItemInfo(config)
	var enabled := config.getCategory() != ItemConstants.CATEGORY.BB_GUN_PIECE
	var btnTry: BaseButton = ui("_btnTry")
	btnTry.disabled = not enabled
	btnTry.modulate = Color.WHITE if enabled else Color(0.6, 0.6, 0.6)  # setGrayScaleEnabled
	_tab.selectItem(itemId)


## InventoryItemInfo.setItemInfo: name (30 px, fit 85 % of the box), description in a blue outline
func setItemInfo(config: ItemConfigData) -> void:
	var name: Label = ui("_txtName")
	name.text = config.getName()
	Utility._settings(name).font_size = 30
	name.remove_meta(&"_defaultFontSize")
	TextUtils.fitTextWidth(name, (ui("_imgBaseInfo") as Control).size.x * 0.85)
	setDescription(InventoryUtils.getHtmlDescription(config))
	if config.getCategory() == ItemConstants.CATEGORY.BB_GUN_PIECE:
		_addProcessBar()
		_progressBar.setItemID(config.getId())
		ui("_imgBG2").visible = true  # setVisibleBg(true)
	elif _progressBar:
		_progressBar.visible = false
		ui("_imgBG2").visible = false


## InventoryItemInfo._addProcessBar: at (imgBaseInfo.width * 0.5, imgBaseInfo.height * 0.125) (Cocos, y up)
func _addProcessBar() -> void:
	if _progressBar == null or not is_instance_valid(_progressBar):
		var base: Control = ui("_imgBaseInfo")
		_progressBar = InventoryItemsProgress.create()
		base.add_child(_progressBar)
		_progressBar.position = Vector2(base.size.x * 0.5, base.size.y * (1.0 - 0.125))
	else:
		_progressBar.visible = true


func setDescription(description: String) -> void:
	var html := "<font outline=#0872F5,1>" + description + "</font>"
	var txt = ui("_txtDescription")
	if txt is HtmlText:
		(txt as HtmlText).setString(html)
		var content: Control = ui("_scrollViewDes_Content")
		var sv: Control = ui("_scrollViewDes")
		var h := maxf((txt as HtmlText).getRealContentSize().y, sv.size.y)
		content.custom_minimum_size.y = h
		(txt as Control).size.y = h
	elif txt is Label:
		(txt as Label).text = description


## setIcon(icon): frame size, 90 % of the icon base
func setIcon(icon: String) -> void:
	var img: Control = ui("_imgIcon")
	if icon != "":
		Utility.reloadImageTexture(img, icon)
	var base: Control = ui("_imgIconBase")
	if img.size.x > 0 and img.size.y > 0:
		img.scale = Vector2.ONE * minf(base.size.x * 0.9 / img.size.x, base.size.y * 0.9 / img.size.y)


func findMore() -> void:
	var f := InventoryLayer.getFindMoreFunc(_itemId)
	if f.is_valid():
		var inv = InventoryLayer.getCurrent()
		if inv:
			inv.hide_layer(f)
	else:
		showTip(Localization.text("txt_item_from_event_hint"))


## try: close the inventory and go to a room (the buff's fish map for buffs)
func tryItem() -> void:
	var config := ItemsManager.getInstance().getItemConfig(_itemId)
	if config == null or config.getCategory() == ItemConstants.CATEGORY.BB_GUN_PIECE:
		return
	var inv = InventoryLayer.getCurrent()
	if inv:
		inv.hide_layer()
	if config.getCategory() == ItemConstants.CATEGORY.OFFER_COUPON:
		OfferManager.getInstance().showFirstOfferByType()
		return
	QuestUtils.checkAndJoinRoom()


func showTip(tip: String) -> void:
	var inv = InventoryLayer.getCurrent()
	if inv:
		inv.showTip(GameUtils.getWorldPosition(ui("_btnFindMore")), tip)


func hideTip() -> void:
	var inv = InventoryLayer.getCurrent()
	if inv:
		inv.hideTip()


func getTabSize() -> Vector2:
	return _tab.getTabSize()


func show_tab() -> void:
	_tab.show()
