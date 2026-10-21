## EndlessBossLayer — ported from src/game/endless-boss/view/main/EndlessBossLayer.js (+ EndlessBossScene)
## The boss mode screen (SCREEN_ID.ENDLESS_BOSS): top HUD (energy bar / timer, pearl, flame, tooltips, info icon),
## the bottom tabs (shop, equipment, home, skin, ranking) with their layouts created on first use, currency
## animations, collect effects after a play, the server responses forwarded to the tabs.
## TODO(GĐ6): cheat touches on the tooltips (ENDLESSBOSSADDITEM)
class_name EndlessBossLayer
extends BaseNode

## EndlessBossLayer.TABS (layoutCls -> the tab script)
const TABS := [
	{name = "txt_shop", img = "endless-boss-lobby/icon_shop.png", layoutCls = "shop", serverLogName = "Shop",
		script = "res://scripts/endless_boss/view/shop/EndlessBossShopTab.gd"},
	{name = "txt_equipment", img = "endless-boss-lobby/icon_equip.png", layoutCls = "equipment", serverLogName = "Equipment",
		script = "res://scripts/endless_boss/view/equipment/EndlessBossEquipmentTab.gd"},
	{name = "txt_play_now", img = "endless-boss-lobby/icon_home.png", layoutCls = "home", serverLogName = "Home",
		script = "res://scripts/endless_boss/view/home/EndlessBossHomeTab.gd"},
	{name = "txt_skin", img = "endless-boss-lobby/icon_skin.png", layoutCls = "skin", serverLogName = "Skin",
		script = "res://scripts/endless_boss/view/skin/EndlessBossSkinTab.gd"},
	{name = "txt_ranking", img = "endless-boss-lobby/icon_ranking.png", layoutCls = "ranking", serverLogName = "Ranking",
		script = "res://scripts/endless_boss/view/ranking/EndlessBossRankingPopup.gd"},
]
const ENERGY_BAR_TIME := 0.15
const COLOR_UP := Color("#70F345")

var _manager: EndlessBossManager = null
var _network: EndlessBossNetworkHandler = null
var _data: EndlessBossData = null
var _inventory: EndlessBossInventoryData = null
var _shop: EndlessBossShopData = null
## EndlessBossTabButton (shop, equipment, home, skin, ranking)
var _btnTabs: Array = []
var _btnTabShop: EndlessBossTabButton = null
var _btnTabEquipment: EndlessBossTabButton = null
var _btnTabHome: EndlessBossTabButton = null
var _btnTabSkin: EndlessBossTabButton = null
var _btnTabRanking: EndlessBossTabButton = null
## tab id -> the tab layout
var _layoutTabs := {}
var _energyTimer: EndlessBossEnergyTimer = null
var _btnExit: EndlessBossExitButton = null
var _buyEnergyPopup = null
var _rankingPopup = null
var _infoCallback: Callable = Callable()
var _tooltips: Array = []
var _pearl := 0.0
var _flame := 0.0
var _energyTween: Tween = null


static func getTabID(layoutCls: String) -> int:
	for i in TABS.size():
		if TABS[i].layoutCls == layoutCls:
			return i + 1
	return 0


static func getConfig(layoutCls: String):
	for c in TABS:
		if c.layoutCls == layoutCls:
			return c
	return null


func _init() -> void:
	super()
	syncAllChild(Ccs.EndlessBossLayer)
	EndlessBossUi.preferOwnNodes(self)
	_manager = EndlessBossManager.getInstance()
	_network = _manager.getNetwork()
	_data = _manager.getData()
	_inventory = _data.getInventory()
	_shop = _data.getShop()
	_btnTabShop = EndlessBossTabButton.adoptFrom(ui("_btnTabShop"))
	_btnTabEquipment = EndlessBossTabButton.adoptFrom(ui("_btnTabEquipment"))
	_btnTabHome = EndlessBossTabButton.adoptFrom(ui("_btnTabHome"))
	_btnTabSkin = EndlessBossTabButton.adoptFrom(ui("_btnTabSkin"))
	_btnTabRanking = EndlessBossRankingButton.adoptFrom(ui("_btnTabRanking"))
	_energyTimer = EndlessBossEnergyTimer.adoptFrom(ui("_energyTimer"))
	_btnExit = EndlessBossExitButton.adoptFrom(ui("_btnExit"))
	_initUI()
	_initTabs()
	_initEvents()
	_updateRedDots()


