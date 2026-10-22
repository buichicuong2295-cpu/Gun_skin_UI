## EndlessBossPaymentNodePay — ported from src/game/endless-boss/view/payment/EndlessBossPaymentNodePay.js
## (+ NodePayBehavior; EndlessBossPaymentButtonPay as the inner class ButtonPay) The forge pack carousel of a pay
## channel: one button per purchase pack — a money pack (its price resolved to the channel's cheapest pack at or above
## it, in the SHOP_ENDLESS_BOSS shop) or a gem pack while gem uses remain. The default pack first selected; a switch
## tells the payment tab (EndlessBossPaymentLayer.onSelectPricePack).
## Pay: a gem pack asks the server (ENDLESS_BOSS_PURCHASE_BUY_GEM) or the out of gem popup; a money pack goes to
## PaymentQuickPayAPI.onPay on SHOP_ENDLESS_BOSS (ZaloPay asks first). The server answers ENDLESS_BOSS_PURCHASE_BUY.
## (Separate from the boss offer payment of EndlessBossManager.beginOfferPayment, as the JS.)
class_name EndlessBossPaymentNodePay
extends NodePayBehavior

const LOG_TAG := "[EndlessBossPaymentNodePay]"

## tests: func(parent, pack: PaymentPackageInfo, channel, shopType) instead of PaymentQuickPayAPI.onPay
static var payHook: Callable = Callable()

var _selectedPriceId := 0
var _selectedPrice := 0.0
var _channel := 0


static func create() -> EndlessBossPaymentNodePay:
	var n := EndlessBossPaymentNodePay.new()
	n.syncAllChild(Ccs.EndlessBossPaymentNodePay)
	n.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(n._rootNode)
	n._initNodePay()
	return n


## the carousel instanced by the payment layer
static func adoptFrom(placeholder: Control) -> EndlessBossPaymentNodePay:
	var n := EndlessBossPaymentNodePay.new()
	EventUiUtils.adopt(n, placeholder)
	LayoutUtils.freezeAnchors(n._rootNode)
	n._initNodePay()
	return n


func _initNodePay() -> void:
	_bindNodePay()
	_index = -1
	_updateBtnState()


func createBtn() -> ButtonPay:
	return ButtonPay.create()


func _getButtonWidth() -> float:
	return _layout.size.x + 10


## the packs of the channel (in the server order)
func loadButtons(channel: int) -> void:
	var payment := EndlessBossManager.getInstance().getPaymentData()
	var shopData := payment.getShopData()
	if shopData == null:
		return
	var channelInfo := shopData.getChannelInfo(channel)
	if channelInfo == null:
		return
	var rollPacks := payment.getPurchasePacks()
	var index := 0
	for packID in rollPacks:
		var pack = rollPacks[packID]
		if not pack:
			continue
		if float(pack.get("price", 0)):
			var paymentPack := channelInfo.getMinPackForPrice(float(pack.price))
			if paymentPack == null:
				continue
			var btn := _addBtn()
			btn.setIndex(index)
			btn.setPriceId(float(pack.price))
			btn.setPackId(int(packID))
			btn.setPack(paymentPack)
			btn.setRollPack(pack)
			index += 1
		elif int(pack.get("gemPrice", 0)):
			if payment.getRemainGemUseCount() > 0:
				var btn := _addBtn()
				btn.setIndex(index)
				btn.setPriceId(float(pack.get("price", 0)))
				btn.setPackId(int(packID))
				btn.setBuyWithGem(true)
				btn.setRollPack(pack)
				index += 1
	_doLayout(0)


func _addBtn() -> ButtonPay:
	var btn := createBtn()
	_btns.append(btn)
	_node.add_child(btn)
	return btn


## the packs of the channel; the default pack chosen on the first load, the same index after
func setChannel(channel: int) -> void:
	_channel = channel
	_clearBtns()
	loadButtons(channel)
	if _index < 0:
		var defaultPackId := EndlessBossManager.getInstance().getPaymentData().getDefaultPackID()
		for i in _btns.size():
			if _btns[i].getPackId() == defaultPackId:
				_index = i
				break
	selectIndex(_index)
	_onSwitchButton()


func _onSwitchButton() -> void:
	var currBtn = _btns[_index] if _index >= 0 and _index < _btns.size() else null
	if not is_instance_valid(currBtn):
		return
	_selectedPriceId = currBtn.getPriceId()
	_selectedPrice = currBtn.getPrice()
	var layer = EndlessBossManager.getInstance().getPaymentLayer()
	if layer:
		layer.onSelectPricePack(currBtn.getRollPack())


