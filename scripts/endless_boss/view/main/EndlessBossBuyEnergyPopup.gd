## EndlessBossBuyEnergyPopup — ported from src/game/endless-boss/view/main/EndlessBossBuyEnergyPopup.js
## Buy energy with gems: amount, cost (grey when no buy left), "bought x / limit today".
class_name EndlessBossBuyEnergyPopup
extends PopupBehavior

var _manager: EndlessBossManager = null
var _network: EndlessBossNetworkHandler = null
var _data: EndlessBossShopData.ShopPack = null


static func showPopup(parent: Node) -> EndlessBossBuyEnergyPopup:
	var p := EndlessBossBuyEnergyPopup.new()
	p.syncAllChild(Ccs.EndlessBossBuyEnergyPopup)
	p._initPopup(0)
	p._manager = EndlessBossManager.getInstance()
	p._network = p._manager.getNetwork()
	p._data = p._manager.getData().getShop().getBuyEnergyPack()
	p._updateItemInfo()
	p._updateNumbers()
	GameUtils.initPressableWidget(p.ui("_imgBtnBuy"), p._onBtnBuyPressed)
	(p.ui("_imgBuyTooltip") as Control).visible = false
	EndlessBossUtils.sendLogViewUI("BuyEnergy")
	PopupManager.showLayer(p, "EndlessBossBuyEnergyPopup", parent)
	return p


func getItemID() -> int: return _data.getItemID() if _data else ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY


func _updateNumbers() -> void:
	if not _data:
		return
	_updateItemAmount()
	_updateCost()
	_updateLimit()


func _updateItemInfo() -> void:
	(ui("_txtItemName") as Label).text = EndlessBossUi.itemName(getItemID())
	UIUtils.loadTexture(ui("_imgCostIcon"), ItemUtils.getItemImage(ItemConstants.ITEM_ID.GEM))


func _updateItemAmount() -> void:
	var s := "<stroke = 2;#733CB3>%s</stroke>" % _num(_data.getItemAmount()) + EndlessBossUtils.richImage(EndlessBossUtils.getEnergyImgPath(), 0.3)
	ui("_txtItemAmount").setString(HtmlText.richTextStrToHtmlStr(s))


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)


func _updateCost() -> void:
	var txt: Label = ui("_txtCost")
	txt.text = MeowUtils.formatNumber(_data.getCost(), 13)
	txt.size = txt.get_combined_minimum_size()
	EndlessBossUi.alignCenterNodes([txt, ui("_imgCostIcon")], 5)
	GameUtils.setGrayScaleEnabled(ui("_imgBtnBuy"), _data.getRemainBuyCount() <= 0)


func _updateLimit() -> void:
	var buyCount := _data.getTodayBuyCount()
	var limit := _data.getLimitPerDay()
	var txt = ui("_txtLimitSale")
	if limit >= 9007199254740991:
		txt.visible = false
		return
	txt.visible = true
	if buyCount < limit:
		var s := Localization.text("txt_remain_buy_2").replace("@color@", "#96F202") \
			.replace("{amount}", MeowUtils.formatNumber(buyCount, 13) + "/" + MeowUtils.formatNumber(limit, 13))
		EndlessBossUi._setText(txt, HtmlText.richTextStrToHtmlStr(s))
	else:
		EndlessBossUi._setText(txt, Localization.text("txt_out_of_buy_today"))


## the cost is in gems
func _canBuy() -> bool:
	return EndlessBossUi.myGem() >= _data.getCost() and _data.getRemainBuyCount() > 0


func _onBtnBuyPressed() -> void:
	if not _data:
		return
	if _canBuy():
		_network.sendShopBuy(_data.getPackID(), 1)
	elif _data.getRemainBuyCount() > 0:
		PopupManager.showPopupOutOfGem()
	else:
		EndlessBossUi._setText(ui("_txtBuyTooltip"), Localization.text("txt_out_of_buy_today"))
		EndlessBossUi.showThenHideTooltip(ui("_imgBuyTooltip"))


func onShopBuyResponse() -> void:
	_updateNumbers()