func _initUI() -> void:
	(ui("_progressBarEnergy") as Range).value = 0
	_energyTimer.setExpiredCallback(_updateEnergy)
	updateCurrencies()
	var noTouch: Control = ui("_layoutNoTouching")
	noTouch.z_index = 1000
	noTouch.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _initTabs() -> void:
	_btnTabs = [_btnTabShop, _btnTabEquipment, _btnTabHome, _btnTabSkin, _btnTabRanking]
	for i in _btnTabs.size():
		var config: Dictionary = TABS[i]
		var btn: EndlessBossTabButton = _btnTabs[i]
		btn.setData(EndlessBossTabButton.Data.create(i + 1, Localization.text(config.name), config.img, config.layoutCls))
		btn.setPressCallback(_onBtnTabPressed)
	_onBtnTabPressed(_btnTabHome)


func _initEvents() -> void:
	_tooltips = [_energyTimer, ui("_imgPearlTooltip"), ui("_imgFlameTooltip")]
	for t in _tooltips:
		t.visible = false
	_initTooltipWithImg(ui("_imgEnergy"), _energyTimer)
	_initTooltipWithImg(ui("_imgEnergyClock"), _energyTimer)
	GameUtils.initPressableWidget(ui("_imgEnergyBgr"), showBuyEnergyPopup)
	GameUtils.initPressableWidget(ui("_imgEnergyPlus"), showBuyEnergyPopup)
	_initTooltipWithImg(ui("_imgPearlBgr"), ui("_imgPearlTooltip"))
	_initTooltipWithImg(ui("_imgPearl"), ui("_imgPearlTooltip"))
	_initTooltipWithImg(ui("_imgFlameBgr"), ui("_imgFlameTooltip"))
	_initTooltipWithImg(ui("_imgFlame"), ui("_imgFlameTooltip"))
	GameUtils.initPressableWidget(ui("_imgInfoIcon"), _onInfoIconPressed)


func _initTooltipWithImg(img: Control, tooltip: CanvasItem) -> void:
	GameUtils.initPressableWidget(img, func(): _showTooltip(tooltip))


## one tooltip at a time; any touch elsewhere closes it
func _showTooltip(tooltip: CanvasItem) -> void:
	for t in _tooltips:
		if t != tooltip:
			EndlessBossUi.hideTooltip(t)
	if not tooltip.visible:
		EndlessBossUi.showTooltip(tooltip)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		for t in _tooltips:
			if is_instance_valid(t) and t.visible and not t.get_meta(&"_isShowing", false):
				EndlessBossUi.hideTooltip(t)


func updateCurrencies(useAnim: bool = false, useTemp: bool = false) -> void:
	var finalFlame := _inventory.getFlame()
	var finalPearl: float
	if not useTemp:
		finalPearl = _inventory.getPearl()
	else:
		finalPearl = _inventory.getTempPearl()
		_inventory.setTempPearl(0)
	if not useAnim:
		_setNumber(ui("_txtPearl"), finalPearl)
		_setNumber(ui("_txtFlame"), finalFlame)
	else:
		_updateTxtCurrency(ui("_txtPearl"), _pearl, finalPearl)
		_updateTxtCurrency(ui("_txtFlame"), _flame, finalFlame)
	_pearl = finalPearl
	_flame = finalFlame
	updateEnergy()


static func _setNumber(txt: Label, v: float) -> void:
	txt.text = MeowUtils.formatNumber(v, 13)


func updateCurrencyByItemID(itemID: int) -> void:
	match itemID:
		ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL:
			var finalPearl := _inventory.getPearl()
			_updateTxtCurrency(ui("_txtPearl"), _pearl, finalPearl)
			_pearl = finalPearl
		ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME:
			var finalFlame := _inventory.getFlame()
			_updateTxtCurrency(ui("_txtFlame"), _flame, finalFlame)
			_flame = finalFlame
		ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY:
			updateEnergy()


func updateEnergy() -> void:
	_energyTimer.stopUpdateTime()
	_updateEnergy()


