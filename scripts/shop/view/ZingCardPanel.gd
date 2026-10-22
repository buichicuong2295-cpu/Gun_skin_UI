## ZingCardPanel — ported from src/game/shop/ui/vn/GuiShopPannelZingCard.js (layout Res.GShopPannelZingCard; JS
## ZingCardPanel.create builds this one) + ZingCardPopup of logic/PaymentQuickPayAPI.js (inner class)
## The Zing card form: serial (max 12) and code (letters / digits, max 9), "pay now" sends them (SHOP_ZING_CARD).
## Zero-size node, origin = the panel centre. The shop's Zing tab shows it above the packs; tapping a pack pays too.
class_name ZingCardPanel
extends BaseNode

var _shopType := 0
var fieldSerial: LineEdit = null
var fieldCode: LineEdit = null


static func create(shopType: int = 0) -> ZingCardPanel:
	var p := ZingCardPanel.new()
	if shopType != 0:
		p.setShopType(shopType)
	return p


func _init() -> void:
	super()
	syncAllChild(Res.GShopPannelZingCard)
	(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	fieldSerial = _createEditBoxFromImage(ui("imageCardSerial"), "_editCardSerial", 12, false)
	fieldCode = _createEditBoxFromImage(ui("imageCardCode"), "_editCardCode", 9, true)
	ui("labelHintCardSerial").visible = false
	ui("labelHintCardCode").visible = false
	(ui("btnPay") as BaseButton).pressed.connect(onBtnPayClicked)
	localize()


func _enter_tree() -> void:
	ShopModule.getInstance().setPannelZing(self)


func _exit_tree() -> void:
	if ShopModule.getInstance().getPannelZing() == self:
		ShopModule.getInstance().setPannelZing(null)


## a text box over the field image (the image's own text is hidden)
func _createEditBoxFromImage(img: Control, nodeName: String, maxLen: int, alnumOnly: bool) -> LineEdit:
	var e := LineEdit.new()
	e.name = nodeName
	e.flat = true
	e.max_length = maxLen
	e.add_theme_font_override("font", Utility.getDefaultFont())
	e.add_theme_font_size_override("font_size", 25)
	e.add_theme_color_override("font_color", Color8(184, 237, 255))
	e.add_theme_color_override("font_placeholder_color", Color8(184, 237, 255, 170))
	e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	e.offset_left = 8
	if alnumOnly:
		e.text_changed.connect(func(t: String):
			var clean := ""
			for ch in t:
				if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == " ":
					clean += ch
			if clean != t:
				e.text = clean
				e.caret_column = clean.length())
	img.mouse_filter = Control.MOUSE_FILTER_PASS
	img.add_child(e)
	return e


func localize() -> void:
	fieldCode.placeholder_text = Localization.text("shop_card_code_hint")
	fieldSerial.placeholder_text = Localization.text("shop_card_serial_hint")
	(ui("labelBtnPay") as Label).text = Localization.text("shop_title_pay_now").to_upper()
	(ui("labelCardCode") as Label).text = Localization.text("shop_card_code_hint_2")
	(ui("labelCardSerial") as Label).text = Localization.text("shop_card_serial_hint")


func onBtnPayClicked() -> void:
	var serial := fieldSerial.text.strip_edges()
	var code := fieldCode.text.strip_edges()
	if serial == "" or code == "":
		PopupManager.inform(Localization.text("txt_empty_card_info"))
		return
	var shopType := _shopType if _shopType != 0 else ShopModule.getInstance().getShopType()
	ShopModule.getInstance().cmdSendShopZingCard(shopType, serial, code, ShopConstant.CHANNEL.ZING, 0)


func getPannelHeight() -> float:
	var p: Control = ui("imagePannel")
	return (p.offset_bottom - p.offset_top) * p.scale.y


func getPannelWidth() -> float:
	var p: Control = ui("imagePannel")
	return (p.offset_right - p.offset_left) * p.scale.x


func focus() -> void:
	onBtnPayClicked()


func setShopType(t: int) -> void:
	_shopType = t


## ZingCardPopup: the card form on a blue 620 x 220 panel with a close button (paying an offer / event pack by card)
class ZingCardPopup extends PopupBehavior:
	const POPUP_NAME := "popup_zing_card"

	var _imgPopup: NinePatchRect = null
	var _inputPanel: ZingCardPanel = null

	static func show_(parent: Node, shopType: int) -> ZingCardPopup:
		if parent == null or parent.get_node_or_null(POPUP_NAME):
			return null
		var p := ZingCardPopup.new()
		p.name = POPUP_NAME
		parent.add_child(p)
		p._inputPanel.setShopType(shopType)
		p.show_popup()
		return p

	func _init() -> void:
		super()
		_imgPopup = NinePatchRect.new()
		_imgPopup.texture = ResMgr.getFrame("blue-balette.png")
		_imgPopup.size = Vector2(620, 220)
		var m := 40
		_imgPopup.patch_margin_left = m
		_imgPopup.patch_margin_right = m
		_imgPopup.patch_margin_top = m
		_imgPopup.patch_margin_bottom = m
		_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
		_imgPopup.set_anchors_preset(Control.PRESET_CENTER)
		_imgPopup.position = -_imgPopup.size * 0.5
		_imgPopup.pivot_offset = _imgPopup.size * 0.5
		var root := Control.new()
		root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)
		root.add_child(_imgPopup)
		_rootNode = root
		_inputPanel = ZingCardPanel.create()
		_imgPopup.add_child(_inputPanel)
		_inputPanel.position = _imgPopup.size * 0.5
		var close := TextureButton.new()
		close.texture_normal = ResMgr.getFrame("common_btn_close.png")
		if close.texture_normal:
			close.size = close.texture_normal.get_size()
		close.scale = Vector2.ONE * 0.85
		close.pivot_offset = close.size * 0.5
		close.position = Vector2(_imgPopup.size.x * 0.95, -_imgPopup.size.y * 0.04) - close.size * 0.5
		_imgPopup.add_child(close)
		_btnClose = close
		_initPopup(220)

	func ovr_rootNode() -> Control:
		return _imgPopup
