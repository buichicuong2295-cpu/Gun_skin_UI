## EndlessBossResetPopup — ported from src/game/endless-boss/view/equipment/EndlessBossResetPopup.js
## Reset a gear to level 1: the gear, what comes back (the gear at level 1 + the pearl).
class_name EndlessBossResetPopup
extends PopupBehavior

var _network: EndlessBossNetworkHandler = null
var _inventory: EndlessBossInventoryData = null
var _data: EndlessBossGearData = null
var _gridViewRewards: GridView = null
var _gearItem: EndlessBossGearItem = null


static func showPopup(parent: Node, data: EndlessBossGearData) -> EndlessBossResetPopup:
	var p := EndlessBossResetPopup.new()
	p.syncAllChild(Ccs.EndlessBossResetPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup(0)
	var mgr := EndlessBossManager.getInstance()
	p._network = mgr.getNetwork()
	p._inventory = mgr.getData().getInventory()
	p._gearItem = EndlessBossGearItem.adoptFrom(p.ui("_gearItem"))
	p._gridViewRewards = GridView.create(6)
	p._gridViewRewards.setMargin(25)
	(p.ui("_layoutRewards") as Control).add_child(p._gridViewRewards)
	GameUtils.initPressableWidget(p.ui("_imgBtnReset"), p._onBtnResetPressed)
	PopupManager.showLayer(p, "EndlessBossResetPopup", parent)
	p.setData(data)
	return p


func setData(data: EndlessBossGearData) -> void:
	_data = data
	_gearItem.setData(data.getType(), data)
	var cells := []
	var cell := EndlessBossItemReward.create(2)
	cell.setGearData(_inventory.getTempResetGear(data))
	cell.scale = Vector2.ONE * 0.62
	cells.append(cell)
	cell = EndlessBossItemReward.create(2)
	cell.setData(ItemGiftData.create(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, data.getResetReceivePearl()))
	cell.scale = Vector2.ONE * 0.62
	cells.append(cell)
	EndlessBossUi.setGridCells(_gridViewRewards, cells)
	EndlessBossUi.centerIn.call_deferred(_gridViewRewards, ui("_layoutRewards"))


func _onBtnResetPressed() -> void:
	(ui("_imgBtnReset") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_network.sendGearReset(_data.getID())
	_onBtnCloseClicked()
