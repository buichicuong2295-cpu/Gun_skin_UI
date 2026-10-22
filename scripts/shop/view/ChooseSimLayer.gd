## ChooseSimLayer — ported from src/game/shop/ui/vn/ChooseSimLayer.js (layout Res.ChooSimLayer)
## SMS pay: pick the carrier (Viettel / Mobifone / Vinaphone). Carriers the pack doesn't work with are dimmed with
## "not supported at <price>"; without a pack, each carrier pays its cheapest SMS pack >= the price. Tap outside closes.
class_name ChooseSimLayer
extends PopupBehavior

const POPUP_NAME := "popup_choose_sim"

var _packInfo: PaymentPackageInfo = null
var _priceViettel: float = 0
var _priceMobi: float = 0
var _priceVina: float = 0


static func show_(parent: Node, packInfo: PaymentPackageInfo = null) -> ChooseSimLayer:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var layer := ChooseSimLayer.new()
	layer.name = POPUP_NAME
	layer._packInfo = packInfo
	parent.add_child(layer)
	layer.show_popup()
	layer.checkPrice()
	return layer


func _init() -> void:
	super()
	syncAllChild(Res.ChooSimLayer)
	_initPopup()
	(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	ui("btnClose").visible = false
	(ui("labelTitle") as Label).text = Localization.text("title_choose_sim")
	(ui("btnViettel") as BaseButton).pressed.connect(onBtnViettelClicked)
	(ui("btnMobiphone") as BaseButton).pressed.connect(onBtnMobiphoneClicked)
	(ui("btnVinaphone") as BaseButton).pressed.connect(onBtnVinaphoneClicked)


func checkPrice() -> void:
	var C := ShopConstant.CARRIER
	if _packInfo == null:
		var price := ShopModuleData.getInstance().getCurrentPackPrice()
		if price <= 0:
			return
		var d := ShopModuleData.getInstance()
		var sms := ShopConstant.CHANNEL.SMS
		_priceViettel = _priceFor(d.findPackMinforOffer(sms, ShopConstant.SHOP_MASK_VIETTEL, price), price, ui("btnViettel"))
		_priceVina = _priceFor(d.findPackMinforOffer(sms, ShopConstant.SHOP_MASK_VINA, price), price, ui("btnVinaphone"))
		_priceMobi = _priceFor(d.findPackMinforOffer(sms, ShopConstant.SHOP_MASK_MOBIPHONE, price), price, ui("btnMobiphone"))
		return
	_priceVina = _packInfo.price
	_priceViettel = _packInfo.price
	_priceMobi = _packInfo.price
	setTouchEnabledBtn(ui("btnViettel"), _packInfo.hasCarrier(C.VIETTEL), _packInfo.price)
	setTouchEnabledBtn(ui("btnMobiphone"), _packInfo.hasCarrier(C.MOBIPHONE), _packInfo.price)
	setTouchEnabledBtn(ui("btnVinaphone"), _packInfo.hasCarrier(C.VINAPHONE), _packInfo.price)


## the carrier's pack price (its own price under the button when it differs)
func _priceFor(pack: PaymentPackageInfo, price: float, btn: Control) -> float:
	if pack == null or pack.price == price:
		return price
	_addNote(btn, MeowUtils.formatNumber(pack.price, 13, true) + " " + ShopConstant.getCurrencyCode(), 20, 10)
	return pack.price


func setTouchEnabledBtn(btn: BaseButton, value: bool, price: float) -> void:
	btn.disabled = not value
	btn.modulate.a = 1.0 if value else 80 / 255.0
	if not value:
		_addNote(btn, StrUtils.formatStr(Localization.text("TXT_SMS_NOT_SUPPORT"), [MeowUtils.formatNumber(price, 13, true)]), 19, 30)


## a white note under the button
func _addNote(btn: Control, text: String, fontSize: int, dy: float) -> void:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = fontSize
	ls.outline_size = 2
	ls.outline_color = Color.BLACK
	l.label_settings = ls
	l.size = Vector2(btn.size.x + 20, 60)
	l.position = Vector2(btn.position.x - 10, btn.position.y + btn.size.y + dy - 20)
	btn.get_parent().add_child(l)


func _send(carrierId: int, price: float) -> void:
	ShopModule.getInstance().sendPaymentSMSInfoRequest(ShopModuleData.getInstance().getShopType(), price, carrierId)


func onBtnViettelClicked() -> void: _send(ShopConstant.CARRIER.VIETTEL, _priceViettel)
func onBtnMobiphoneClicked() -> void: _send(ShopConstant.CARRIER.MOBIPHONE, _priceMobi)
func onBtnVinaphoneClicked() -> void: _send(ShopConstant.CARRIER.VINAPHONE, _priceVina)