func _updateEnergy() -> void:
	var energyData := _inventory.getEnergyData()
	var energy := energyData.getEnergy()
	var capacity := energyData.getCapacity()
	(ui("_txtEnergy") as Label).text = MeowUtils.formatNumber(energy, 5) + "/" + MeowUtils.formatNumber(capacity, 5)
	var percent := clampf(energy / capacity, 0, 1) if capacity > 0 else 0.0
	var bar: Range = ui("_progressBarEnergy")
	if _energyTween:
		_energyTween.kill()
	_energyTween = bar.create_tween()
	_energyTween.tween_property(bar, "value", percent * bar.max_value, ENERGY_BAR_TIME)
	_energyTimer.updateEnergy(energyData)


## the number runs (green when it goes up) then pulses
func _updateTxtCurrency(txt: Label, fromAmount: float, toAmount: float) -> void:
	_setNumber(txt, fromAmount)
	txt.scale = Vector2.ONE
	Utility.setTextColor(txt, Color.WHITE)
	if fromAmount == toAmount:
		return
	if fromAmount < toAmount:
		Utility.setTextColor(txt, COLOR_UP)
	EndlessBossUi.updateTextAmount(txt, fromAmount, toAmount, 0.5, func():
		txt.pivot_offset = txt.size * 0.5
		var t := txt.create_tween()
		t.tween_property(txt, "scale", Vector2.ONE * 1.2, 0.4)
		t.tween_interval(0.5)
		t.tween_property(txt, "scale", Vector2.ONE, 0.4)
		t.tween_callback(func(): Utility.setTextColor(txt, Color.WHITE)))


func _enter_tree() -> void:
	_playBgm()
	EndlessBossManager.getInstance().setLayer(self)
	if not EndlessBossConfig.EBOrbit.isInitialized():
		EndlessBossConfig.EBOrbit.initFromFile(Res.endless_boss_orbit_bin)
		EndlessBossConfig.EBBody.initFromFile(Res.endless_boss_circle_body)


func _exit_tree() -> void:
	_stopBgm()
	if EndlessBossManager.getInstance().getLayer() == self:
		EndlessBossManager.getInstance().setLayer(null)


func _playBgm() -> void:
	Sound.playMusic(SoundEffects.soundMusic_bgm_endless_boss, true)


func _stopBgm() -> void:
	Sound.stopMusic()


## the tab layouts are created on first selection; leaving the skin tab sends the skins, leaving the shop / the
## equipment marks things seen
func _onBtnTabPressed(sender: EndlessBossTabButton, isGotoDefaultSubTab: bool = true) -> void:
	var data := sender.getData()
	var config = getConfig(data.getLayoutCls())
	var script = load(config.script) if config and ResourceLoader.exists(config.script) else null
	if not script:
		PopupManager.showPopupUnavailable()  # PopupManager.showPopupFeatureComingSoon
		return
	disableInfoIcon()
	for btn in _btnTabs:
		btn.setSelected(btn == sender)
	var id := sender.getID()
	if not _layoutTabs.has(id):
		var layout = script.create()
		_layoutTabs[id] = layout
		layout.setID(id)
		layout.setServerLogName(config.serverLogName)
		layout.setEndlessBossLayer(self)
		layout.setSelected(false)
		(ui("_layoutTab") as Control).add_child(layout)
	var oldTab = null
	var curTab = null
	for tab in _layoutTabs.values():
		if tab.isSelected():
			oldTab = tab
		tab.setSelected(tab.getID() == id)
		if tab.isSelected():
			curTab = tab
	if is_instance_valid(oldTab) and oldTab != curTab:
		if oldTab == getSkinTab():
			_network.sendSkinSelect(_inventory.getSelectedSkinIDs())
		elif oldTab == _getShopTab():
			_shop.updateCacheFinishedScenario()
		elif oldTab == _getEquipmentTab():
			_inventory.updateGearsAsOld()
	if is_instance_valid(curTab) and isGotoDefaultSubTab and curTab == _getShopTab():
		curTab.gotoEquipmentTab()
	updateCurrencies(true)


func showRankingPopup(rankingType: int) -> void:
	var cls = load("res://scripts/endless_boss/view/ranking/EndlessBossRankingPopup.gd")
	if not cls:
		return
	if not is_instance_valid(_rankingPopup):
		_rankingPopup = cls.create()
		_rankingPopup.setEndlessBossLayer(self)
		(ui("_layoutTab") as Control).add_child(_rankingPopup)
	_rankingPopup.visible = true
	_rankingPopup.setRankingType(rankingType)
	_rankingPopup.setSelected(true)
	_rankingPopup.playEffectShow()


