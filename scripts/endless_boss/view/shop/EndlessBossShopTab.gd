## EndlessBossShopTab — ported from src/game/endless-boss/view/shop/EndlessBossShopTab.js
## The flame shop: equipment / skin sub-tabs (red dots), the packs (3–4 columns, ck.TableView → EndlessBossUi.Grid),
## chest packs open the rate popup, the others the buy popup; the buy response opens the chests one by one then the
## result popup, or flies the gears / items to their tabs; goto a gear type / skin = scroll + highlight.
class_name EndlessBossShopTab
extends EndlessBossTab

## EndlessBossShopTab.TABS
const TABS := [{name = "txt_equipment"}, {name = "txt_skin"}]
const CELL := Vector2(191, 330)

var _manager: EndlessBossManager = null
var _data: EndlessBossData = null
var _inventory: EndlessBossInventoryData = null
var _payment: EndlessBossPaymentData = null
var _shopData: EndlessBossShopData = null
var _popupChestRate = null
var _popupShopBuy = null
var _shopBuyResultPopup = null
var _shopPacksData: Array = []
var _btnTabs: Array = []
var _btnTabEquipment: EndlessBossShopTabButton = null
var _btnTabSkin: EndlessBossShopTabButton = null
var _curBtnTab: EndlessBossShopTabButton = null
var _isWaitingBuyResponse := false
var _btnPayment: EndlessBossPaymentIcon = null
var _grid: EndlessBossUi.Grid = null


static func create() -> EndlessBossShopTab:
	var t := EndlessBossShopTab.new()
	t.syncAllChild(Ccs.EndlessBossShopTab)
	EndlessBossUi.preferOwnNodes(t)
	t._manager = EndlessBossManager.getInstance()
	t._data = t._manager.getData()
	t._inventory = t._data.getInventory()
	t._payment = t._manager.getPaymentData()
	t._shopData = t._data.getShop()
	t._initState()
	t._initTabs()
	return t


func _ready() -> void:
	# the tabs layout (anchored) has no width before the tree: centre the tabs again on its real width
	EndlessBossUi.alignCenterNodes(_btnTabs, 20)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_initTableView()
	_initBtnPayment()
	reloadShopPacks()


func _initState() -> void:
	(ui("_imgInventory") as CanvasItem).modulate.a = 0
	var strTooltip := Localization.text("txt_endless_boss_guide_shop")
	strTooltip = "<stroke = 1;#000000>" + strTooltip + "</stroke>"
	strTooltip = "<shadow = 0;-1;#000000;1>" + strTooltip + "</shadow>"
	strTooltip = strTooltip.replace("{icon}", " " + EndlessBossUtils.richImage(EndlessBossUtils.getFlameImgPath(), 0.3))
	EndlessBossUi._setText(ui("_txtInfoTooltip"), HtmlText.richTextStrToHtmlStr(strTooltip))
	(ui("_imgInfoTooltip") as CanvasItem).visible = false


func _initTabs() -> void:
	_btnTabEquipment = EndlessBossShopTabButton.adoptFrom(ui("_btnTabEquipment"))
	_btnTabSkin = EndlessBossShopTabButton.adoptFrom(ui("_btnTabSkin"))
	_btnTabs = [_btnTabEquipment, _btnTabSkin]
	for i in _btnTabs.size():
		var btnTab: EndlessBossShopTabButton = _btnTabs[i]
		btnTab.setData(i + 1, Localization.text(TABS[i].name))
		btnTab.setPressCallback(_onBtnTabPressed)
	EndlessBossUi.alignCenterNodes(_btnTabs, 20)


func _onBtnTabPressed(sender: EndlessBossShopTabButton) -> void:
	for btn in _btnTabs:
		var isSelected: bool = btn == sender
		btn.setSelected(isSelected)
		if isSelected:
			_curBtnTab = btn
	# jumpToCellIndex(0): Grid.reloadData keeps the offset
	if _grid:
		_grid.list._scroll_offset = 0
	reloadShopPacks()


func _initTableView() -> void:
	var createCell := func():
		var item := EndlessBossShopPack.create()
		item.setBuyPressedCallback(_onBuyItemPressed)
		return item
	var updateCell := func(item, idx):
		if idx < _shopPacksData.size():
			item.setData(_shopPacksData[idx])
	_grid = EndlessBossUi.Grid.new(ui("_tableViewPacks"), CELL, createCell, updateCell)
	var maxCol := 3
	if _grid.fitsColumns(maxCol + 1, 10):
		maxCol += 1
	_grid.setMaxColumn(maxCol)
	_grid.setPaddingBottom(130)


func _initBtnPayment() -> void:
	_btnPayment = EndlessBossPaymentIcon.create(0.7, "EndlessBossPaymentShow_Shop")
	var main: Control = ui("_layoutMain")
	main.add_child(_btnPayment)
	EventUiUtils.setPos(_btnPayment, Vector2(50, main.size.y - 125))


func setSelected(isSelected: bool) -> void:
	super(isSelected)
	if isSelected:
		reloadAll()
		if _endlessBossLayer:
			_endlessBossLayer.enableInfoIconTooltip(ui("_imgInfoTooltip"))


func reloadAll() -> void:
	reloadShopPacks()
	if is_instance_valid(_popupChestRate):
		_popupChestRate.queue_free()
	if is_instance_valid(_popupShopBuy):
		_popupShopBuy.queue_free()
	_updateRedDots()


