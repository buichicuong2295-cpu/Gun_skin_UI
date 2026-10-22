## EndlessBossTotalStatPopup — ported from src/game/endless-boss/view/equipment/EndlessBossTotalStatPopup.js
## Every stat with its parts (expandable rows in a ScrollList), expand / collapse all, the total power.
class_name EndlessBossTotalStatPopup
extends PopupBehavior

const MARGIN_CELL := 5.0

var _inventory: EndlessBossInventoryData = null
var _listStatItemCells: Array = []
var _list: ScrollList = null
var _powerItem: EndlessBossPowerItem = null


static func showPopup(parent: Node) -> EndlessBossTotalStatPopup:
	var p := EndlessBossTotalStatPopup.new()
	p.syncAllChild(Ccs.EndlessBossTotalStatPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup(0)
	p._inventory = EndlessBossManager.getInstance().getData().getInventory()
	p._powerItem = EndlessBossPowerItem.adoptFrom(p.ui("_powerItem"), 1)
	GameUtils.initPressableWidget(p.ui("_btnDropdown"), p.toggleExpandAll)
	PopupManager.showLayer(p, "EndlessBossTotalStatPopup", parent)
	p._setupList.call_deferred()
	return p


## the converted ScrollContainer keeps its node; the rows go into a ScrollList inside it
func _setupList() -> void:
	var sv: ScrollContainer = ui("_scrollViewStat")
	# (not SCROLL_MODE_DISABLED: that makes the container as tall as its content, 53 px past the panel's bottom)
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui("_layoutStatItems") as Control).visible = false
	_list = ScrollList.new()
	_list.separation = MARGIN_CELL
	_list.item_align = ScrollList.ItemAlign.CENTER
	_list.size = sv.size
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.get_parent().add_child(_list)
	_list.position = sv.position
	updateData()


func updateData() -> void:
	var stats := _inventory.getStats()
	var gearBuffs := _inventory.getGearBuffs()
	var skinBuffs := _inventory.getSkinBuffs()
	var rebornBuff := EndlessBossUtils.getRebornEndlessBossAttackBuff()
	_listStatItemCells = []
	for config in EndlessBossConfig.EBStat.getConfigs():
		var t: int = config.type
		var cell := EndlessBossTotalStatItem.create()
		cell.setData(config, {
			total = float(stats.get(t, 0)), gear = float(gearBuffs.get(t, 0)), skin = float(skinBuffs.get(t, 0)),
			reborn = rebornBuff * 0.01 if t == ProtoEnum.endless_boss.BuffType.BuffPercentAttack else 0.0,
		})
		cell.setPopup(self)
		_list.add_item(cell)
		_listStatItemCells.append(cell)
	if not _listStatItemCells.is_empty():
		_listStatItemCells[0].toggleExpand()
	_list.scroll_to_top()
	_powerItem.updatePower(false)


func updateLayout(item = null) -> void:
	if _list:
		_list._relayout()
	if item and item.isExpanded():
		scrollShowFull(item)
	UIUtils.loadTexture(ui("_imgDropdown"),
		"endless-boss-equip/stat/icon_up.png" if isAllCellsExpanded() else "endless-boss-equip/stat/icon_drop.png")


func toggleExpandAll() -> void:
	if isAllCellsExpanded():
		for c in _listStatItemCells:
			c.collapse()
	else:
		for c in _listStatItemCells:
			c.expand()
	updateLayout()


func isAllCellsExpanded() -> bool:
	return _listStatItemCells.all(func(c): return c.isExpanded())


## the expanded row fully in view
func scrollShowFull(item: Control) -> void:
	var top := item.position.y
	var bottom := top + item.size.y
	var off: float = _list._scroll_offset
	if top < off or bottom > off + _list.size.y:
		_list.scroll_to(clampf(bottom - _list.size.y, 0, _list._max_scroll), 0.2)
