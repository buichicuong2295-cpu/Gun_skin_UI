## MedalShopQuickBuyItemUI — ported from src/game/medal-shop/ui/MedalShopQuickBuyItemUI.js (layout
## Res.medal_shop_quick_buy_item_ui, 128×151): the in-room quick shop cell. Press = buy 1 at once, held = buy more
## every 0.2 s (growing step, up to 200), times the super mode factor; not enough medal -> RoomScene failure hook.
## Smaller price text, attributes hidden, own button textures.
## TODO(GĐ3): item tip (ItemWithTipBehavior.createDefaultItemTip) for the help button.
class_name MedalShopQuickBuyItemUI
extends MedalShopItemUI

const QUICK_SIZE := Vector2(128, 151)
const MAX_AMOUNT := 200

var _buyAmount := 0.0
var _dAmount := 0.0
var _holding := false
var _holdTimer := 0.0
var _onTipClicked: Callable = Callable()


func _init() -> void:
	super()
	setIconScale(0.7)
	var btn: BaseButton = ui("_btnItem")
	btn.button_down.connect(_onPressBegan)
	btn.button_up.connect(func(): _holding = false)


func _getCCSFile() -> String:
	return Res.medal_shop_quick_buy_item_ui


func _getSize() -> Vector2:
	return QUICK_SIZE


## the base class buys on release; the quick shop buys on press (handled in _onPressBegan)
func _onBtnItemClicked() -> void:
	pass


func _onPressBegan() -> void:
	_buyAmount = 1
	_dAmount = 0
	_scheduleBuyItem()
	_holding = true
	_holdTimer = 0.0


func _process(dt: float) -> void:
	super(dt)
	if _holding:
		_holdTimer += dt
		while _holdTimer >= 0.2 and _holding:
			_holdTimer -= 0.2
			_scheduleBuyItem()


func _scheduleBuyItem() -> void:
	if _buyAmount <= MAX_AMOUNT:
		_dAmount += 0.2
		_buyAmount += _dAmount
	if _factorAmount != 1:
		_buyAmount = floorf(_buyAmount)
	var amount := minf(_buyAmount, MAX_AMOUNT)
	var need := _factorAmount * amount * _price
	if _hotDeal:
		need = _factorAmount * _hotDeal.getDiscountPrice() * amount
	if float(LobbyModule.getInstance().getMyUserInfo().get("medal", 0)) >= need:
		MedalShopModule.getInstance().sendBuyMedalShopItemRequest(_id, int(_factorAmount * amount))
	else:
		var room := MedalShopModule._getRoomScene()
		if room:
			room.onQuickBuyItemFailed(MedalShopData.BUY_FAILED_NOT_ENOUGH_MEDAL, _id)
		_holding = false


func setIconScale(s: float) -> void:
	(ui("_imageIcon") as Control).scale = Vector2(s, s)


func _addTextPrice() -> void:
	var btn: Control = ui("_btnItem")
	_textPrice = TextWithIcon.create("", Utility.getNumberFont(), 25, "icon_medal.png")
	_textPrice.name = "_textPrice"
	btn.add_child(_textPrice)
	_textPrice.setIconScale(0.4)
	_textPrice.position = Vector2(btn.size.x * 0.5, btn.size.y * (1 - 0.22))
	_textPrice.setColor(COLOR_TEXTPRICE)
	_textPrice.enableOutline(Color.BLACK, 2)
	_textPrice.enableShadow(Color.BLACK, Vector2(0, 3))


func setAttDescription(att: String) -> void:
	_att = att
	ui("_txtATT").visible = false


func clearHotDeal() -> void:
	super()
	ui("_txtATT").visible = false


func addTextDiscountPrice(price: int) -> void:
	super(price)
	var btn: Control = ui("_btnItem")
	Utility._settings(_textPrice._text).font_size = 22
	_textPrice.position.x = btn.size.x * 0.72
	_textPrice.setIconScale(0.325)
	# the base sized the label to its text at 30 (anchor 0, 0.5 at x 10): a ccui.Text shrinks with its font, a Label
	# keeps the box and centres the smaller text in it, the strike line (placed on the text size) sat up left of the
	# price (PIS-2586). Resize to the new text, same left and centre y
	var centerY := _txtOldPrice.position.y + _txtOldPrice.size.y * 0.5 - 1  # y += 1
	Utility._settings(_txtOldPrice).font_size = 18
	_txtOldPrice.remove_meta(&"_defaultFontSize")
	TextUtils.fitTextWidth(_txtOldPrice, 50)
	_txtOldPrice.size = _txtOldPrice.get_minimum_size()
	_txtOldPrice.position.y = centerY - _txtOldPrice.size.y * 0.5
	if _txtLine:
		_txtLine.rotation_degrees = -30
		_txtLine.scale = Vector2(0.75, 0.75)
		var ts := _txtOldPrice.get_minimum_size()
		_txtLine.position = Vector2(ts.x * 0.35, ts.y * (1 - 0.45)) - _txtLine.size * 0.5


## only ends the deal (no countdown text) when it runs out
func setEndTimeSale(endTime: float) -> void:
	_endTimeSale = endTime
	_saleCountdown = endTime - TimeUtil.now() <= 60


func _setTextTimeSale(_remain: float) -> void:
	pass


func setButtonGold() -> void:
	_setButtonTexture("ui_btn_square_02.png")


func setButtonNormal() -> void:
	_setButtonTexture("ui_btn_square_01.png")


func setTipClickCallback(cb: Callable) -> void:
	_onTipClicked = cb


func showItemTip() -> void:
	pass


func hideItemTip(_immediately: bool = false) -> void:
	pass
