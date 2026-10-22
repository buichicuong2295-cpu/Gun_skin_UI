## PopupNotiExpiredItems — ported from src/game/lobby/ui/PopupNotiExpiredItems.js (layout Res.PopupNotiExpiredItem)
## On lobby enter: the VIP packs ending within 48 h, the items ending within 24 h, the items that just ran out
## (EXPIRED_ITEMS_INFO), each with a "+" (where to get more: shop, VIP, quest, events; else a callout "from events").
## Tap an item = its hint (TODO: hide the tips on scroll). Sections stack in a ScrollList; the popup grows with them (max 900).
## A near-expired item / VIP is shown once a day (DataLobbyModule's show-time cache, kept here as statics).
## Inner classes: ExpiredItemWidget (an ItemCell + the "+"), ExpiredVipWidget.
class_name PopupNotiExpiredItems
extends PopupBehavior

const HEADER := 195
const FOOTER := 120
const PADDING := 20
const ITEM_HEIGHT := 160
const MAX_HEIGHT := 900
const MAX_SHOW_TIME := 1
const MAX_REMAIN_HOUR := 24
const MAX_REMAIN_HOUR_FOR_VIP := 48
const POPUP_NAME := "PopupNotiExpiredItems"
const EXPIRED_ITEM_SHOW_TIME_CACHE_KEY := "EXPIRED_ITEM_SHOW_TIME_CACHE_KEY"

static var _nearExpiredItemShowTime: Dictionary = {}
static var _cacheKeyRead := ""

var _vipIcons: Array = []  # ExpiredVipWidget
var _nearExpiredItemWidgets: Array = []  # ExpiredItemWidget
var _expiredItemWidgets: Array = []
var _scroll: ScrollList = null
var _sections: Array = []  # the scroll view's children, top to bottom
var _hintDelegate: ItemHintDelegate = null
var _calloutNotAvailableItem: GuiCallOut = null


## MenuLayer._checkExpiredItems: the popup when something is about to end (not shown today yet) or just ended
static func checkAndShow(callback := Callable()) -> PopupNotiExpiredItems:
	var nearExpiredItems := ItemsManager.getInstance().getNearExpiredItems(MAX_REMAIN_HOUR * 3600)
	var nearExpiredVips := VipManager.getInstance().getNearExpiredVips(MAX_REMAIN_HOUR_FOR_VIP * 3600)
	nearExpiredItems = nearExpiredItems.filter(func(it): return getShowTimeOfItem(it.getId()) < MAX_SHOW_TIME)
	nearExpiredVips = nearExpiredVips.filter(func(v): return getShowTimeOfItem(v.getType()) < MAX_SHOW_TIME)
	var lm := LobbyModule.getInstance()
	var expiredItemIds := ItemsManager.getInstance().filterItemIdNotAvailable(lm.getExpiredItemIds())
	if nearExpiredItems.size() + nearExpiredVips.size() + expiredItemIds.size() <= 0:
		return null
	var popup := showPopup(callback)
	if popup:
		popup.setItemList(nearExpiredItems, nearExpiredVips, expiredItemIds)
		countShowTime(nearExpiredItems, nearExpiredVips)
	lm.getData().erase("expiredItemIds")  # DataLobbyModule.setExpiredItemIds(null)
	return popup


static func showPopup(callback := Callable()) -> PopupNotiExpiredItems:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := PopupNotiExpiredItems.new()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.show_popup()
	popup.setHideCallback(callback)
	return popup


# ──────────────────────── show-time cache (DataLobbyModule.readCache / getShowTimeOfItem / countShowTime) ────────────────────────

static func _getExpiredItemsCacheKey() -> String:
	var userId := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	var today := Time.get_date_string_from_system()  # yyyy-MM-dd
	return "%s_%s_%s" % [EXPIRED_ITEM_SHOW_TIME_CACHE_KEY, userId, today]


static func readCache() -> void:
	var key := _getExpiredItemsCacheKey()
	if key == _cacheKeyRead:
		return
	_cacheKeyRead = key
	_nearExpiredItemShowTime = {}
	var s := UserData.getStringFromKey(key, "")
	if s != "":
		var d = JSON.parse_string(s)
		if d is Dictionary:
			_nearExpiredItemShowTime = d


