## EndlessBossGearPopup — ported from src/game/endless-boss/view/equipment/EndlessBossGearPopup.js
## A gear: type / rarity headers, level, stats (value > next), description, equip / unequip, upgrade / max upgrade
## (with the pearl cost; when pearl is short the server may reset other gears of the type to pay: preview + confirm),
## reset. Closing is blocked while a request is on its way.
class_name EndlessBossGearPopup
extends PopupBehavior

var _network: EndlessBossNetworkHandler = null
var _inventory: EndlessBossInventoryData = null
var _gridViewStats: GridView = null
var _popupReset = null
var _data: EndlessBossGearData = null
## endless_boss.ResponseGearUpgradeWithResetPreview
var _cachedUpgradePreview = null
var _gearItem: EndlessBossGearItem = null


static func showPopup(parent: Node, data: EndlessBossGearData) -> EndlessBossGearPopup:
	var p := EndlessBossGearPopup.new()
	p.syncAllChild(Ccs.EndlessBossGearPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup(0)
	p._closeEnabled2 = true
	var mgr := EndlessBossManager.getInstance()
	p._network = mgr.getNetwork()
	p._inventory = mgr.getData().getInventory()
	p._gearItem = EndlessBossGearItem.adoptFrom(p.ui("_gearItem"))
	p._gearItem.setUseEquippedState(true)
	p._gearItem.setUseUpgradeState(true)
	p._gridViewStats = GridView.create(1)
	p._gridViewStats.setMargin(0)
	(p.ui("_layoutStats") as Control).add_child(p._gridViewStats)
	GameUtils.initPressableWidget(p.ui("_imgBtnEquip"), p._onBtnEquipPressed, false)
	GameUtils.initPressableWidget(p.ui("_imgBtnUpgrade"), p._onBtnUpgradePressed, false)
	GameUtils.initPressableWidget(p.ui("_imgBtnMaxUpgrade"), p._onBtnMaxUpgradePressed, false)
	GameUtils.initPressableWidget(p.ui("_imgBtnReset"), p._onBtnResetPressed)
	for n in ["_imgUpgradeTooltip", "_imgUpgradeTooltipBig", "_imgMaxUpgradeTooltip"]:
		(p.ui(n) as Control).visible = false
	PopupManager.showLayer(p, "EndlessBossGearPopup", parent)
	p.setData(data)
	return p


var _closeEnabled2 := true


func _onBtnCloseClicked() -> void:
	if not _closeEnabled2:
		return
	super()


func getID() -> int: return _data.getID()
func getType() -> int: return _data.getType()


func setData(data: EndlessBossGearData) -> void:
	if not data:
		return
	var isNewGear := _data == null or _data.getID() != data.getID()
	_data = data
	if isNewGear:
		_cachedUpgradePreview = null
	var type := data.getType()
	var config = EndlessBossConfig.EBGear.getConfig(type)
	var rarity := data.getRarityType()
	var rarityConfig = EndlessBossConfig.EBRarity.getConfig(rarity)
	if config == null or rarityConfig == null:
		return
	_gearItem.setData(type, data)
	UIUtils.loadTexture(ui("_imgHeaderType"), _getImgName("header_type", rarity))
	UIUtils.loadTexture(ui("_imgHeaderRarity"), _getImgName("header_rarity", rarity))
	var txtType: Label = ui("_txtType")
	txtType.text = Localization.text(config.txtName)
	Utility.setOutline(txtType, Color(rarityConfig.colorTxtType), 2)
	EndlessBossUi.setShadow(txtType, Color(rarityConfig.colorTxtType), Vector2(0, -2))
	var txtRarity: Label = ui("_txtRarity")
	txtRarity.text = Localization.text(rarityConfig.txtName)
	Utility.setTextColor(txtRarity, Color(rarityConfig.colorTxtRarity))
	var strLevel := "<color=#FFFFFF><stroke = 1;#000000><shadow = 0;-1;#000000>" + Localization.text("txt_level") \
		+ ": {level}</shadow></stroke></color><color=#145D1D>/{maxLevel}</color>"
	strLevel = strLevel.replace("{level}", MeowUtils.formatNumber(data.getLevel(), 13)) \
		.replace("{maxLevel}", MeowUtils.formatNumber(data.getMaxLevel(), 13))
	EndlessBossUi._setText(ui("_txtLevel"), HtmlText.richTextStrToHtmlStr(strLevel))
	# stats
	var cells := []
	var strDesc := Localization.text("txt_stat_desc")
	var stats := data.getBuffs()
	var nextStats := data.getNextBuffs()
	for idx in stats.size():
		var stat = stats[idx]
		var nextValue := 0.0
		if not data.isMaxLevel():
			for ns in nextStats:
				if ns.type == stat.type:
					nextValue = float(ns.value)
					break
		var statConfig = EndlessBossConfig.EBStat.getConfig(stat.type)
		var cell := EndlessBossStatItem.create(2)
		cell.setData(statConfig, float(stat.value), nextValue, true)
		cells.append(cell)
		if statConfig != null:
			strDesc = strDesc.replace("{stat%d}" % (idx + 1),
				" " + EndlessBossUtils.richImage(statConfig.img, 0.7) + Localization.text("txt_" + statConfig.name))
	EndlessBossUi.setGridCells(_gridViewStats, cells)
	_centerStats.call_deferred()
	EndlessBossUi._setText(ui("_txtDesc"), HtmlText.richTextStrToHtmlStr(strDesc))
	_updateEquippedState()
	_updateUpgradeState()
	_updateResetState()
	_prefetchUpgradePreview()


func _centerStats() -> void:
	var host: Control = ui("_layoutStats")
	_gridViewStats.position = (host.size - _gridViewStats.size) * 0.5


## pearl short but the resets would pay: ask the preview now (exact reset gain on the cost line, no round trip later)
func _prefetchUpgradePreview() -> void:
	if _cachedUpgradePreview or _data.canUpgrade() or not _data.canUpgradeWithReset():
		return
	var gearID := getID()
	_network.sendGearUpgradeWithResetPreview(gearID, false, func(preview):
		if not is_instance_valid(self) or not preview or not _data or _data.getID() != gearID:
			return
		_cachedUpgradePreview = preview
		_updateUpgradeState())


func _getImgName(subName: String, rarity: int) -> String:
	return "endless-boss-equip/stat/gear_%s_%d.png" % [subName, rarity]


func _onBtnEquipPressed() -> void:
	_closeEnabled2 = false
	if not _data.isSelected():
		_network.sendGearSelect(getID())
	else:
		_network.sendGearDeselect(getType())


func _updateEquippedState() -> void:
	(ui("_txtEquip") as Label).text = Localization.text("txt_unequip" if _data.isSelected() else "txt_equip")
	_gearItem.updateEquippedState()


func _updateUpgradeState() -> void:
	var popupW: float = (ui("_imgPopup") as Control).size.x
	var btnEquip: Control = ui("_imgBtnEquip")
	if _data.isMaxLevel():
		(ui("_imgBtnUpgrade") as Control).visible = false
		(ui("_imgBtnMaxUpgrade") as Control).visible = false
		EventUiUtils.setX(btnEquip, popupW * 0.5)
		EndlessBossUi._setText(ui("_txtCost"), HtmlText.richTextStrToHtmlStr(
			"<color=#FFFF00>" + Localization.text("txt_equipment_lv_max") + "</color>"))
		return
	(ui("_imgBtnUpgrade") as Control).visible = true
	(ui("_imgBtnMaxUpgrade") as Control).visible = true
	EventUiUtils.setX(btnEquip, popupW * 0.19)
	var canUpgrade := _data.canUpgrade()
	var canWithReset := _data.canUpgradeWithReset()
	var strCost := EndlessBossUtils.richImage(EndlessBossUtils.getPearlImgPath(), 0.3) \
		+ "<stroke = 1;#000000><shadow = 0;-1;#000000><color=@color1@> {pearlText}</color><color=#FFFFFF>/{pearlCost}</color></shadow></stroke>"
	var pearlText: String
	if canWithReset and not canUpgrade and _cachedUpgradePreview:
		pearlText = Localization.text("txt_endless_boss_upgrade_reset_cost") \
			.replace("{currentPearl}", MeowUtils.formatNumber(_inventory.getPearl(), 13)) \
			.replace("{resetSum}", MeowUtils.formatNumber(float(_cachedUpgradePreview.pearlReceived), 13))
	else:
		pearlText = MeowUtils.formatNumber(_inventory.getPearl(), 13)
	strCost = strCost.replace("{pearlText}", pearlText).replace("{pearlCost}", MeowUtils.formatNumber(_data.getUpgradeCostPearl(), 13))
	var imgUpgrade: String
	var imgUpgradeMax: String
	if canUpgrade or canWithReset:
		strCost = strCost.replace("@color1@", "#70F345")
		imgUpgrade = "endless-boss-equip/stat/btn_green.png"
		imgUpgradeMax = "endless-boss-equip/stat/btn_yellow.png"
	else:
		strCost = strCost.replace("@color1@", "#FF472F")
		imgUpgrade = "endless-boss-equip/stat/btn_black.png"
		imgUpgradeMax = "endless-boss-equip/stat/btn_black.png"
	EndlessBossUi._setText(ui("_txtCost"), HtmlText.richTextStrToHtmlStr(strCost))
	UIUtils.loadTexture(ui("_imgBtnUpgrade"), imgUpgrade)
	UIUtils.loadTexture(ui("_imgBtnMaxUpgrade"), imgUpgradeMax)


func _updateResetState() -> void:
	(ui("_imgBtnReset") as Control).visible = _data.getLevel() > 1


func _onBtnUpgradePressed() -> void:
	if _data.canUpgrade():
		_closeEnabled2 = false
		_network.sendGearUpgrade(getID())
		return
	if _data.canUpgradeWithReset():
		if _cachedUpgradePreview:
			_showUpgradeWithResetConfirm(_cachedUpgradePreview)
		else:
			_requestUpgradeWithResetPreview(false)
		return
	(ui("_imgMaxUpgradeTooltip") as Control).visible = false
	EndlessBossUi.showThenHideTooltip(ui("_imgUpgradeTooltip"))
	Sound.playSoundEffect(SoundEffects.button_click)


func _onBtnMaxUpgradePressed() -> void:
	if _data.canUpgrade():
		_closeEnabled2 = false
		_network.sendGearMaxUpgrade(getID())
		return
	if _data.canUpgradeWithReset():
		_requestUpgradeWithResetPreview(true)
		return
	(ui("_imgUpgradeTooltip") as Control).visible = false
	EndlessBossUi.showThenHideTooltip(ui("_imgMaxUpgradeTooltip"))
	Sound.playSoundEffect(SoundEffects.button_click)


## the server picks the gears to reset; null = not enough even then (the tooltip)
func _requestUpgradeWithResetPreview(isMax: bool) -> void:
	_closeEnabled2 = false
	_network.sendGearUpgradeWithResetPreview(getID(), isMax, func(preview):
		_closeEnabled2 = true
		if not is_instance_valid(self):
			return
		if not preview:
			var tooltip: Control = ui("_imgMaxUpgradeTooltip") if isMax else ui("_imgUpgradeTooltip")
			var other: Control = ui("_imgUpgradeTooltip") if isMax else ui("_imgMaxUpgradeTooltip")
			other.visible = false
			EndlessBossUi.showThenHideTooltip(tooltip)
			Sound.playSoundEffect(SoundEffects.button_click)
			return
		_showUpgradeWithResetConfirm(preview))


func _showUpgradeWithResetConfirm(preview) -> void:
	var pearlWithIcon := MeowUtils.formatNumber(float(preview.pearlReceived), 13) \
		+ EndlessBossUtils.richImage(EndlessBossUtils.getPearlImgPath(), 0.3)
	var message := Localization.text("txt_endless_boss_upgrade_reset_confirm") \
		.replace("{count}", str(preview.resetGearIDs.size())).replace("{pearl}", pearlWithIcon)
	EndlessBossConfirmPopup.showPopupConfirmHtml(self, func():
		_closeEnabled2 = false
		_network.sendGearUpgradeWithReset(getID(), preview.isMax), Callable(), message)


func _onBtnResetPressed() -> void:
	if not is_instance_valid(_popupReset):
		_popupReset = EndlessBossResetPopup.showPopup(self, _data)
		_popupReset.setHideCallback(func(): _popupReset = null)


func onGearSelectResponse(response) -> void:
	if int(response.gearID) != getID():
		return
	_closeEnabled2 = true
	_updateEquippedState()
	Sound.playSoundEffect(SoundEffects.endless_boss_gear_on)


func onGearDeselectResponse(response) -> void:
	if int(response.type) != getType():
		return
	_closeEnabled2 = true
	_updateEquippedState()
	Sound.playSoundEffect(SoundEffects.endless_boss_gear_off)


func onGearChangeLevel(protoGear, isUpgrade: bool) -> void:
	if not protoGear or int(protoGear.id) != getID():
		return
	_closeEnabled2 = true
	setData(_data)
	if isUpgrade:
		Sound.playSoundEffect(SoundEffects.endless_boss_gear_upgrade)


func setCloseEnabled(v: bool) -> void:
	_closeEnabled2 = v
