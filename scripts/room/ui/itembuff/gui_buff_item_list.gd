## GuiBuffItemList — ported from src/game/room/ui/itembuff/GuiBuffItemList.js (layout Ccs.GuiBuffItemList): my buff
## items in a panel on the right edge (columns of up to 6, 75 x 80 px); with more than 2 items the arrow at the
## bottom folds it to 2 items / unfolds it. The node's origin is the right edge, middle of the panel.
class_name GuiBuffItemList
extends BaseNode

const DX := 75.0
const DY := 80.0

var _itemWidgets: Array = []  # ItemBuffWidget
var _itemMap: Dictionary = {}  # item id -> ItemBuffWidget
var _buffItems: Array = []  # ItemData
var _isShown := true
var _minVisibleColumnCount := 0
var _minShownItemCount := 2
var _layoutInner: Control
var _layoutItems: Control
var _layoutToggle: Control
var _imgArrow: Control


static func create() -> GuiBuffItemList:
	return GuiBuffItemList.new()


func _init() -> void:
	super()
	name = "GuiBuffItemList"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Ccs.GuiBuffItemList)
	_layoutInner = ui("_layoutInner")
	_layoutItems = ui("_layoutItems")
	_layoutToggle = ui("_layoutToggle")
	_imgArrow = ui("_imgArrow")
	# top-left anchors for relayoutItems, keeping the layout's rect (its parent has no size before the tree: the rect
	# from the inner panel's fixed size)
	var innerSize := _layoutInner.size
	var itemsPos := Vector2(_layoutItems.anchor_left, _layoutItems.anchor_top) * innerSize
	var itemsEnd := Vector2(_layoutItems.anchor_right, _layoutItems.anchor_bottom) * innerSize
	_layoutItems.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_layoutItems.position = itemsPos
	_layoutItems.size = itemsEnd - itemsPos
	_layoutToggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_layoutToggle.gui_input.connect(_onToggleInput)
	_layoutInner.mouse_filter = Control.MOUSE_FILTER_IGNORE  # JS _layoutInner touch disabled: taps between the icons shoot


## setBuffItems(items): one widget per buff item, by item id
func setBuffItems(buffItems: Array) -> void:
	buffItems.sort_custom(func(a: ItemData, b: ItemData): return a.getId() < b.getId())
	_buffItems = buffItems
	for w in _itemWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_itemWidgets = []
	_itemMap = {}
	for d in buffItems:
		var w := ItemBuffWidget.create()
		w.setOutOfItemCallback(onOutOfItem)
		w.setData(d.getId(), d.getAmount())
		_itemMap[d.getId()] = w
		_layoutItems.add_child(w)
		_itemWidgets.append(w)
	relayoutItems()


func onOutOfItem(_w) -> void:
	pass


## startUsingItem(itemId, buff): the badge takes what the server spent (and the inventory), the green timer starts
func startUsingItem(itemId: int, buff) -> ItemBuffWidget:
	var w: ItemBuffWidget = _itemMap.get(itemId)
	if w == null or not is_instance_valid(w):
		return null
	var spent: float = w.getItemAmount() - buff.amount
	w.spendAmount(spent)
	ItemsManager.getInstance().addItemInventoryAmount(itemId, -spent)
	if w.isUsing():
		return null
	w.startCountdown(ItemBuffWidget.CountdownType.USING, buff.expiredSecond, buff.getDuration())
	return w


func getItemWidget(itemId: int) -> ItemBuffWidget:
	var w = _itemMap.get(itemId)
	return w if w and is_instance_valid(w) else null


func getItemWidgets() -> Array:
	return _itemWidgets


func setAllItemEnabled(enabled: bool) -> void:
	for w in _itemWidgets:
		w.setItemEnabled(enabled)


func setBuffEnabled(itemId: int, enabled: bool) -> void:
	var w := getItemWidget(itemId)
	if w and _itemWidgets.has(w):
		w.setItemEnabled(enabled)