static func getShowTimeOfItem(itemIdOrVipType: int) -> int:
	readCache()
	return int(_nearExpiredItemShowTime.get(str(itemIdOrVipType), 0))


static func countShowTime(items: Array, vips: Array) -> void:
	readCache()
	var ids: Array = items.map(func(it): return it.getId())
	ids.append_array(vips.map(func(v): return v.getType()))
	for id in ids:
		_nearExpiredItemShowTime[str(id)] = int(_nearExpiredItemShowTime.get(str(id), 0)) + 1
	UserData.setStringFromKey(_getExpiredItemsCacheKey(), JSON.stringify(_nearExpiredItemShowTime))


# ──────────────────────── popup ────────────────────────

func _init() -> void:
	super()
	syncAllChild(Res.PopupNotiExpiredItem)
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_CENTER)  # _ccs.setNormalizedPosition(0.5, 0.5)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_pinBtnCloseToBottom()
	ui("_txtVip").visible = false  # UNUSED?
	_initScroll()
	_localize()
	_initTip()


func _ready() -> void:
	super()
	for c in _sections:  # (the ScrollList makes its content on ready) hidden sections take no room
		_scroll.add_item(c)
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_v = null): checkChangeAndRefresh())
	EventBus.addListenerToNode(self, CustomEvent.ON_CLAIM_VIP_GIFTS, func(_v = null): checkChangeAndRefresh())
	EventBus.addListenerToNode(self, CustomEvent.ON_BUY_VIP, func(v = null): _onBuyVip(v))


## _layoutChildrenY sets _imgPopup.height without a doLayout, so in Cocos _btnClose keeps its y above the
## popup's bottom (88.8); its percent-Y anchor would move it with the new height: anchor it to the bottom instead
func _pinBtnCloseToBottom() -> void:
	var popup: Control = ui("_imgPopup")
	var close: Control = ui("_btnClose")
	var popupH := popup.offset_bottom - popup.offset_top  # (centre-anchored: the offsets are its size)
	var h := close.offset_bottom - close.offset_top
	var cocosY := (1.0 - close.anchor_top) * popupH - (close.offset_top + close.pivot_offset.y)
	close.anchor_top = 1.0
	close.anchor_bottom = 1.0
	close.offset_top = -cocosY - close.pivot_offset.y
	close.offset_bottom = close.offset_top + h


## the layout's ScrollContainer stays (native scroll off); its sections move into a ScrollList, in the same order
func _initScroll() -> void:
	var sv := ui("_scrollView") as ScrollContainer
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var content: Control = sv.get_node("_scrollView_Content")
	_sections = content.get_children()
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.item_align = ScrollList.ItemAlign.CENTER
	sv.get_parent().add_child(_scroll)
	_scroll.position = sv.position
	_scroll.size = sv.size
	sv.visible = false
	for c in _sections:
		var ctl := c as Control
		var sz := Vector2(ctl.offset_right - ctl.offset_left, ctl.offset_bottom - ctl.offset_top)
		ctl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		ctl.position = Vector2.ZERO
		ctl.custom_minimum_size = sz
		ctl.size = sz
		ctl.pivot_offset = sz * 0.5
		if ctl is Panel:
			(ctl as Panel).add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		content.remove_child(ctl)
		ctl.owner = null


func _localize() -> void:
	var close := ui("_txtClose") as Label
	close.text = Localization.text("txt_close")
	TextUtils.fitTextWidth(close, 180)
	var near := ui("_txtNearExpiredItem") as Label
	near.text = Localization.text("txt_near_expired_item")
	TextUtils.fitTextWidth(near, 490)
	var exp := ui("_txtExpiredItem") as Label
	exp.text = Localization.text("txt_items_expired")
	exp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TextUtils.adjustFontSizeWithArea(exp, Vector2(490, 100))
	# the label is 490 wide, as tall as its wrapped text (its section grows with it)
	var ls := Utility._settings(exp)
	var font: Font = ls.font if ls.font else exp.get_theme_font(&"font")
	var h := font.get_multiline_string_size(exp.text, HORIZONTAL_ALIGNMENT_CENTER, 490, ls.font_size).y + 6
	exp.custom_minimum_size = Vector2(490, h)
	exp.size = exp.custom_minimum_size
	exp.pivot_offset = exp.size * 0.5


