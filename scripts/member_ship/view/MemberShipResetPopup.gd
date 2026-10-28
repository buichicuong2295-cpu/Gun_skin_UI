## MemberShipResetPopup — ported from src/game/member-ship/view/MemberShipResetPopup.js (layout Ccs.MemberShipResetPopup)
## The monthly reset with gift vouchers: the card (grey without one), the rating note, the vouchers (GiftVoucherWidget,
## 2 per row; tap: its tooltip), "use now" (closes, then the piggy bank), "save to inventory" (the vouchers fly to the
## lobby's inventory button, then it closes), benefits (leveling popup). Subclass: MemberShipTakeVoucherPopup.
class_name MemberShipResetPopup
extends PopupBehavior

var _vouchers: Array = []  # GiftVoucherWidget
var _tooltip: GiftVoucherToolTip = null
var _txtNote: HtmlText = null
var _useNow := false


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipResetPopup)
	_initPopup()
	_tooltip = GiftVoucherToolTip.new(ui("_tooltip"))
	_txtNote = MemberShipUtils.html(ui("_txtNote"))
	_nodes["_txtNote"] = _txtNote
	_initState()
	_initEvents()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _initState() -> void:
	(ui("_tooltip") as CanvasItem).visible = false
	(ui("_txtVoucherNote") as Label).clip_text = false  # 2 lines of 20 px overflow the 56 px label (Cocos draws them)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_layoutBenefit"), _onLayoutBenefitPressed)
	GameUtils.initPressableWidget(ui("_layoutUse"), _onLayoutUseNowPressed)
	GameUtils.initPressableWidget(ui("_layoutSave"), _onLayoutSaveToInventoryPressed)


func _onLayoutBenefitPressed() -> void:
	MemberShipModule.getInstance().showLevelingPopup()


## hide, then (JS _onHide override) the hide callback and the piggy bank
func _onLayoutUseNowPressed() -> void:
	_useNow = true
	hide_popup()


func _onHide() -> void:
	super()
	if _useNow:
		ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func():
			Event15Manager.getInstance().showPopup())


func _onLayoutSaveToInventoryPressed() -> void:
	for n in ["_layoutUse", "_layoutSave"]:
		var c := ui(n) as CanvasItem
		c.create_tween().tween_property(c, "modulate:a", 0.0, 0.1)
	collectVouchers()


func setCardID(id: int) -> void:
	var imgCard := ui("_imgCard") as Control
	Utility.reloadImageTexture(imgCard, MemberShipUtils.getCardFile(id))
	Utility.reloadImageTexture(ui("_imgIcon"), MemberShipUtils.getCardIconFile(id))
	MemberShipUtils.alignCardIcon(ui("_imgIcon"), imgCard, id)
	GameUtils.setGrayScaleEnabled(imgCard, id <= 0)
	MemberShipUtils.applyCardEffect(imgCard, id)
	# the spine AFTER the grayscale (it walks the children of the card)
	MemberShipUtils.applyIconSpine(ui("_imgIcon"), id)


## setRatingType(cardId, type, previousCardId): previousCardId = the rank before the rating (DOWN_INSURED only)
func setRatingType(cardId: int, type: int, previousCardId: int = 0) -> void:
	setCardID(cardId)
	var text := MemberShipUtils.buildRatingText(cardId, type, previousCardId)
	(ui("_txtTitle") as Label).text = text["title"]
	_txtNote.setString(text["note"])
	(ui("_txtVoucherNote") as Label).text = text["voucherNote"]


## vouchers: GiftVoucherManager.Info[]
func setVouchers(vouchers: Array) -> void:
	var node := ui("_nodeVoucher") as Control
	for c in node.get_children():
		c.queue_free()
	_vouchers = []
	for voucher in vouchers:
		var widget := GiftVoucherWidget.create()
		node.add_child(widget)
		widget.setInfo(voucher)
		widget.scale = Vector2.ONE * 0.8
		widget.setCallback(func(): showVoucherInfo(widget))
		_vouchers.append(widget)
	_tooltip.setDelegate(self)
	EventUiUtils.layoutGrid(_vouchers, Vector2.ZERO, 211, 100, 2)


func getVoucherWidgets() -> Array:
	return _vouchers


func getTooltip() -> GiftVoucherToolTip:
	return _tooltip


## the vouchers fly (0.1 s apart) to the lobby's inventory button and shrink, then the popup closes
func collectVouchers() -> void:
	var lobby := ScreenMgr.getCurrScreen()
	if not (lobby is LobbyLayer):
		return
	_tooltip.hide_()
	var dtTime := 0.1
	var btnInventory := (lobby as LobbyLayer).ui("_btnInventory") as CanvasItem
	var node := ui("_nodeVoucher") as Control
	var pos: Vector2 = node.get_global_transform_with_canvas().affine_inverse() * btnInventory.get_global_transform_with_canvas().origin
	if btnInventory is Control:
		pos += node.get_global_transform_with_canvas().affine_inverse().basis_xform((btnInventory as Control).size * 0.5)
	for i in _vouchers.size():
		var v: Control = _vouchers[i]
		var t := v.create_tween()
		t.tween_interval(0.2 + dtTime * i)
		t.tween_property(v, "position", pos, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(v, "scale", Vector2.ONE * 0.3, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_callback(v.queue_free)
	get_tree().create_timer(_vouchers.size() * dtTime + 1).timeout.connect(func():
		if is_instance_valid(self):
			hide_popup())


func showVoucherInfo(voucher: GiftVoucherWidget) -> void:
	if voucher == null:
		_tooltip.hide_()
		return
	var info := voucher.getInfo()
	var tip := ui("_tooltip") as Control
	if info and info.getID() == _tooltip.getCurrentVoucherId():
		if _tooltip._isHiding:  # toggle
			_tooltip.show_()
		else:
			_tooltip.hide_()
		return
	var img := ui("_imgPopup") as Control
	var position_: Vector2 = img.get_global_transform_with_canvas().affine_inverse() * voucher.get_global_transform_with_canvas().origin
	_tooltip.setInfo(info, GiftVoucherToolTip.TYPE_PERCENTAGE)
	tip.position = position_ + Vector2(0, -40)
	_tooltip.show_()
	tip.visible = true
