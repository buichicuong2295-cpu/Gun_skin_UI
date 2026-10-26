## MedalShopQuickBuyPopup — ported from src/game/medal-shop/ui/MedalShopQuickBuyPopup.js (layout
## Res.medal_shop_quick_buy_popup): the in-room quick shop. Freemode items of the medal shop in a 3-column grid
## (MedalShopQuickBuyItemUI, ScrollList over _scrollViewItems), medal amount, x1 / xN buttons when super mode
## multiplies item use, bought items fly from their cell to the room.
## Opened with MedalShopQuickBuyPopup.showPopup() (asks fresh shop info like RoomModule.showMedalShopQuickBuy);
## kept on its scene after hiding, like RoomScene.medalShopQuickBuy. MedalShopModule forwards buy results here.
## Room hooks (optional, on the current scene): getQuickBuyTargetPosition(itemId) -> Cocos world point the icon flies
## to, onQuickBuyItemArrived(itemId, amount) when it lands (JS adds the quantity to the item bar then).
## TODO(GĐ3): help button item tips, client log of bought amounts, spent-medal animation.
class_name MedalShopQuickBuyPopup
extends PopupBehavior

const MAX_COLUMN := 3
const MARGIN := 10.0

static var _current: MedalShopQuickBuyPopup = null

var _scroll: ScrollList = null
var _medal := 0.0
var _level := 0
var _listItems: Array = []
var _cells: Array = []  # MedalShopQuickBuyItemUI
var _numItemPerBuy := 1
var _btnOptions: Array = []
var _lastBtnX: Control = null


static func getCurrent() -> MedalShopQuickBuyPopup:
	return _current if is_instance_valid(_current) else null