func hideRankingPopup() -> void:
	if is_instance_valid(_rankingPopup):
		_rankingPopup.visible = false


func _getLayoutTab(layoutCls: String):
	var t = _layoutTabs.get(getTabID(layoutCls))
	return t if is_instance_valid(t) else null


func _getHomeTab(): return _getLayoutTab("home")
func _getEquipmentTab(): return _getLayoutTab("equipment")
func _getShopTab(): return _getLayoutTab("shop")
func getSkinTab(): return _getLayoutTab("skin")


func getBtnTab(layoutCls: String) -> EndlessBossTabButton:
	for b in _btnTabs:
		if b.getData().getLayoutCls() == layoutCls:
			return b
	return null


func getBtnPlaynow():
	var homeTab = _getHomeTab()
	return homeTab.getBtnPlay() if homeTab else null


## back from a play: reload, collect the rewards, then the new ranking scores, then maybe the "stronger" popup
func onPlayLayerExit() -> void:
	var funcShowStrongerPopup := Callable()
	var homeTab = _getHomeTab()
	if homeTab:
		homeTab.onPlayLayerExit()
		var resultType := _data.getLastPlayResultType()
		_data.setLastPlayResultType(0)
		funcShowStrongerPopup = func():
			get_tree().create_timer(0.5).timeout.connect(func():
				if is_instance_valid(homeTab):
					homeTab.checkShowStrongerPopup(resultType))
	_reloadAll(false)
	var newScores := []
	for r in _data.getAllRankingData():
		if r:
			var newScore: float = r.getScoreUpdate()
			if newScore > 0:
				newScores.append(ItemData.create(r.getScoreID(), newScore))
	var cb := funcShowStrongerPopup if newScores.is_empty() else Callable()
	var delay := animCollectItems([], _inventory.getPlayResultRewards(), null, null, cb)
	_inventory.setPlayResultRewards(null)
	var center := size * 0.5
	for i in newScores.size():
		var last := i == newScores.size() - 1
		effectClaimItem(center, newScores[i].getId(), newScores[i].getAmount(), delay, funcShowStrongerPopup if last else Callable())
		delay += 0.5


func onPaymentLayerExit() -> void:
	_reloadAll(true, false)


func gotoHomeTab() -> void:
	_onBtnTabPressed(_btnTabHome)


func gotoShopEquipmentTab(gearType: int = 0) -> void:
	_onBtnTabPressed(_btnTabShop, false)
	var shop = _getShopTab()
	if shop:
		shop.gotoEquipmentTab(gearType)


func gotoShopSkinTab(skinID: int = 0) -> void:
	_onBtnTabPressed(_btnTabShop, false)
	var shop = _getShopTab()
	if shop:
		shop.gotoSkinTab(skinID)


func gotoEquipmentTab() -> void:
	_onBtnTabPressed(_btnTabEquipment)


func _reloadAll(isUpdateCurrencies: bool, useAnimCurrencies: bool = true) -> void:
	var homeTab = _getHomeTab()
	if homeTab:
		homeTab.reloadAll()
	var equipmentTab = _getEquipmentTab()
	if equipmentTab:
		equipmentTab.reloadAll(true)
	var shopTab = _getShopTab()
	if shopTab and not shopTab.isWaitingBuyResponse():
		shopTab.reloadAll()
	var skinTab = getSkinTab()
	if skinTab:
		skinTab.reloadAll()
	if isUpdateCurrencies:
		updateCurrencies(useAnimCurrencies)
	_updateRedDots()


func _updateRedDots() -> void:
	_btnTabEquipment.setImgUpgradeVisible(_inventory.hasRedDot())
	_btnTabShop.setRedDotVisible(_shop.hasRedDot())


## gears fly to the equipment tab, currencies to the HUD, skins to the skin tab, other items to imgInventory
## returns the total delay
func animCollectItems(gearItems, normalItems, imgInventory = null, imgInventoryParent = null, callback: Callable = Callable()) -> float:
	var delay := 0.0
	delay += animCollectGears(gearItems)
	if not normalItems:
		if callback.is_valid():
			get_tree().create_timer(delay).timeout.connect(callback)
		return delay
	if delay > 0:
		delay += 0.3
	for idx in normalItems.size():
		var item = normalItems[idx]
		var cb := callback if idx == normalItems.size() - 1 else Callable()
		var itemID: int = item.getID()
		var amount: float = item.getAmount()
		if EndlessBossUtils.isEndlessBossItem(itemID):
			if EndlessBossUtils.isCurrency(itemID):
				_animCollectCurrency(itemID, amount, delay, cb)
		elif EndlessBossUtils.isSkin(itemID):
			_animCollectSkin(itemID, amount, delay, cb)
		else:
			_animCollectNormalItem(itemID, amount, imgInventory, imgInventoryParent, delay, cb)
		delay += 0.5
	return delay


