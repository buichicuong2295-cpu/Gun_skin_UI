## EndlessBossShopPack — ported from src/game/endless-boss/view/shop/EndlessBossShopPack.js
## A shop cell: gear (type + rarity), chest, or item (name, icon, boss mode stats of a skin); amount, flame cost,
## "left today", locked (grey + "need scenario N") until unlocked / while no buy is left, new red dot.
## TODO(GĐ6): AnimationUtils.lightSweep shader on the highlighted pack (a white flash stands in)
class_name EndlessBossShopPack
extends BaseNode

var _inventory: EndlessBossInventoryData = null
var _payment: EndlessBossPaymentData = null
var _data: EndlessBossShopData.ShopPack = null
var _buyPressedCallback: Callable = Callable()
var _isLocked := false
var _gearItem: EndlessBossGearItem = null
var _chestItem: EndlessBossGearChestNew = null
var _gridViewEndlessBossStats: GridView = null


static func create() -> EndlessBossShopPack:
	var p := EndlessBossShopPack.new()
	p.syncAllChild(Ccs.EndlessBossShopPack)
	EndlessBossUi.preferOwnNodes(p)
	var mgr := EndlessBossManager.getInstance()
	p._inventory = mgr.getData().getInventory()
	p._payment = mgr.getData().getPayment()
	EndlessBossUi.setContainer(p, p.ui("_root"))
	UIUtils.setPositionByPercent(p.ui("_nodeRequire"), 0.5, 0.5)  # alignCenter
	p._gearItem = EndlessBossGearItem.adoptFrom(p.ui("_gearItem"))
	p._chestItem = EndlessBossGearChestNew.adoptFrom(p.ui("_chestItem"))
	GameUtils.initPressableWidget(p.ui("_root"), p._onBuyPressed)
	return p


func setData(data: EndlessBossShopData.ShopPack) -> void:
	_data = data
	setItem(data.getItemData())
	setCost(data.getFlameCost())
	_updateIsLocked()
	setRemainBuy(data.getRemainBuyCount(), data.getLimitPerDay())
	setRequiredScenario(data.getUnlockAfterScenario())
	(ui("_imgRedDot") as Control).visible = data.isNewUnlock()


func setItem(itemData: ItemGiftData) -> void:
	var itemID := itemData.getID()
	var stats: Control = ui("_layoutEndlessBossStats")
	if EndlessBossUtils.isGearID(itemID):
		stats.visible = false
		var c = EndlessBossUtils.getGearAndRarityConfig(itemID)
		(ui("_imgItem") as Control).visible = false
		_gearItem.visible = true
		_chestItem.visible = false
		(ui("_txtType") as Label).text = Localization.text(c.gearConfig.txtName)
		(ui("_txtRarity") as Label).text = "(" + Localization.text(c.rarityConfig.txtName) + ")"
		_showNameLines(true)
		var gearData := _inventory.getShopGear(itemID)
		if gearData:
			_gearItem.setData(gearData.getType(), gearData)
	elif _payment.isChestItemID(itemID):
		stats.visible = false
		(ui("_imgItem") as Control).visible = false
		_gearItem.visible = false
		_chestItem.visible = true
		_chestItem.setItemID(itemID)
		_showNameLines(false)
		(ui("_txtName") as Label).text = EndlessBossUtils.getChestName(itemID)
	else:
		stats.visible = true
		if not _gridViewEndlessBossStats:
			_gridViewEndlessBossStats = GridView.create(1)
			_gridViewEndlessBossStats.setMargin(5)
			stats.add_child(_gridViewEndlessBossStats)
		(ui("_imgItem") as Control).visible = true
		_gearItem.visible = false
		_chestItem.visible = false
		var itemConfig := ItemsManager.getInstance().getItemConfig(itemID)
		if itemConfig:
			(ui("_txtName") as Label).text = itemConfig.getName()
			_showNameLines(false)
			Utility.reloadImageTexture(ui("_imgItem"), itemConfig.getIcon())
			EventUiUtils.fitMin(ui("_imgItem"), 100, 100)
			var skinStat = _inventory.getSkinStatByItemID(itemID)
			if skinStat:
				var cells := []
				for buff in skinStat.buffs:
					var cell := EndlessBossStatItem.create(5)
					cell.setData(EndlessBossConfig.EBStat.getConfig(buff.type), float(buff.value), 0, true)
					cell.setImgBgr("endless-boss-skin/frame_stat_xanhduong.png")
					cells.append(cell)
				EndlessBossUi.setGridCells(_gridViewEndlessBossStats, cells)
				_alignStatsTop.call_deferred()
			else:
				_gridViewEndlessBossStats.clear()
	(ui("_txtAmount") as Label).text = GameUtils.formatTextAmountItem(itemID, itemData.getAmount())


## anchor (0.5, 1) at (0.5, 1) of the stats layout
func _alignStatsTop() -> void:
	var host: Control = ui("_layoutEndlessBossStats")
	_gridViewEndlessBossStats.position = Vector2((host.size.x - _gridViewEndlessBossStats.size.x) * 0.5, 0)


func _showNameLines(isGear: bool) -> void:
	(ui("_txtType") as Control).visible = isGear
	(ui("_txtRarity") as Control).visible = isGear
	(ui("_txtName") as Control).visible = not isGear


func setCost(cost: float) -> void:
	var txt: Label = ui("_txtCost")
	txt.text = MeowUtils.formatNumber(cost, 13)
	txt.size = txt.get_combined_minimum_size()
	_alignCost.call_deferred()


## the anchored root has its size once in the tree
func _alignCost() -> void:
	EndlessBossUi.alignCenterNodes([ui("_txtCost"), ui("_imgCostIcon")], 5)


## grey (cascade) while locked
func _updateIsLocked() -> void:
	_isLocked = not _data.isUnlockByScenario() or _data.getRemainBuyCount() <= 0
	(ui("_root") as CanvasItem).modulate = Color("#7B7B7B") if _isLocked else Color.WHITE


func setRemainBuy(remain: int, limit: int) -> void:
	var txt: Label = ui("_txtRemainBuy")
	if limit >= 9007199254740991:
		txt.visible = false
		return
	txt.text = Localization.text("txt_remain_buy").replace("{amount}", MeowUtils.formatNumber(remain, 13) + "/" + MeowUtils.formatNumber(limit, 13))
	txt.visible = true


func setRequiredScenario(requiredScenario: int) -> void:
	var node: Control = ui("_nodeRequire")
	if _isLocked and not _data.isUnlockByScenario():
		node.visible = true
		(ui("_txtRequire") as Label).text = Localization.text("txt_endless_boss_require_scenario").replace("{scenario}", str(requiredScenario))
	else:
		node.visible = false


func setBuyPressedCallback(cb: Callable) -> void: _buyPressedCallback = cb


func _onBuyPressed() -> void:
	if _isLocked:
		return
	_data.updateCacheFinishedScenario()
	(ui("_imgRedDot") as Control).visible = false
	if _buyPressedCallback.is_valid():
		_buyPressedCallback.call(self)


func getData() -> EndlessBossShopData.ShopPack: return _data


func animLightSweep() -> void:
	var bg: CanvasItem = ui("_imgBg")
	var t := bg.create_tween()
	t.tween_property(bg, "modulate", Color(1.6, 1.6, 1.6), 0.25)
	t.tween_property(bg, "modulate", Color.WHITE, 0.5)