## RoomModule.showMedalShopQuickBuy
static func showPopup(parent: Node = null) -> MedalShopQuickBuyPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_FREEMODE)
	var popup := parent.get_node_or_null("MedalShopQuickBuyPopup") as MedalShopQuickBuyPopup
	if popup == null:
		popup = MedalShopQuickBuyPopup.new()
		PopupManager.showLayer(popup, "MedalShopQuickBuyPopup", parent)
	else:
		popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Res.medal_shop_quick_buy_popup)
	setKeepOnHide(true)
	_initPopup()
	ui("_layoutX").visible = false
	var sv: ScrollContainer = ui("_scrollViewItems")
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	for c in sv.get_children():
		if c is Control:
			(c as Control).visible = false
	_scroll = ScrollList.new()
	_scroll.separation = MARGIN
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_scroll)
	(ui("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	for n in ["_btnX1", "_btnXX"]:
		var b: BaseButton = ui(n)
		b.pressed.connect(_onBtnXClicked.bind(b))


func ovr_rootNode() -> Control:
	return ui("_layoutRoot")


func _ready() -> void:
	super()
	_current = self
	EventBus.addListenerToNode(self, MedalShopModule.EVENT_INFO_UPDATED, _onInfoUpdated)
	_reload()


func _onInfoUpdated(_v) -> void:
	if visible:
		loadListItemWidget()


func _exit_tree() -> void:
	if _current == self:
		_current = null


func show_popup() -> void:
	if _isShowing or _isHiding:
		return
	_reload()
	super()


func _reload() -> void:
	var info := LobbyModule.getInstance().getMyUserInfo()
	_level = int(info.get("level", 0))
	setMedal(float(info.get("medal", 0)))
	loadListItemWidget()
	_updateListOptions()


## x1 / xN (RoomModule.getMyNumItemPerUse(TRACKER)) when super mode is available
func _updateListOptions() -> void:
	var room := RoomModule.getInstance()
	var layoutX: Control = ui("_layoutX")
	if not room.isSuperModeAvailable():
		layoutX.visible = false
		return
	layoutX.visible = true
	_btnOptions = [ui("_btnX1"), ui("_btnXX")]
	var n := room.getMyNumItemPerUse(ItemConstants.ITEM_ID.TRACKER)
	if n <= 1:
		(ui("_btnX1") as Control).set_meta(&"x", 1)
		_onBtnXClicked(ui("_btnX1"))
		layoutX.visible = false
		return
	InventoryItemUI._setText(ui("_txtBtnXX"), "x" + str(n))
	(ui("_btnX1") as Control).set_meta(&"x", 1)
	(ui("_btnXX") as Control).set_meta(&"x", n)
	_onBtnXClicked(_lastBtnX if _lastBtnX else ui("_btnX1"))


func _onBtnXClicked(sender: Control) -> void:
	if not sender.has_meta(&"x"):
		return
	_lastBtnX = sender
	for b in _btnOptions:
		(b as CanvasItem).modulate.a = 0.7
	sender.modulate.a = 1.0
	_numItemPerBuy = sender.get_meta(&"x")
	for cell in _cells:
		if is_instance_valid(cell):
			cell.setFactorAmount(_numItemPerBuy)


## rows of 3 cells; the popup grows 250 px per row above 2 (JS _layoutRoot.height += 250 * (nRow - 2))
func loadListItemWidget() -> void:
	if not _scroll.is_inside_tree():
		loadListItemWidget.call_deferred()
		return
	_listItems = MedalShopData.getInstance().getQuickBuyItems()
	ItemsManager._stableSort(_listItems, func(a, b) -> float: return int(b.isHotDeal()) - int(a.isHotDeal()))
	_scroll.clear_items()
	_cells = []
	var w := _scroll.size.x
	var cellW := MedalShopQuickBuyItemUI.QUICK_SIZE.x
	var gridW := cellW * MAX_COLUMN + MARGIN * (MAX_COLUMN - 1)
	var row: Control = null
	for i in _listItems.size():
		var item: MedalShopData.Item = _listItems[i]
		var col := i % MAX_COLUMN
		if col == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(w, MedalShopQuickBuyItemUI.QUICK_SIZE.y)
			row.size = row.custom_minimum_size
			_scroll.add_item(row)
		var cell := MedalShopQuickBuyItemUI.new()
		row.add_child(cell)
		cell.position = Vector2((w - gridW) * 0.5 + cellW * 0.5 + col * (cellW + MARGIN), MedalShopQuickBuyItemUI.QUICK_SIZE.y * 0.5)
		cell.setId(item.getId())
		cell.setItemId(item.getItemId())
		cell.setItemName(item.getName())
		cell.setNewStatus(item.isNewItem())
		cell.setPrice(item.getPrice(), item.getPriceUnit())
		cell.setAmount(item.getAmount())
		cell.setIcon(item.getIcon())
		cell.setLevelRequired(item.getLevelRequired())
		cell.setLock(_level < item.getLevelRequired())
		cell.setCountdown(item.getCountdown())
		cell.setLifeTime(item.getLifeTime())
		cell.setAttDescription("")
		cell.syncData()
		cell.setRedDotVisisble(item.haveRedDot(_level))
		cell.setEnableOneClickToBuy(true)
		cell.setFactorAmount(_numItemPerBuy)
		_cells.append(cell)
	_scroll.scroll_enabled = ceili(_listItems.size() / float(MAX_COLUMN)) > 2


func setMedal(medal: float) -> void:
	_medal = medal
	InventoryItemUI._setText(ui("_txtMedal"), MeowUtils.formatNumber(medal, 9, true))


func getItemWidgetById(id: int) -> MedalShopQuickBuyItemUI:
	for c in _cells:
		if is_instance_valid(c) and c.getId() == id:
			return c
	return null


func onBuyItemSuccess(id: int, amount: int) -> void:
	runEffectBuyItemSuccess(id, amount)


## the item icon (with "xN") pops on its cell, then flies to the room's item bar / shield and fades
func runEffectBuyItemSuccess(id: int, amount: int) -> void:
	var widget := getItemWidgetById(id)
	var itemId := MedalShopData.getInstance().shopId2ItemId(id)
	var icon := ItemUtils.getItemImage(itemId)
	if widget == null or icon == "":
		return
	var from := widget.getIconPosition()
	var win := GameUtils.getWinSize(self)
	var to := Vector2(win.x * 0.5, 80)
	var room := RoomScene.instance
	if room and room.has_method(&"getQuickBuyTargetPosition"):
		to = room.getQuickBuyTargetPosition(itemId)
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = ResMgr.getTexture(icon)
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	img.z_index = 10
	add_child(img)
	if amount > 1:
		var txt := Utility.createText("x" + str(amount), 40)
		Utility._settings(txt).font = Utility.getNumberFont()
		Utility.setTextColor(txt, Color("#FFEA03"))
		Utility.setOutline(txt, Color("#6E2F08"), 2)
		img.add_child(txt)
		var ts := txt.get_minimum_size()
		txt.position = Vector2(img.size.x * 0.9 - ts.x, img.size.y * (1 - 0.25) - ts.y * 0.5)
	var local := func(p: Vector2) -> Vector2: return GameUtils.toLocal(self, p) - img.pivot_offset
	img.position = local.call(from)
	img.scale = Vector2(0.7, 0.7)
	img.modulate.a = 0.0
	var t := img.create_tween()
	t.tween_property(img, "modulate:a", 1.0, 0.4)
	t.parallel().tween_property(img, "scale", Vector2.ONE, 0.6)
	t.tween_interval(0.03)
	t.tween_property(img, "position", local.call(to), 0.6)
	t.parallel().tween_property(img, "scale", Vector2(0.5, 0.5), 0.6)
	t.tween_callback(func():
		var r := RoomScene.instance if is_inside_tree() else null  # RoomScene.instance (the JS)
		if r and r.has_method(&"onQuickBuyItemArrived") and ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.FREEMODE):
			r.onQuickBuyItemArrived(itemId, amount))
	t.tween_property(img, "modulate:a", 0.0, 0.5)
	t.tween_callback(img.queue_free)


func onBuyItemFailed(returnCode: int, id: int) -> void:
	var unit := MedalShopData.getInstance().getPriceUnit(id)
	if returnCode == MedalShopData.BUY_FAILED_NOT_ENOUGH_MEDAL:
		if unit == ItemConstants.ITEM_ID.GOLD:
			PopupManager.showPopupOutOfGold()
			return
		if unit == ItemConstants.ITEM_ID.GEM:
			PopupManager.showPopupOutOfGem()
			return
	var msg := MedalShopData.getBuyResultMessage(returnCode, MedalShopData.getInstance().shopId2ItemId(id))
	PopupManager.showPopupInform(msg, "emo_6.png", false, "popup_medal_shop_buy_result")
