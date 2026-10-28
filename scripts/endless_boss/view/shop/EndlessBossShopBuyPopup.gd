## EndlessBossShopBuyPopup — ported from src/game/endless-boss/view/shop/EndlessBossShopBuyPopup.js
## Buy a shop pack with flame: the item (gear with its max level / stats, chest, skin preview with its boss mode stat,
## or an item with its description), the amount (EndlessBossBuyAmount), total cost, left today.
## TODO(GĐ3): ItemConfigData.getCommonDescription special cases (event tokens, blind box pieces, coupons)
class_name EndlessBossShopBuyPopup
extends PopupBehavior

var _inventory: EndlessBossInventoryData = null
var _payment: EndlessBossPaymentData = null
var _data: EndlessBossShopData.ShopPack = null
var _shopTab = null
var _amount: EndlessBossBuyAmount = null
var _gearItem: EndlessBossGearItem = null
var _chestItem: EndlessBossGearChestNew = null
var _statItem: EndlessBossStatItem = null


static func showPopup(parent: Node, data: EndlessBossShopData.ShopPack) -> EndlessBossShopBuyPopup:
	var p := EndlessBossShopBuyPopup.new()
	p.syncAllChild(Ccs.EndlessBossShopBuyPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup(0)
	var mgr := EndlessBossManager.getInstance()
	p._inventory = mgr.getData().getInventory()
	p._payment = mgr.getPaymentData()
	p._gearItem = EndlessBossGearItem.adoptFrom(p.ui("_gearItem"))
	p._chestItem = EndlessBossGearChestNew.adoptFrom(p.ui("_chestItem"))
	p._statItem = EndlessBossStatItem.adoptFrom(p.ui("_statItem"), 7)
	p._amount = EndlessBossBuyAmount.new(p)
	p._amount.onChanged = p._updateItemAmount
	(p.ui("_imgBuyTooltip") as Control).visible = false
	GameUtils.initPressableWidget(p.ui("_imgBtnBuy"), func(): p._amount.onBuyPressed(p._shopTab))
	PopupManager.showLayer(p, "EndlessBossShopBuyPopup", parent)
	p.setData(data)
	return p


func setShopTab(tab) -> void: _shopTab = tab


func setData(data: EndlessBossShopData.ShopPack) -> void:
	_data = data
	_updateItem()
	_amount.setData(data)


func getItemID() -> int: return _data.getItemID()


func _updateItem() -> void:
	var itemID := getItemID()
	if EndlessBossUtils.isGearID(itemID):
		_updateGearItem()
	elif _payment.isChestItemID(itemID):
		_updateChestItem()
	else:
		_updateNormalItem()


func _updateGearItem() -> void:
	var itemID := getItemID()
	(ui("_imgItem") as Control).visible = false
	_gearItem.visible = true
	_chestItem.visible = false
	_statItem.visible = false
	(ui("_txtItemName") as Label).text = EndlessBossUtils.getGearWithRarityName(itemID)
	var gearData := _inventory.getShopGear(itemID, _data.getMaxBuffs())
	if not gearData:
		return
	_gearItem.setData(gearData.getType(), gearData)
	(ui("_txtDescriptionGear") as Control).visible = true
	(ui("_txtDescription") as Control).visible = false
	var strMaxLevel := Localization.text("txt_max_level_2").replace("@color@", "#FFFFFF") \
		.replace("{level}", MeowUtils.formatNumber(gearData.getMaxLevel(), 13))
	var desc := HtmlText.richTextStrToHtmlStr(strMaxLevel)
	desc += "\n" + EndlessBossUtils.getStrStatMaxBuffs(gearData.getMaxBuffs() if gearData.getMaxBuffs() else [], "#FFFFFF")
	EndlessBossUi._setText(ui("_txtDescriptionGear"), desc)


## gun skin / wings preview, else the item picture; skins show their boss mode stat
func _updateNormalItem() -> void:
	var itemID := getItemID()
	var im := ItemsManager.getInstance()
	var img: Control = ui("_imgItem")
	img.visible = false
	_gearItem.visible = false
	_chestItem.visible = false
	(ui("_txtItemName") as Label).text = EndlessBossUi.itemName(itemID)
	var anchor := img.position + img.pivot_offset
	if im.checkItemCategory(itemID, ItemConstants.CATEGORY.GUN_SKIN) and GunSkin.has(itemID):
		var gunSkin := GunSkin.createForShop(itemID)  # BaseGunSkin.create + setUpForShop
		gunSkin.position = anchor
		gunSkin.scale = Vector2.ONE * 0.55
		img.get_parent().add_child(gunSkin)
	elif im.checkItemCategory(itemID, ItemConstants.CATEGORY.WING):
		var wings := Wings.create(itemID)
		if wings:
			wings.position = anchor + Vector2(0, 40)
			wings.rotation_degrees = -90
			wings.scale = Vector2.ONE * 0.4
			img.get_parent().add_child(wings)
	else:
		img.visible = true
		UIUtils.loadTexture(img, ItemUtils.getItemImage(itemID))
	(ui("_txtDescriptionGear") as Control).visible = false
	(ui("_txtDescription") as Control).visible = false
	_statItem.visible = false
	var rootH: float = (ui("_root") as Control).size.y
	EventUiUtils.setY(ui("_txtDescriptionGear"), 0.5 * rootH)
	var isBBGunPiece := im.checkItemCategory(itemID, ItemConstants.CATEGORY.BB_GUN_PIECE)
	var config := im.getItemConfig(itemID)
	if not EndlessBossUtils.isSkin(itemID) and not isBBGunPiece:
		(ui("_txtDescription") as Control).visible = true
		EndlessBossUi._setText(ui("_txtDescription"), config.getDescription() if config else "")
	elif isBBGunPiece:
		var d: Control = ui("_txtDescriptionGear")
		d.visible = true
		EventUiUtils.setY(d, 0.48 * rootH)
		EndlessBossUi._setText(d, config.getDescription() if config else "")
	else:
		var skinStat = _inventory.getSkinStatByItemID(itemID)
		if skinStat and not skinStat.buffs.is_empty():
			_statItem.visible = true
			var buff = skinStat.buffs[0]
			_statItem.setData(EndlessBossConfig.EBStat.getConfig(buff.type), float(buff.value), 0, true)


func _updateChestItem() -> void:
	var itemID := getItemID()
	(ui("_imgItem") as Control).visible = false
	_gearItem.visible = false
	_chestItem.visible = true
	_statItem.visible = false
	_chestItem.setItemID(itemID)
	var config = EndlessBossConfig.EBChest.getConfig(itemID)
	if config != null:
		(ui("_txtItemName") as Label).text = Localization.text(config.txtName)


func _updateItemAmount() -> void:
	var itemID := getItemID()
	var txt: Label = ui("_txtItemAmount")
	if EndlessBossUtils.isGearID(itemID):
		txt.text = ""
	else:
		txt.text = GameUtils.formatTextAmountItem(itemID, _data.getItemAmount() * _amount.getValue())


func onShopBuyResponse() -> void:
	_amount.resetToOne()