func getSelectedPriceId() -> float: return _selectedPriceId
func getPrice() -> float: return _selectedPrice
func getChannel() -> int: return _channel
func getIndex() -> int: return _index
func getButtons() -> Array: return _btns


func getSelectedButton() -> ButtonPay:
	return _btns[_index] if _index >= 0 and _index < _btns.size() and is_instance_valid(_btns[_index]) else null


# ──────────────────────── EndlessBossPaymentButtonPay ────────────────────────

## a pack button: its price (the channel's pack) or its gem price
class ButtonPay extends BaseNode:
	var _index := 0
	var _packId := 0
	var _priceId := 0.0
	var _isBuyWithGem := false
	var _rollPack = null  # endless_boss.PurchasePack (+ "index")
	var _pack: PaymentPackageInfo = null

	static func create() -> ButtonPay:
		var b := ButtonPay.new()
		b.syncAllChild(Ccs.EndlessBossPaymentButtonPay)
		b.size = Vector2.ZERO
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(b._rootNode)
		(b.ui("_btnPay") as BaseButton).pressed.connect(b._onClicked)
		(b.ui("_panelGem") as Control).visible = false
		# (hidden in the csd, not by the generated _ccs class)
		(b.ui("_txtPrice") as Control).visible = true
		return b

	func setIndex(i: int) -> void: _index = i
	func getIndex() -> int: return _index
	func getModeId() -> int: return _packId
	func setPackId(v: int) -> void: _packId = v
	func getPackId() -> int: return _packId
	func setPriceId(v: float) -> void: _priceId = v
	func getPriceId() -> float: return _priceId
	func getPack() -> PaymentPackageInfo: return _pack
	func isBuyWithGem() -> bool: return _isBuyWithGem

	func setPack(value: PaymentPackageInfo) -> void:
		_pack = value
		(ui("_txtPrice") as Label).text = value.getPriceText()

	func getRollPack(): return _rollPack

	func setRollPack(pack) -> void:
		_rollPack = pack
		if pack and int(pack.get("gemPrice", 0)):
			(ui("_txtPrice") as Control).visible = false
			(ui("_txtGem") as Label).text = str(int(pack.gemPrice))
			(ui("_panelGem") as Control).visible = true
			_alignCenter([ui("_txtGem"), ui("_iconGem")], 3)

	func getPrice() -> float:
		if _isBuyWithGem:
			return 0.0
		return _pack.getPrice() if _pack else 0.0

	func setBuyWithGem(v: bool) -> void: _isBuyWithGem = v

	## UIUtils.alignCenterNodes(nodes, space): side by side, centred on the parent's centre (the text's own width)
	func _alignCenter(nodes: Array, space: float) -> void:
		var widths := []
		for n in nodes:
			var c := n as Control
			var w: float = c.get_combined_minimum_size().x if c is Label else c.size.x
			widths.append(w * c.scale.x)
		var total: float = widths.reduce(func(a, b): return a + b, 0.0) + space * (nodes.size() - 1)
		var parent := (nodes[0] as Control).get_parent() as Control
		var x := parent.size.x * 0.5 - total * 0.5
		for i in nodes.size():
			EventUiUtils.setX(nodes[i], x + widths[i] * 0.5)
			x += widths[i] + space

	func _onClicked() -> void:
		var manager := EndlessBossManager.getInstance()
		if _isBuyWithGem:
			var gem := float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0))
			if gem >= int(_rollPack.get("gemPrice", 0)):
				manager.getNetwork().sendPaymentPurchaseBuyGemRequest()
			else:
				PopupManager.showPopupOutOfGem()
			return
		if _pack == null:
			return
		var pack := _pack
		var pay := func():
			var parent = EndlessBossManager.getInstance().getPaymentLayer()
			if EndlessBossPaymentNodePay.payHook.is_valid():
				EndlessBossPaymentNodePay.payHook.call(parent, pack, pack.getChannel(), ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS)
				return
			PaymentQuickPayAPI.onPay(parent, pack, pack.getChannel(), ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS)
		if pack.getChannel() != ShopConstant.CHANNEL.ZLP:
			pay.call()
			return
		# "do you want to pay the @shopType@ pack of @price@ with ZaloPay?"
		var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", (ui("_txtPrice") as Label).text)
		message = message.replace(" @currency@", "").replace("@shopType@", Localization.text("txt_endless_boss_payment"))
		ShopModule.getInstance().showPopupConfirmZLP(message, "icon_endless_boss_payment", pay, pack.getPrice())
