## VipClaimCouponPopup — ported from src/game/lobby/ui/vip/VipClaimCouponPopup.js (layout Ccs.VipClaimCouponPopup)
## "Congratulations, you get": the gold VIP coupon (big icon, description, time left). Tap "claim": the popup flies
## (shrinking) to the given point if any, then the OK callback (the lobby opens the gold VIP popup) and it closes.
class_name VipClaimCouponPopup
extends PopupBehavior

var _yesFunc := Callable()
var _posFinishMoveTo = null  # Godot point in this popup, or null


static func show_(parent: Node = null, yesCallback := Callable()) -> VipClaimCouponPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := VipClaimCouponPopup.new()
	popup.name = "VipClaimCouponPopup"
	parent.add_child(popup)
	popup.setOkCallback(yesCallback)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.VipClaimCouponPopup)
	_initPopup(200)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_localize()
	var claim: Control = ui("_layoutClaim")
	claim.mouse_filter = Control.MOUSE_FILTER_STOP
	claim.gui_input.connect(_onTapRelease.bind(toClose))


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_congrat").to_upper()
	(ui("_txtNote") as Label).text = Localization.text("TXT_TITLE_REWARD")
	if hasUi("_txtClaim"):
		var c := ui("_txtClaim") as Label
		c.text = Localization.text(c.text)


func toClose() -> void:
	if _isHiding:
		return
	if _posFinishMoveTo != null:
		var img: Control = ui("_imgPopup")
		var target: Vector2 = img.get_parent().get_global_transform_with_canvas().affine_inverse() * _posFinishMoveTo
		var t := img.create_tween()
		t.tween_property(img, "position", target - img.pivot_offset, 0.35)
		t.parallel().tween_property(img, "scale", Vector2.ONE * 0.05, 0.35)
		t.tween_interval(0.5)
		t.tween_callback(onBtnOkClicked)
	else:
		onBtnOkClicked()


func setOkCallback(cb: Callable) -> void:
	_yesFunc = cb


func onBtnOkClicked() -> void:
	if _yesFunc.is_valid():
		var f := _yesFunc
		_yesFunc = Callable()
		f.call()
	_close()


## setPositionTo(global point): where the popup flies on claim (JS: the gold VIP tag of the user info)
func setPositionTo(globalPos: Vector2) -> void:
	_posFinishMoveTo = globalPos


## setGift(ItemGiftData): the item (200 x 200, no amount), its short description, the coupon's time left
func setGift(gift) -> void:
	var cell := ItemCell.create()
	cell.setID(gift.getID())
	cell.setAmount(gift.getAmount())
	cell.setItemSize(Vector2(200, 200))
	cell.getTxtAmount().visible = false
	ui("_gift").add_child(cell)
	var id: int = gift.getID()
	if id == ItemConstants.ITEM_ID.VIP_COUPON or id == ItemConstants.ITEM_ID.VIP_COUPON_GOLD:
		(ui("_txtDesc") as Label).text = getCouponDescriptionShort(id)
	else:
		var config := ItemsManager.getInstance().getItemConfig(id)
		if config:
			(ui("_txtDesc") as Label).text = config.getDescription()
	var remain := ui("_txtRemainTime") as Label
	remain.visible = false
	if gift.getID() == ItemConstants.ITEM_ID.VIP_COUPON_GOLD:
		var coupon = ItemVipCoupon.getInstance().getCouponById(ItemConstants.ITEM_ID.VIP_COUPON_GOLD)
		if coupon and coupon.getMinExpiredSec() > 0:
			remain.visible = true
			remain.text = ItemVipCoupon.getInstance().getItemRemainTimeString(ItemConstants.ITEM_ID.VIP_COUPON_GOLD, 0)


## ItemVipCouponConfigData.getDescriptionShort: "<off>% off <VIP name>"
static func getCouponDescriptionShort(id: int) -> String:
	var off := str(int(ItemVipCoupon.getInstance().getSaleOffPercent(id))) + "%"
	var vipName := VipUtils.getVipName(VipConstants.TYPE_GOLD) if id == ItemConstants.ITEM_ID.VIP_COUPON_GOLD else "VIP"
	return StrUtils.formatStr(Localization.text("txt_item_vip_coupon_description_short"), [off, vipName])