func reloadShopPacks() -> void:
	if not _curBtnTab:
		return
	if _curBtnTab == _btnTabEquipment:
		_shopPacksData = _shopData.getGearShopPacks()
	else:
		_shopPacksData = _shopData.getSkinShopPacks()
	if _grid:
		_grid.reloadData(_shopPacksData.size())


func _updateRedDots() -> void:
	_btnTabEquipment.setRedDotVisible(_shopData.hasGearRedDot())
	_btnTabSkin.setRedDotVisible(_shopData.hasSkinRedDot())


func _onBuyItemPressed(widget: EndlessBossShopPack) -> void:
	var data := widget.getData()
	var itemID := data.getItemID()
	if _payment.isChestItemID(itemID):
		if not is_instance_valid(_popupChestRate):
			_popupChestRate = EndlessBossChestRatePopup.showPopup(null, data)
			_popupChestRate.setShopTab(self)
			_popupChestRate.setHideCallback(func(): _popupChestRate = null)
	else:
		if not is_instance_valid(_popupShopBuy):
			_popupShopBuy = EndlessBossShopBuyPopup.showPopup(self, data)
			_popupShopBuy.setShopTab(self)
			_popupShopBuy.setHideCallback(func(): _popupShopBuy = null)


func gotoEquipmentTab(gearType: int = 0) -> void:
	_onBtnTabPressed(_btnTabEquipment)
	_gotoGearType(gearType)


func gotoSkinTab(skinID: int = 0) -> void:
	_onBtnTabPressed(_btnTabSkin)
	_gotoSkinID(skinID)


func _gotoGearType(gearType: int) -> void:
	if not gearType or gearType < 0:
		return
	var idx := -1
	for i in _shopPacksData.size():
		var config = EndlessBossUtils.getGearAndRarityConfig(_shopPacksData[i].getItemID())
		if config and config.gearConfig and config.gearConfig.type == gearType:
			idx = i
			break
	if idx >= 0:
		_scrollToThenHighlight(idx)
	else:
		for i in _shopPacksData.size():
			if _payment.isChestItemID(_shopPacksData[i].getItemID()):
				_highlightIdx(i)


func _gotoSkinID(skinID: int) -> void:
	if not skinID or skinID < 0:
		return
	var idx := -1
	for i in _shopPacksData.size():
		if _shopPacksData[i].getItemID() == skinID:
			idx = i
			break
	_scrollToThenHighlight(idx)


## ck.TableView.scrollToCellIndex: the row of the cell at the top
func _scrollToThenHighlight(idx: int) -> void:
	if idx < 0:
		return
	if _grid:
		# after the deferred relayout of reloadData (the max offset)
		_grid.list.scroll_to.call_deferred(float(idx / maxi(1, _grid._maxColumn)) * CELL.y)
	_highlightIdx(idx)


func _highlightIdx(idx: int) -> void:
	get_tree().create_timer(0.5).timeout.connect(func():
		if not is_instance_valid(self) or not _grid:
			return
		var cells := _grid.getCells()
		if idx < cells.size() and is_instance_valid(cells[idx]):
			cells[idx].animLightSweep())


func setIsWaitingBuyResponse(value: bool) -> void: _isWaitingBuyResponse = value
func isWaitingBuyResponse() -> bool: return _isWaitingBuyResponse


## endless_boss.ResponseShopBuy
func onShopBuyResponse(response) -> void:
	if not _shopData.isMainShopPack(int(response.packID)):
		return
	setIsWaitingBuyResponse(false)
	if is_instance_valid(_popupShopBuy):
		_popupShopBuy.onShopBuyResponse()
	if is_instance_valid(_popupChestRate):
		_popupChestRate.onShopBuyResponse()
		_popupChestRate.hide_popup()
	reloadShopPacks()
	_endlessBossLayer.updateCurrencyByItemID(ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME)
	var rewards: Array = response.get("rewards", [])
	var chestRewards: Array = response.get("chestRewards", [])
	if rewards.is_empty() and chestRewards.is_empty():
		return
	var item = rewards[0] if not rewards.is_empty() else {}
	var itemID := int(item.get("itemId", 0))
	var amount := int(item.get("amount", 0))
	if chestRewards.size() > 0:
		var popup := EndlessBossChestOpenPopup.showPopup(null, chestRewards)
		popup.setHideCallback(func():
			if not is_instance_valid(self):
				return
			if not is_instance_valid(_shopBuyResultPopup):
				_shopBuyResultPopup = EndlessBossShopBuyResultPopup.showPopup(null, response)
				_shopBuyResultPopup.setHideCallback(func():
					var gearItems: Array = _shopBuyResultPopup.getGearItems()
					var normalItems: Array = _shopBuyResultPopup.getNormalItems()
					_endlessBossLayer.animCollectItems(gearItems, ItemGiftData.createFromDataGifts(normalItems), ui("_imgInventory"), self))
			else:
				_shopBuyResultPopup.setData(response)
				_shopBuyResultPopup.show_popup())
		popup.setOnSkipCallback(func(): popup.hide_popup())
	elif EndlessBossUtils.isGearID(itemID):
		var gearData := _inventory.getShopGear(itemID)
		var gearItems := []
		for i in amount:
			gearItems.append(gearData)
		_endlessBossLayer.animCollectGears(gearItems, 0, true)
	else:
		_endlessBossLayer.animCollectItems(null, [ItemGiftData.create(itemID, amount)], ui("_imgInventory"), self)