## returns the total delay; isMerge = one effect per similar gear (type, rarity, level) with its count
func animCollectGears(gearsData, delay: float = 0, isMerge: bool = false) -> float:
	if not gearsData:
		return 0
	if not isMerge:
		for gearData in gearsData:
			EndlessBossGearItem.animCollectGear(gearData, 1, null, _btnTabEquipment, null, 0.85, delay)
			delay += 0.2
	else:
		var merged := {}
		for gearData in gearsData:
			var key: String = gearData.getSimilarGearKey2()
			if not merged.has(key):
				merged[key] = {gearData = gearData, amount = 1}
			else:
				merged[key].amount += 1
		for obj in merged.values():
			EndlessBossGearItem.animCollectGear(obj.gearData, obj.amount, null, _btnTabEquipment, null, 0.85, delay)
			delay += 0.5
	return delay


func _after(delay: float, cb: Callable) -> void:
	if delay <= 0:
		cb.call()
	else:
		get_tree().create_timer(delay).timeout.connect(func():
			if is_instance_valid(self):
				cb.call())


func _animCollectSkin(skinID: int, amount: float, delay: float, callback: Callable) -> void:
	_after(delay, func(): GameUtils.collectItem(skinID, amount, null, _btnTabSkin, self, 0, callback, 5))


func _animCollectCurrency(itemID: int, amount: float, delay: float, callback: Callable) -> void:
	var desNode: CanvasItem = null
	match itemID:
		ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME: desNode = ui("_imgFlame")
		ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL: desNode = ui("_imgPearl")
		ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY: desNode = ui("_imgEnergy")
	if not desNode:
		return
	_after(delay, func():
		GameUtils.collectItem(itemID, amount, null, desNode, self, 0, func():
			updateCurrencyByItemID(itemID)
			if callback.is_valid():
				callback.call(), 5))


func _animCollectNormalItem(itemID: int, amount: float, imgInventory, imgInventoryParent, delay: float, callback: Callable) -> void:
	if not is_instance_valid(imgInventory) or not is_instance_valid(imgInventoryParent):
		return
	_after(delay, func():
		imgInventory.visible = true
		imgInventory.modulate.a = 1
		GameUtils.collectItem(itemID, amount, null, imgInventory, imgInventoryParent, 0, func():
			imgInventory.visible = false
			if callback.is_valid():
				callback.call(), 5))


func onInfoResponse(_response = null) -> void:
	_reloadAll(true)


func onGearSelectResponse(response) -> void:
	var t = _getEquipmentTab()
	if t:
		t.onGearSelectResponse(response)


func onGearDeselectResponse(response) -> void:
	var t = _getEquipmentTab()
	if t:
		t.onGearDeselectResponse(response)


func onGearUpgrade(protoGear) -> void:
	updateCurrencies(true)
	var t = _getEquipmentTab()
	if t:
		t.onGearChangeLevel(protoGear, true)


## the pearl given back comes when the result popup closes: the temp pearl first
func onGearEvolve(response) -> void:
	updateCurrencies(true, true)
	var t = _getEquipmentTab()
	if t:
		t.onGearEvolveResponse(response)


func onGearPreview(response) -> void:
	var t = _getEquipmentTab()
	if t:
		t.onGearPreviewResponse(response)


func onGearQuickEvolvePreview() -> void:
	var t = _getEquipmentTab()
	if t:
		t.onGearQuickEvolvePreviewResponse()


func onGearQuickEvolve(response) -> void:
	updateCurrencies(true, true)
	var t = _getEquipmentTab()
	if t:
		t.onGearQuickEvolveResponse(response)


func onGearReset(response) -> void:
	var t = _getEquipmentTab()
	if t:
		t.onGearResetResponse(response)


func onGearUpgradeWithReset(response) -> void:
	updateCurrencies(true)
	var t = _getEquipmentTab()
	if t:
		t.onGearUpgradeWithResetResponse(response)


