## GiftVoucherWidget — ported from src/game/gift-voucher/view/GiftVoucherWidget.js (layout Ccs.GiftVoucherWidget)
## A voucher card: the type's frame, "+N%", "for a pack of <price>", the shop's icon (piggy bank), the time left or
## "not available" (mask). Tap: callback, else the inventory voucher tab selects it.
## Zero-size node, origin = the card centre (SIZE 290 x 160 for the grid).
class_name GiftVoucherWidget
extends BaseNode

const SIZE := Vector2(290, 160)

var _info: GiftVoucherManager.Info = null
var _delegateTabUI = null
var _callback := Callable()


static func create() -> GiftVoucherWidget:
	return GiftVoucherWidget.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GiftVoucherWidget)
	name = "GiftVoucherWidget"
	GameUtils.initPressableWidget(ui("_pnl"), _onPnlTouched)


func _onPnlTouched() -> void:
	if _callback.is_valid():
		_callback.call()
		return
	if _delegateTabUI != null and _delegateTabUI.has_method(&"isScrolling") and _delegateTabUI.isScrolling():
		return
	if _delegateTabUI != null and _delegateTabUI.has_method(&"selectVoucher"):
		_delegateTabUI.selectVoucher(getId())


func _setRich(n: String, s: String) -> void:
	var t = ui(n)
	if t is Label:
		t = HtmlText.createFromText(t, true)
	if t != null and t.has_method(&"setString"):
		t.setString(s)


func setInfo(info: GiftVoucherManager.Info, _idx: int = 0, delegate = null) -> void:
	_info = info
	if info == null:
		return
	_delegateTabUI = delegate
	(ui("_txtBonus") as Label).text = "+%d%%" % info.getBonusPercentage()
	var color := GiftVoucherManager.getVoucherColorByType(info.getType())
	var outline := GiftVoucherManager.getVoucherOutlineColorByType(info.getType())
	var txtPrice := "<font outline=%s,2 size=24 color=#ffffff>%s</font>" % [outline, MeowUtils.formatNumber(info.getPrice(), 15, false)]
	var desc := "<font size=22 color=%s>%s</font>" % [color, Localization.text("txt_gift_voucher_description")]
	_setRich("_txtDescription", desc.replace("{1}", " " + txtPrice))
	var available := info.isAvailable()
	var remain := ui("_txtRemainTime") as Label
	if available:
		remain.text = Localization.text("txt_remain") + ": " + InventoryUtils.second2Exp(info.getRemainTime())
	else:
		remain.text = Localization.text("not_yet_available")
	setAvailable(available)
	Utility.reloadImageTexture(ui("_imgVoucher"), GiftVoucherManager.getVoucherFileByType(info.getType()))
	syncIcon()


## the shop's icon (piggy bank: the event 15 icon)
func syncIcon() -> void:
	if _info and _info.getShopType() == ProtoEnum.common.ShopType.PiggyBank:
		Utility.reloadImageTexture(ui("_imgIconShopType"), "event15_icon.png")


func setCallback(cb: Callable) -> void: _callback = cb
func getInfo() -> GiftVoucherManager.Info: return _info
func setActive(v: bool) -> void: ui("_imgCheck").visible = v


func setChosen() -> void:
	ui("_imgGlow").visible = true
	ui("_imgCheck").visible = true
	ui("_imgMask").visible = false


func setDisabled() -> void:
	ui("_imgGlow").visible = false
	ui("_imgCheck").visible = false
	ui("_imgMask").visible = true


func setAvailable(v: bool) -> void:
	ui("_imgMask").visible = not v


func show_(delay: float) -> void:
	modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(self, "modulate:a", 1.0, 0.2)


func getId() -> int:
	return _info.getID() if _info else 0


func select(v: bool) -> void:
	ui("_imgGlow").visible = v


func setAsIconWithoutTime() -> void:
	ui("_imgFrameTime").visible = false
	ui("_imgMask").visible = false
