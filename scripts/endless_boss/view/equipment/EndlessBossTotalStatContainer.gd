## EndlessBossTotalStatContainer — ported from src/game/endless-boss/view/equipment/EndlessBossTotalStatContainer.js
## The stats panel of the equipment tab: a 4-column grid of stat values and the total power.
class_name EndlessBossTotalStatContainer
extends BaseNode

var _inventory: EndlessBossInventoryData = null
var _gridViewStatItems: GridView = null
var _powerItem: EndlessBossPowerItem = null


static func adoptFrom(placeholder: Control) -> EndlessBossTotalStatContainer:
	var c := EndlessBossTotalStatContainer.new()
	EventUiUtils.adopt(c, placeholder)
	EndlessBossUi.preferOwnNodes(c)
	c._initContainer()
	return c


func _initContainer() -> void:
	_inventory = EndlessBossManager.getInstance().getData().getInventory()
	_powerItem = EndlessBossPowerItem.adoptFrom(ui("_powerItem"), 2)
	_gridViewStatItems = GridView.create(4)
	_gridViewStatItems.setMargin(7)
	(ui("_layoutStatItems") as Control).add_child(_gridViewStatItems)
	_placePowerItem.call_deferred()
	(ui("_imgPowerGlow") as Control).visible = false


## right of the title (its percent position is only real in the tree)
func _placePowerItem() -> void:
	if not is_inside_tree():
		await ready
	var title: Label = ui("_txtPowerTitle")
	var w: float = title.size.x
	EventUiUtils.setX(_powerItem, UIUtils.getCocosX(title) + w * (1 - title.pivot_offset.x / w if w > 0 else 1) + 55)


func reloadStats() -> void:
	var stats := _inventory.getStats()
	var cells := []
	for config in EndlessBossConfig.EBStat.getConfigs():
		var cell := EndlessBossStatItem.create(4)
		cell.setData(config, float(stats.get(config.type, 0)))
		cells.append(cell)
	EndlessBossUi.setGridCells(_gridViewStatItems, cells)
	_centerGrid.call_deferred()


func _centerGrid() -> void:
	var host: Control = ui("_layoutStatItems")
	_gridViewStatItems.position = (host.size - _gridViewStatItems.size) * 0.5


func reloadPower(useAnim: bool, delayAnim: float = 0) -> void:
	_powerItem.updatePower(useAnim, delayAnim)