func checkAutoUse() -> void:
	for w in _itemWidgets:
		w.checkAutoUse()


## checkItemAmount(itemId): an empty buff leaves the list (the panel hides when none is left)
func checkItemAmount(itemId: int) -> void:
	for i in _itemWidgets.size():
		var w: ItemBuffWidget = _itemWidgets[i]
		if w.getItemId() != itemId:
			continue
		if w.getItemAmount() > 0:
			return
		w.queue_free()
		_itemWidgets.remove_at(i)
		if _itemWidgets.is_empty():
			visible = false
			return
		relayoutItems()
		return


## relayoutItems: rows of up to 6 per column, the inner panel sized to them (at least 130 high), the toggle below
func relayoutItems() -> void:
	var n := _itemWidgets.size()
	var minShown := mini(_minShownItemCount, n)
	var itemCnt := n if _isShown else minShown
	var maxRow := mini(itemCnt, 6)
	var nCol := ceili(float(itemCnt) / maxRow) if maxRow > 0 else 0
	var nRow := ceili(float(itemCnt) / nCol) if nCol > 0 else 0
	_layoutToggle.visible = nCol > _minVisibleColumnCount and _buffItems.size() > _minShownItemCount
	var width := DX * nCol
	var height := DY * nRow
	var dheight := _layoutToggle.size.y if _layoutToggle.visible else 0.0
	for i in n:
		_itemWidgets[i].visible = i < itemCnt
	var inner := Vector2(width + 20, maxf(height + dheight + 18, 130))
	# _layoutInner: anchored at the right middle of _layoutRoot
	_layoutInner.offset_left = -inner.x
	_layoutInner.offset_right = 0
	_layoutInner.offset_top = -inner.y * 0.5
	_layoutInner.offset_bottom = inner.y * 0.5
	_layoutInner.pivot_offset = inner * 0.5
	# _layoutItems: (inner width, rows + toggle), its centre dheight + height / 2 up from the bottom (Cocos)
	var itemsSize := Vector2(inner.x, height + dheight)
	var cy := dheight + height * 0.5 if dheight > 0 else inner.y * 0.5
	_layoutItems.size = itemsSize
	_layoutItems.position = Vector2(inner.x * 0.5, inner.y - cy) - itemsSize * 0.5
	# meow.utils.layoutGrid(shown, centre, dx, dy, nCol): rows from the top, each row centred
	var centre := itemsSize * 0.5
	for i in itemCnt:
		var row := i / nCol
		var col := i % nCol
		var inRow := mini(nCol, itemCnt - row * nCol)
		var x := centre.x + (col - (inRow - 1) * 0.5) * DX
		var y := centre.y - (nRow - 1) * 0.5 * DY + row * DY
		_itemWidgets[i].position = Vector2(x, y)
	_imgArrow.rotation_degrees = 180 if _isShown else 0


func _onToggleInput(event: InputEvent) -> void:
	var released: bool = (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
		and not event.pressed) or (event is InputEventScreenTouch and not event.pressed)
	if released:
		accept_event()
		_toggleVisible()


func _toggleVisible() -> void:
	playAnimVisible(not _isShown)


func playAnimVisible(v: bool) -> void:
	if _isShown == v:
		return
	_isShown = v
	relayoutItems()


func isShown() -> bool:
	return _isShown


func setBuffGoldEnabled(enabled: bool) -> void:
	for w in _itemWidgets:
		if w.isBuffGold():
			w.setItemEnabled(enabled)


func haveBuffGoldAutoUse() -> bool:
	for w in _itemWidgets:
		if w.isAutoUse() and w.isBuffGold():
			return true
	return false


## disableBuffsConflictWith(buffId): the buffs that cannot run with it go grey
func disableBuffsConflictWith(buffId: int) -> void:
	var ids := FreemodeData.getInstance().getConflictBuffIdsWith(buffId)
	for w in _itemWidgets:
		if ids.has(w.getItemId()):
			w.setItemEnabled(false)
