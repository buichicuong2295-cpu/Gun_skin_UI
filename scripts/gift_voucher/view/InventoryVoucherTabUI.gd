## InventoryVoucherTabUI — ported from src/game/inventory/view/InventoryVoucherTabUI.js (layout Ccs.InventoryVoucherTabUI)
## The inventory's voucher tab: the selected voucher on top (GiftVoucherWidget + its tooltip with the gifts), a grid
## of GiftVoucherWidget below (available first, type, price). The "use" button does nothing (as the JS).
## The node's origin is the panel's bottom centre.
class_name InventoryVoucherTabUI
extends BaseNode

var _tab: VoucherTab = null
var _voucher: GiftVoucherWidget = null
var _tooltip: GiftVoucherToolTip = null
var _showVoucherId := 0


func _init(width: float = 640, height: float = 1000) -> void:
	super()
	syncAllChild(Ccs.InventoryVoucherTabUI)
	_tab = VoucherTab.new(ui("_tab"))
	_tab.setGroup(ItemConstants.GROUP.VOUCHER)
	_tab.setDelegate(self)
	_voucher = GiftVoucherWidget.create()
	EventUiUtils.adopt(_voucher, ui("_voucher"))
	_tooltip = GiftVoucherToolTip.new(ui("_tooltip"))
	_adjustWithSize(width, height)


## (the tooltip inside also has a "_pnl": the tab's own by path)
func _adjustWithSize(width: float, height: float) -> void:
	var pnl: Control = _rootNode.get_node("_pnl")
	pnl.offset_left = -width * 0.5
	pnl.offset_right = width * 0.5
	pnl.offset_top = -height
	pnl.offset_bottom = 0
	_tab.setPanelSize(width, height - (pnl.get_node("_pnlInfo") as Control).size.y)


func reload(vouchers: Array) -> void:
	vouchers = sortVouchers(vouchers)
	_tab.reload(vouchers)
	if vouchers.size() > 0:
		showVoucherInfo(vouchers[0])
		_tooltip.show_(0.2)
		_tab.selectItem(vouchers[0].getID())


## available first, then type (descending), then price (descending)
static func sortVouchers(vouchers: Array) -> Array:
	var out := vouchers.duplicate()
	ItemsManager._stableSort(out, func(a, b) -> float: return b.getPrice() - a.getPrice())
	ItemsManager._stableSort(out, func(a, b) -> float: return b.getType() - a.getType())
	ItemsManager._stableSort(out, func(a, b) -> float: return int(b.isAvailable()) - int(a.isAvailable()))
	return out


func showVoucherInfo(info: GiftVoucherManager.Info) -> void:
	_showVoucherId = info.getID()
	_voucher.setInfo(info)
	_tooltip.setInfo(info, GiftVoucherToolTip.TYPE_PERCENTAGE)
	GameUtils.setGrayScaleEnabled(ui("_btnUse"), not info.isAvailable())


## a card tapped in the grid
func selectVoucher(id: int) -> void:
	_tab.selectItem(id)
	var info := GiftVoucherManager.getInstance().findVoucherWithId(id)
	if info:
		showVoucherInfo(info)


func isScrolling() -> bool:
	return _tab.isScrolling()


func getTabSize() -> Vector2:
	return _tab.getTabSize()


func getVoucherWidgets() -> Array:
	return _tab.getCurrentItemUIs()


func show_tab() -> void:
	_tab.show()


## InventoryTabUI with GiftVoucherWidget cells (createCell, cell size GiftVoucherWidget.SIZE)
class VoucherTab extends InventoryTabUI:
	func _layoutScroll(pos: Vector2, sz: Vector2) -> void:
		_scroll.position = pos
		_scroll.size = sz
		_numColumns = maxi(1, floori(sz.x / GiftVoucherWidget.SIZE.x))

	func reload(items: Array) -> void:
		_itemsData = items
		_infos = items
		reloadData()

	func reloadData() -> void:
		if not _scroll.is_inside_tree():
			reloadData.call_deferred()
			return
		_scroll.clear_items()
		_cells = []
		var w := _scroll.size.x
		var cell := GiftVoucherWidget.SIZE
		var rows := ceili(float(_infos.size()) / _numColumns)
		for r in rows:
			var row := Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(w, cell.y)
			row.size = row.custom_minimum_size
			_scroll.add_item(row)
			var n := mini(_numColumns, _infos.size() - r * _numColumns)
			var full := cell.x * _numColumns
			for c in n:
				var widget := GiftVoucherWidget.create()
				row.add_child(widget)
				widget.setInfo(_infos[r * _numColumns + c], r * _numColumns + c, _delegate)
				widget.position = Vector2(w * 0.5 - full * 0.5 + cell.x * (c + 0.5), cell.y * 0.5)
				_cells.append(widget)

	func selectItem(id: int) -> void:
		for c in getCurrentItemUIs():
			c.select(c.getId() == id)

	func show() -> void:
		var items := getCurrentItemUIs()
		for i in items.size():
			items[i].show_(i * 0.05)
