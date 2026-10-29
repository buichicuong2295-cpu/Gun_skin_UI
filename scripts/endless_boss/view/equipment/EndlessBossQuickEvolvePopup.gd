## EndlessBossQuickEvolvePopup — ported from src/game/endless-boss/view/equipment/EndlessBossQuickEvolvePopup.js
## (+ EndlessBossQuickEvolveResultPopup.js, `isResult`) Quick merge: the gears it will make (preview, 4 columns, tap =
## item hint) and "merge all"; the result variant shows the gears made + the pearl refund, tap anywhere closes.
## The result: EffectConfetti.create(0.1, 7000, true) runs on show (EndlessBossQuickEvolveResultPopup._initConfetti).
class_name EndlessBossQuickEvolvePopup
extends PopupBehavior

const GEAR_SCALE := 0.95
const CELL := Vector2(122, 125) * GEAR_SCALE

var _isResult := false
var _network: EndlessBossNetworkHandler = null
var _inventory: EndlessBossInventoryData = null
var _gearsData: Array = []
var _grid: EndlessBossUi.Grid = null
var _gridViewRefundRewards: GridView = null
var _hint: ItemHintDelegate = null


static func showPopup(parent: Node) -> EndlessBossQuickEvolvePopup:
	var p := _make(false)
	GameUtils.initPressableWidget(p.ui("_imgBtnQuickMerge"), p._onBtnQuickMergePressed)
	PopupManager.showLayer(p, "EndlessBossQuickEvolvePopup", parent)
	p._initGrid.call_deferred()
	return p


## EndlessBossQuickEvolveResultPopup.showPopup
static func showResultPopup(parent: Node, gearsData: Array, normalRewards: Array) -> EndlessBossQuickEvolvePopup:
	var p := _make(true)
	p._gridViewRefundRewards = GridView.create(6)
	p._gridViewRefundRewards.setMargin(25)
	(p.ui("_layoutRefundRewards") as Control).add_child(p._gridViewRefundRewards)
	ActionUtils.fadeIdle(p.ui("_txtTapAnywhere"))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.gui_input.connect(p._onTapRelease.bind(p._onBtnCloseClicked))
	var confetti := EffectConfetti.create(0.1, 7000, true)
	p.add_child(confetti)
	PopupManager.showLayer(p, "EndlessBossQuickEvolveResultPopup", parent)
	confetti.run()
	p._gearsData = gearsData
	p._setRefund(normalRewards)
	p._initGrid.call_deferred()
	return p


static func _make(isResult: bool) -> EndlessBossQuickEvolvePopup:
	var p := EndlessBossQuickEvolvePopup.new()
	p._isResult = isResult
	p.syncAllChild(Ccs.EndlessBossQuickEvolveResultPopup if isResult else Ccs.EndlessBossQuickEvolvePopup)
	p._initPopup(0)
	var mgr := EndlessBossManager.getInstance()
	p._network = mgr.getNetwork()
	p._inventory = mgr.getData().getInventory()
	p._hint = ItemHintDelegate.new(p)
	return p


func _initGrid() -> void:
	var createCell := func():
		# a holder of the cell size: the gear item scaled around its anchor (centre), Cocos
		# (width * scale / 2, height * scale / 2) puts that anchor at the cell centre (at the cell's top-left the
		# 0.95 scale left it 3 px right / down)
		var holder := Control.new()
		holder.size = CELL
		holder.custom_minimum_size = CELL
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		var item := EndlessBossGearItem.create()
		item.setPressedCallback(_onGearItemPressed)
		item.scale = Vector2.ONE * GEAR_SCALE
		item.position = CELL * 0.5 - item.pivot_offset
		holder.add_child(item)
		holder.set_meta(&"item", item)
		return holder
	var updateCell := func(holder, idx):
		var d = _gearsData[idx]
		holder.get_meta(&"item").setData(d.getType(), d)
	_grid = EndlessBossUi.Grid.new(ui("_tableViewGears"), CELL, createCell, updateCell)
	_grid.setMaxColumn(4)
	if not _isResult:
		reloadData()
	else:
		_grid.reloadData(_gearsData.size())


func _onBtnQuickMergePressed() -> void:
	_network.sendGearQuickEvolve()
	_onBtnCloseClicked()


## the item hint 30 px above the gear
func _onGearItemPressed(item: EndlessBossGearItem) -> void:
	var data = item.getData()
	if not data:
		return
	var p := get_global_transform().affine_inverse() * (item.get_global_transform() * item.pivot_offset) + Vector2(0, -30)
	_hint.showItemHint(data.getItemID(), 5, p)


func reloadData() -> void:
	_gearsData = _inventory.getQuickEvolvePreviewGears()
	if _grid:
		_grid.reloadData(_gearsData.size())


func _setRefund(normalRewards: Array) -> void:
	var hasReward := not normalRewards.is_empty()
	(ui("_imgHeaderRefund") as Control).visible = hasReward
	(ui("_layoutRefundRewards") as Control).visible = hasReward
	if not hasReward:
		return
	var cells := []
	for r in normalRewards:
		var c := EndlessBossItemReward.create(2)
		c.setData(r)
		cells.append(c)
	EndlessBossUi.setGridCells(_gridViewRefundRewards, cells)
	EndlessBossUi.centerIn.call_deferred(_gridViewRefundRewards, ui("_layoutRefundRewards"))