func onShopBuy(response) -> void:
	_reloadAll(false)
	var shopTab = _getShopTab()
	if shopTab:
		shopTab.onShopBuyResponse(response)
	if is_instance_valid(_buyEnergyPopup) and _shop.isBuyEnergyPack(response.packID):
		_buyEnergyPopup.onShopBuyResponse()
		var pack := _shop.getShopPack(response.packID)
		animCollectItems([], [ItemGiftData.create(pack.getItemID(), pack.getItemAmount())])


func onErrorResponse(response) -> void:
	var equipmentTab = _getEquipmentTab()
	if int(response.cmdId) in [ProtoCmd.ENDLESS_BOSS_GEAR_SELECT, ProtoCmd.ENDLESS_BOSS_GEAR_DESELECT,
			ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE, ProtoCmd.ENDLESS_BOSS_GEAR_MAX_UPGRADE, ProtoCmd.ENDLESS_BOSS_GEAR_EVOLVE,
			ProtoCmd.ENDLESS_BOSS_GEAR_QUICK_EVOLVE, ProtoCmd.ENDLESS_BOSS_GEAR_RESET, ProtoCmd.ENDLESS_BOSS_SHOP_BUY]:
		if equipmentTab:
			equipmentTab.onErrorResponse(response)
	PopupManager.showPopupSomethingWentWrong(response.error)


func onNormalInventoryResponse() -> void:
	var skinTab = getSkinTab()
	if skinTab and skinTab.visible:
		skinTab.reloadAll()
	var homeTab = _getHomeTab()
	if homeTab and homeTab.visible:
		homeTab.reloadAll()


## where a claimed item flies (Cocos world)
func getItemToPos(itemId: int) -> Vector2:
	var desNode: CanvasItem = _btnTabRanking
	if itemId == ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME:
		desNode = ui("_imgFlame")
	elif itemId == ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL:
		desNode = ui("_imgPearl")
	return GameUtils.getWorldPosition(desNode) if desNode else Vector2.ZERO


## posFrom: Cocos point of this layer
func effectClaimItem(posFrom: Vector2, itemID: int, amount: float, firstDelayTime: float, callback: Callable) -> void:
	var builder := EffectCollectItemsBuilder.createBuilder(self, itemID, amount)
	builder.setFirstDelayTime(firstDelayTime)
	builder.setPositionFrom(GameUtils.toWorld(self, posFrom))
	builder.setPositionTo(getItemToPos(itemID))
	builder.setFinishCallback(func():
		var toPos := getItemToPos(itemID)
		GameUtils.animEarnItem(itemID, amount, self, toPos)
		if EndlessBossUtils.isCurrency(itemID):
			updateCurrencyByItemID(itemID)
		if itemID == ItemConstants.ITEM_ID.ENDLESS_BOSS_RANKING_SCORE and _btnTabRanking is EndlessBossRankingButton:
			(_btnTabRanking as EndlessBossRankingButton).syncData()
		if callback.is_valid():
			callback.call())
	builder.play()


func setEnabledNoTouching(enabled: bool) -> void:
	(ui("_layoutNoTouching") as Control).mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


func showBuyEnergyPopup() -> void:
	if is_instance_valid(_buyEnergyPopup):
		return
	var cls = load("res://scripts/endless_boss/view/main/EndlessBossBuyEnergyPopup.gd")
	if not cls:
		return
	_buyEnergyPopup = cls.showPopup(self)
	_buyEnergyPopup.setHideCallback(func(): _buyEnergyPopup = null)


func disableInfoIcon() -> void:
	(ui("_imgInfoIcon") as Control).visible = false
	_infoCallback = Callable()


func enableInfoIconCallback(callback: Callable) -> void:
	(ui("_imgInfoIcon") as Control).visible = true
	_infoCallback = callback


## the tab's tooltip moves into the HUD (above the tabs)
func enableInfoIconTooltip(tooltip: CanvasItem) -> void:
	(ui("_imgInfoIcon") as Control).visible = true
	_infoCallback = func():
		if tooltip.get_parent() != ui("_layoutHud"):
			tooltip.reparent(ui("_layoutHud"), true)
			_tooltips.append(tooltip)
		_showTooltip(tooltip)


func _onInfoIconPressed() -> void:
	if _infoCallback.is_valid():
		_infoCallback.call()


func showTipsExit() -> void:
	if _btnExit:
		_btnExit.showTips()
