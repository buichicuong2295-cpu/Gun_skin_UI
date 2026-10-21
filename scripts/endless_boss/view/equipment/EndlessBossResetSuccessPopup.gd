## EndlessBossResetSuccessPopup — ported from src/game/endless-boss/view/equipment/EndlessBossResetSuccessPopup.js
## The gear back at level 1 + the pearl received; closing collects the pearl (hide callback).
class_name EndlessBossResetSuccessPopup
extends PopupBehavior

var _gridViewRewards: GridView = null


static func showPopup(parent: Node, data: EndlessBossGearData, pearlReceived: float, callback: Callable) -> EndlessBossResetSuccessPopup:
	var p := EndlessBossResetSuccessPopup.new()
	p.syncAllChild(Ccs.EndlessBossResetSuccessPopup)
	p._initPopup(0)
	p._gridViewRewards = GridView.create(6)
	p._gridViewRewards.setMargin(25)
	(p.ui("_layoutRewards") as Control).add_child(p._gridViewRewards)
	ActionUtils.fadeIdle(p.ui("_txtTapAnywhere"))
	PopupManager.showLayer(p, "EndlessBossResetSuccessPopup", parent)
	p.setData(data, pearlReceived)
	p.setHideCallback(callback)
	return p


func setData(data: EndlessBossGearData, pearlReceived: float) -> void:
	var cells := []
	var cell := EndlessBossItemReward.create(2)
	cell.setGearData(data)
	cells.append(cell)
	cell = EndlessBossItemReward.create(2)
	cell.setData(ItemGiftData.create(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, pearlReceived))
	cells.append(cell)
	EndlessBossUi.setGridCells(_gridViewRewards, cells)
	EndlessBossUi.centerIn.call_deferred(_gridViewRewards, ui("_layoutRewards"))
