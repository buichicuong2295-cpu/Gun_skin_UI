## EndlessBossChestRatePopup — ported from src/game/endless-boss/view/payment/EndlessBossChestRatePopup.js
## (+ EndlessBossChestRateRarityWidget.js as the inner class RarityWidget, variant 1 / 2) What a chest can give: one row
## per rarity pool (rate + gear previews, tap = hint); a shop chest also has the buy part (EndlessBossBuyAmount), a forge
## chest lets you choose the gear type it gives.
class_name EndlessBossChestRatePopup
extends PopupBehavior

const GAP := 10.0

var _inventory: EndlessBossInventoryData = null
var _payment: EndlessBossPaymentData = null
var _data: EndlessBossShopData.ShopPack = null
var _shopTab = null
var _itemID := 0
var _rateWidgets: Array = []
var _choseGears: Array = []
var _amount: EndlessBossBuyAmount = null
var _chestItem: EndlessBossGearChestNew = null


static func _make(parent: Node) -> EndlessBossChestRatePopup:
	var p := EndlessBossChestRatePopup.new()
	p.syncAllChild(Ccs.EndlessBossChestRatePopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup(0)
	var mgr := EndlessBossManager.getInstance()
	p._inventory = mgr.getData().getInventory()
	p._payment = mgr.getPaymentData()
	p._chestItem = EndlessBossGearChestNew.adoptFrom(p.ui("_chestItem"))
	p._amount = EndlessBossBuyAmount.new(p)
	(p.ui("_imgBuyTooltip") as Control).visible = false
	GameUtils.initPressableWidget(p.ui("_imgBtnBuy"), func(): p._amount.onBuyPressed(p._shopTab))
	GameUtils.initPressableWidget(p.ui("_imgBtnConfirm"), p._onBtnConfirmPressed)
	PopupManager.showLayer(p, "EndlessBossChestRatePopup", parent)
	return p


static func showPopup(parent: Node, data: EndlessBossShopData.ShopPack) -> EndlessBossChestRatePopup:
	var p := _make(parent)
	p.setData(data)
	return p


static func showPopupWithoutBuy(parent: Node, itemID: int) -> EndlessBossChestRatePopup:
	var p := _make(parent)
	p.setItemID(itemID)
	return p


func setShopTab(tab) -> void: _shopTab = tab


func setData(data: EndlessBossShopData.ShopPack) -> void:
	_data = data
	_itemID = data.getItemID()
	_amount.setData(data)
	_updateItem.call_deferred()
	(ui("_layoutBuy") as Control).visible = true


func setItemID(itemID: int) -> void:
	_data = null
	_itemID = itemID
	_updateItem.call_deferred()
	(ui("_layoutBuy") as Control).visible = false


func getItemID() -> int: return _data.getItemID() if _data else _itemID


func _updateItem() -> void:
	var chestId := getItemID()
	if not _payment.isChestItemID(chestId):
		return
	_layoutChestCommon(EndlessBossConfig.EBChest.isNewChest(chestId))


## rows of rate widgets under _nodeWidgets; the forge chest adds the gear type choice; the root height follows
func _layoutChestCommon(isNewChest: bool) -> void:
	var itemID := getItemID()
	var config = EndlessBossConfig.EBChest.getConfig(itemID)
	(ui("_txtItemName") as Label).text = Localization.text(config.txtName)
	_chestItem.setItemID(itemID)
	_clearRateWidgets()
	var widgetsHeight := 0.0
	var packs: Array = _payment.getChestRandomRatePacks(itemID).duplicate()
	packs.sort_custom(func(a, b): return a.randomItemID > b.randomItemID)
	var nodeWidgets: Control = ui("_nodeWidgets")
	for i in packs.size():
		var w := RarityWidget.create(2 if isNewChest else 1)
		w.setData(packs[i])
		w.setPopup(self)
		_rateWidgets.append(w)
		nodeWidgets.add_child(w)
		# Cocos y = -(h * (i + 1) + gap * i) + h / 2 (anchor centre) -> Godot top-left
		var h := w.size.y
		w.position = Vector2(-w.size.x * 0.5, h * (i + 1) + GAP * i - h)
		widgetsHeight += h + (0.0 if i == 0 else GAP)
	if isNewChest:
		var chosenType := _payment.getChosenGear()
		for gearType in EndlessBossConfig.EBGear.getGameGearTypes():
			var gearData := _inventory.createPreviewGearData(gearType, ProtoEnum.endless_boss.Rarity.Rarity01)
			var icon := EndlessBossGearItem.create(gearData)
			icon.setInShopPaymentState()
			icon.setIsSelected(chosenType == gearType)
			icon.setPressedCallback(onGearTouchCallback)
			_choseGears.append(icon)
			(ui("_nodeGear") as Control).add_child(icon)
		EventUiUtils.layoutGrid(_choseGears, Vector2.ZERO, 125, 150, _choseGears.size())
	var root: Control = ui("_root")
	var rootHeight: float
	if isNewChest:
		rootHeight = widgetsHeight + (ui("_layoutChooseGear") as Control).size.y + 100
	else:
		rootHeight = 45 + widgetsHeight + (150 if _data else 50)
	# the root keeps its centre (anchor 0.5, 0.5); its percent children follow (doLayout)
	var c := root.position.y + root.size.y * 0.5
	root.size.y = rootHeight
	root.position.y = c - rootHeight * 0.5
	root.pivot_offset.y = rootHeight * 0.5
	_payment.sendGearPreviewByRandomItemIDs(packs.map(func(p): return p.randomItemID))
	(ui("_layoutChooseGear") as Control).visible = isNewChest


func _clearRateWidgets() -> void:
	for w in _rateWidgets + _choseGears:
		if is_instance_valid(w):
			w.queue_free()
	_rateWidgets = []
	_choseGears = []


func onGearTouchCallback(gear: EndlessBossGearItem) -> void:
	for g in _choseGears:
		g.setIsSelected(false)
	gear.setIsSelected(true)


func hideAllItemHint() -> void:
	for w in _rateWidgets:
		if is_instance_valid(w):
			w.hideItemHint()


func _onBtnConfirmPressed() -> void:
	var gearType: int = ProtoEnum.endless_boss.GearType.GearWeapon
	for g in _choseGears:
		if g.isSelected():
			gearType = g.getType()
	EndlessBossManager.getInstance().getNetwork().sendPurchaseChangeGearType(gearType)
	hide_popup()


func onShopBuyResponse() -> void:
	_amount.resetToOne()


## EndlessBossChestRateRarityWidget (1) / EndlessBossChestRateRarityWidget2 (2): "x% Rarity" + the gears of the pool
class RarityWidget extends BaseNode:
	var _variant := 1
	var _popup = null
	var _randomItemID := 0
	var _itemsGear: Array = []
	var _hint: ItemHintDelegate = null

	static func create(variant: int) -> RarityWidget:
		var w := RarityWidget.new()
		w._variant = variant
		w.syncAllChild(Ccs.EndlessBossChestRateRarityWidget if variant == 1 else Ccs.EndlessBossChestRateRarityWidget2)
		EndlessBossUi.setContainer(w, w.ui("_root"))
		w._hint = ItemHintDelegate.new(w)
		return w

	func setPopup(p) -> void: _popup = p

	## endless_boss.RandomRatePack
	func setData(data) -> void:
		setItemsByRandomItemID(int(data.randomItemID))
		setRate(float(data.totalRate))

	func setItemsByRandomItemID(randomItemID: int) -> void:
		_randomItemID = randomItemID
		if _variant == 2:
			return
		for icon in _itemsGear:
			if is_instance_valid(icon):
				icon.queue_free()
		_itemsGear = []
		var inventory := EndlessBossManager.getInstance().getData().getInventory()
		var itemIds := EndlessBossManager.getInstance().getPaymentData().getRandomItemIds(randomItemID)
		if itemIds.is_empty() or not EndlessBossUtils.isGearID(itemIds[0]):
			return
		for itemId in itemIds:
			var c = EndlessBossUtils.getGearAndRarityConfig(itemId)
			if c == null:
				continue
			var gearData := inventory.createPreviewGearData(c.gearConfig.type, c.rarityConfig.type)
			if not gearData:
				continue
			var icon := EndlessBossGearItem.create(gearData)
			(ui("_nodeGear") as Control).add_child(icon)
			var id: int = itemId
			icon.setPressedCallback(func(it):
				if is_instance_valid(_popup):
					_popup.hideAllItemHint()
				var p: Vector2 = get_global_transform().affine_inverse() * (it.get_global_transform() * it.pivot_offset)
				_hint.showItemHint(id, 0, p, 30))
			_itemsGear.append(icon)
		EventUiUtils.layoutGrid(_itemsGear, Vector2.ZERO, 130, 150, _itemsGear.size())

	func hideItemHint() -> void:
		_hint.hideItemHint()

	## rate: per mille
	func setRate(rate: float) -> void:
		var rarityConfig = EndlessBossManager.getInstance().getPaymentData().getRarityConfigByRandomItemID(_randomItemID)
		if rarityConfig == null:
			return
		var txt: Label = ui("_txtTitle")
		var pct := rate * 0.1
		txt.text = (str(int(pct)) if is_equal_approx(pct, roundf(pct)) else str(pct)) + "% " + Localization.text(rarityConfig.txtName)
		var col := Color(rarityConfig.colorTxtRarity)
		Utility.setTextColor(txt, col.lerp(Color.WHITE, 0.95))
		Utility.setOutline(txt, col, 3)
		Utility.reloadImageTexture(ui("_imgTitle"), rarityConfig.imgRateBgr2 if _variant == 2 else rarityConfig.imgRateBgr)