func _initTip() -> void:
	var popup: Control = ui("_imgPopup")
	_hintDelegate = ItemHintDelegate.new(popup)
	_calloutNotAvailableItem = GuiCallOut.create(Localization.text("txt_item_from_event_hint"), GuiCallOut.TYPE_TOP_LEFT)
	_calloutNotAvailableItem.visible = false
	popup.add_child(_calloutNotAvailableItem)


func _onTouchItem(sender: Control, _type: int) -> void:
	_hideNotAvailableCallout()
	var itemId := int(sender.get_meta(&"id", 0))
	if itemId == 0:
		return
	var popup: Control = ui("_imgPopup")
	var p := popup.get_global_transform_with_canvas().affine_inverse() * (sender.get_global_transform_with_canvas() * (sender.size * 0.5))
	_hintDelegate.showItemHint(itemId, 5, p - Vector2(0, 10))


func _onBuyVip(vipType) -> void:
	if vipType == null:
		return
	var idx := -1
	for i in _vipIcons.size():
		if _vipIcons[i].getID() == int(vipType):
			idx = i
	if idx < 0:
		return
	_vipIcons[idx].queue_free()
	_vipIcons.remove_at(idx)
	if _getItemCount() == 0:
		_close()
	else:
		_relayout()


func checkChangeAndRefresh() -> void:
	var hasChange := false
	if _checkUpdatedItemInList(_nearExpiredItemWidgets):
		hasChange = true
	if _checkUpdatedItemInList(_expiredItemWidgets):
		hasChange = true
	if hasChange:
		if _getItemCount() == 0:
			_close()
		else:
			_relayout()


func _checkUpdatedItemInList(list: Array) -> bool:
	var hasChange := false
	for i in range(list.size() - 1, -1, -1):
		var w = list[i]
		if w.hasChanged():
			hasChange = true
			w.queue_free()
			list.remove_at(i)
	return hasChange


func _getItemCount() -> int:
	return _vipIcons.size() + _nearExpiredItemWidgets.size() + _expiredItemWidgets.size()


func _showNotAvailableCallout(widget: Control) -> void:
	var popup: Control = ui("_imgPopup")
	_calloutNotAvailableItem.setPos(popup.get_global_transform_with_canvas().affine_inverse() * widget.get_global_transform_with_canvas().origin)
	_calloutNotAvailableItem.show_callout(3)


func _hideNotAvailableCallout() -> void:
	if _calloutNotAvailableItem.visible:
		_calloutNotAvailableItem.hide_callout()


func _hideAllTip() -> void:
	_hintDelegate.hideItemHint()
	_hideNotAvailableCallout()


func _createItemWidget(itemData: ItemData) -> ExpiredItemWidget:
	var itemId := itemData.getId()
	var widget := ExpiredItemWidget.new(itemData)
	widget.setItemTouched(false)
	widget.setItemTouchCallback(true, _onTouchItem)
	var fromFeature := ItemsManager.getInstance().getItemFromFeature(itemId)
	var onClickAdd: Callable
	if fromFeature == ItemConstants.FROM_FEATURE.NONE:
		onClickAdd = _showNotAvailableCallout.bind(widget)
	else:
		onClickAdd = ItemsManager.getFindMoreFunc(fromFeature, itemId)
	widget.setBtnAddClickCallback(func():
		_hideAllTip()
		if onClickAdd.is_valid():
			onClickAdd.call())
	return widget


func _createVipWidget(vipInfo) -> ExpiredVipWidget:
	var widget := ExpiredVipWidget.new(vipInfo)
	widget.setItemTouched(false)
	var vipType: int = vipInfo.getType()
	widget.setBtnAddClickCallback(func():
		_hideAllTip()
		VipManager.getInstance().showPopup(vipType))
	return widget


## items: ItemData (ending soon); vips: VipData.Info (ending soon); expiredItemIds: ids that ran out
func setItemList(nearExpiredItems: Array, nearExpiredVips: Array, expiredItemIds: Array) -> void:
	ui("_txtNearExpiredItem").visible = false
	_setListVip(nearExpiredVips)
	_setListNearExpiredItems(nearExpiredItems)
	_setListExpiredItems(expiredItemIds.map(func(id): return ItemData.create(id)))
	_relayout()


