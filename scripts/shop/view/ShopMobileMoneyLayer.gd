## ShopMobileMoneyLayer — ported from src/game/shop/ui/vn/ChooseMobileMoney.js (ChooseMobileMoneyVN, a
## base/payment/wallet/ChooseWalletLayer built in code): "choose" Viettel Money / VNPT Money on the 585 x 500 panel,
## then the pay page (SHOP_MOBILE_MONEY_INFO). Tap outside closes.
class_name ShopMobileMoneyLayer
extends PopupBehavior

const POPUP_NAME := "showChooseMobileMoneyLayer"

var price: float = -111
var channel := ShopConstant.CHANNEL.MOBILE_MONEY
var _imgPanel: TextureRect = null
var _buttons: Array = []


static func show_(p: float) -> ShopMobileMoneyLayer:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var layer := ShopMobileMoneyLayer.new()
	layer.name = POPUP_NAME
	layer.price = p
	parent.add_child(layer)
	layer.show_popup()
	return layer


func _init() -> void:
	super()
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(root)
	_rootNode = root
	_imgPanel = TextureRect.new()
	_imgPanel.texture = load(Res.popup_01) as Texture2D
	_imgPanel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imgPanel.stretch_mode = TextureRect.STRETCH_SCALE
	_imgPanel.size = Vector2(585, 500)
	_imgPanel.position = -_imgPanel.size * 0.5
	_imgPanel.pivot_offset = _imgPanel.size * 0.5
	_imgPanel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_imgPanel)
	var title := Utility.createText(Localization.text("title_choose_sim"), 45)
	Utility._settings(title).font_color = Color("#0B5478")
	_imgPanel.add_child(title)
	TextUtils.fitTextWidth(title, 450)
	title.reset_size()
	title.position = Vector2(_imgPanel.size.x * 0.5, _imgPanel.size.y * (1 - 0.829)) - title.size * 0.5
	for c in [["viettel_money_logo.png", ShopConstant.CARRIER.VIETTEL_MONEY], ["vnpt_money_logo.png", ShopConstant.CARRIER.VNPT_MONEY]]:
		var b := _createButtonCarrier(c[0], c[1])
		_buttons.append(b)
		_imgPanel.add_child(b)
	# layoutGrid: 2 buttons, 200 apart, at (0.5, 0.45) of the panel (y up)
	for i in _buttons.size():
		var b: Control = _buttons[i]
		b.position = Vector2(_imgPanel.size.x * 0.5 + (i - 0.5) * 200, _imgPanel.size.y * 0.55) - b.size * 0.5
	_initPopup()


func ovr_rootNode() -> Control:
	return _imgPanel


func _createButtonCarrier(image: String, carrier: int) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = ResMgr.getFrame("button_white.png")
	b.texture_pressed = ResMgr.getFrame("button_white_selected.png")
	if b.texture_normal:
		b.size = b.texture_normal.get_size()
	b.pivot_offset = b.size * 0.5
	var img := TextureRect.new()
	img.texture = ResMgr.getFrame(image)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if img.texture:
		img.size = img.texture.get_size()
	img.position = (b.size - img.size) * 0.5
	b.add_child(img)
	b.pressed.connect(func(): onBtnCarrierClicked(carrier))
	return b


func onBtnCarrierClicked(carrier: int) -> void:
	ShopModule.getInstance().cmdSendShopMobileMoneyInfo(ShopModuleData.getInstance().getShopType(), price, channel, carrier)


func getButtons() -> Array:
	return _buttons