func _setListVip(vipList: Array) -> void:
	var visible_ := vipList.size() > 0
	ui("_layoutVip").visible = visible_
	ui("_imgLine1").visible = visible_
	if not visible_:
		return
	ui("_txtNearExpiredItem").visible = true
	_vipIcons = []
	for v in vipList:
		var icon := _createVipWidget(v)
		_vipIcons.append(icon)
		ui("_layoutVip").add_child(icon)


func _setItemToLayout(layout: Control, items: Array) -> Array:
	for c in layout.get_children():
		c.queue_free()
	var widgets := []
	for it in items:
		var w := _createItemWidget(it)
		widgets.append(w)
		layout.add_child(w)
	return widgets


func _setListNearExpiredItems(items: Array) -> void:
	var visible_ := items.size() > 0
	ui("_layoutNearExpiredItems").visible = visible_
	ui("_imgLine2").visible = visible_
	if not visible_:
		return
	ui("_txtNearExpiredItem").visible = true
	_nearExpiredItemWidgets = _setItemToLayout(ui("_layoutNearExpiredItems"), items)


func _setListExpiredItems(items: Array) -> void:
	var visible_ := items.size() > 0
	ui("_txtExpiredItem").visible = visible_
	ui("_layoutExpiredItem").visible = visible_
	if not visible_:
		return
	_expiredItemWidgets = _setItemToLayout(ui("_layoutExpiredItem"), items)


func _relayout() -> void:
	_relayoutLayout(ui("_layoutVip"), _vipIcons)
	_relayoutLayout(ui("_layoutNearExpiredItems"), _nearExpiredItemWidgets)
	_relayoutLayout(ui("_layoutExpiredItem"), _expiredItemWidgets)
	_layoutChildrenY()


## rows of 3 (ITEM_HEIGHT apart), the layout as tall as its rows; the best "+" first
func _relayoutLayout(layout: Control, widgets: Array) -> void:
	var nRow := ceili(widgets.size() / 3.0)
	var h := nRow * ITEM_HEIGHT + PADDING
	layout.custom_minimum_size.y = h
	layout.size.y = h
	ItemsManager._stableSort(widgets, func(a, b): return b.compareWith(a))
	EventUiUtils.layoutGrid(widgets, Vector2(layout.size.x * 0.5, h * 0.5), ITEM_HEIGHT, ITEM_HEIGHT, 3)


## the visible sections top to bottom; the list as tall as them (max MAX_HEIGHT - 250), the popup 250 taller
func _layoutChildrenY() -> void:
	var visibleSections := _sections.filter(func(c): return c.visible)
	var totalHeight := 0.0
	for c in visibleSections:
		totalHeight += (c as Control).size.y
	var listH := minf(totalHeight, MAX_HEIGHT - 250)
	var popupH := minf(MAX_HEIGHT, totalHeight + 250)
	var popup: Control = ui("_imgPopup")
	var centreY := (popup.offset_top + popup.offset_bottom) * 0.5
	popup.offset_top = centreY - popupH * 0.5
	popup.offset_bottom = centreY + popupH * 0.5
	popup.pivot_offset = Vector2(popup.pivot_offset.x, popupH * 0.5)
	var sv: Control = ui("_scrollView")
	# _scrollView sits 150 above the popup's bottom (anchor bottom); the list keeps that, centred when shorter
	_scroll.size = Vector2(sv.size.x, listH)
	_scroll.position = Vector2(sv.position.x, popupH - 150 - listH)
	_scroll._relayout.call_deferred()  # (section sizes changed)


func getWidgets() -> Dictionary:
	return {"vip": _vipIcons, "near": _nearExpiredItemWidgets, "expired": _expiredItemWidgets}


## ExpiredItemWidget: an ItemCell (frame shown) with a green "+" under it (dimmed when nothing gives the item)
## and the time left (or the amount) just above the "+"
class ExpiredItemWidget extends ItemCell:
	var _remainTime := 0.0
	var _btnAdd: TextureButton = null
	var _addClickCallback := Callable()
	var _featureFrom := ItemConstants.FROM_FEATURE.NONE
	var _isAvailable := false

	func _init(itemData: ItemData = null) -> void:
		super()
		_initCCS()
		_initUI()
		if itemData == null:
			return
		setID(itemData.getId())
		var remainSec := itemData.getExp()
		if remainSec > 0:
			_setRemainTime(remainSec)
		else:
			setAmount(itemData.getAmount())

	func hasChanged() -> bool:
		var d := ItemsManager.getInstance().getItemInventory(_id)
		if d == null:
			return false
		if d.getExp() > 0:
			return _remainTime < d.getExp()
		return _amount < d.getAmount()

	func _initUI() -> void:
		_initButtonAdd()
		var pnl := _pnlBackground
		var t := getTxtAmount()
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.reset_size()
		t.set_anchors_preset(Control.PRESET_TOP_LEFT)
		# x at the panel centre, y = the "+" (5 under the bottom) + 40, Cocos y up
		t.position = Vector2(pnl.size.x * 0.5, pnl.size.y - 35) - t.size * 0.5
		t.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_imgBgr.visible = true

	func _initButtonAdd() -> void:
		_btnAdd = TextureButton.new()
		_btnAdd.texture_normal = ResMgr.getFrame("btn_plus_green.png")
		_btnAdd.texture_pressed = _btnAdd.texture_normal
		_pnlBackground.add_child(_btnAdd)
		if _btnAdd.texture_normal:
			_btnAdd.size = _btnAdd.texture_normal.get_size()
		_btnAdd.pivot_offset = _btnAdd.size * 0.5
		_btnAdd.position = Vector2(_pnlBackground.size.x * 0.5, _pnlBackground.size.y + 5) - _btnAdd.size * 0.5
		_btnAdd.pressed.connect(_onClickAdd)

	func setBtnAddClickCallback(cb: Callable) -> void:
		_addClickCallback = cb

	func _onClickAdd() -> void:
		Sound.playSoundEffect(SoundEffects.button_click)
		if _addClickCallback.is_valid():
			_addClickCallback.call()

	func setID(itemID) -> void:
		super(itemID)
		EventUiUtils.fitMin(_imgItem, _pnlBackground.size.x - 10, _pnlBackground.size.y - 10)
		_featureFrom = ItemsManager.getInstance().getItemFromFeature(int(itemID))
		_setAvailable(_featureFrom != ItemConstants.FROM_FEATURE.NONE)

	func _setRemainTime(seconds: float) -> void:
		_remainTime = seconds
		getTxtAmount().text = InventoryUtils.second2Exp(seconds)

	func isAvailable() -> bool:
		return _isAvailable

	## setBright: the disabled "+" look (still tappable)
	func _setAvailable(v: bool) -> void:
		_isAvailable = v
		var f := "btn_plus_green.png" if v else "btn_plus_green_disable.png"
		_btnAdd.texture_normal = ResMgr.getFrame(f)
		_btnAdd.texture_pressed = _btnAdd.texture_normal

	func compareWith(w) -> int:
		return _getScoreToSort() - w._getScoreToSort()

	## higher first: shop 2, other features 1, nowhere 0
	func _getScoreToSort() -> int:
		if not _isAvailable:
			return 0
		return 2 if _featureFrom == ItemConstants.FROM_FEATURE.SHOP else 1

	func getBtnAdd() -> TextureButton:
		return _btnAdd


## ExpiredVipWidget: the VIP pack's icon, its time left, "+" = the VIP popup
class ExpiredVipWidget extends ExpiredItemWidget:
	func _init(vipInfo = null) -> void:
		super(null)
		_imgBgr.visible = false
		if vipInfo == null:
			return
		setVipType(vipInfo.getType())
		_setRemainTime(TimeUtil.getSecondsLeft(vipInfo.getExpireTime() * 0.001))

	func setVipType(vipType: int) -> void:
		_id = vipType
		Utility.reloadImageTexture(_imgItem, VipUtils.getVipIcon(vipType))
		EventUiUtils.fitMin(_imgItem, _pnlBackground.size.x - 10, _pnlBackground.size.y - 10)
		_setAvailable(true)

	func _getScoreToSort() -> int:
		return 0

	func hasChanged() -> bool:
		var pack = VipData.getInstance().getPack(_id)
		if pack == null:
			return false
		return _remainTime < TimeUtil.getSecondsLeft(pack.getExpireTime() * 0.001)
