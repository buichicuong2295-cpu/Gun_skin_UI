## MemberShipNotifyPopup — ported from src/game/member-ship/view/MemberShipNotifyPopup.js
## (layout Ccs.MemberShipNotifyPopup) A small membership notice: title, a note (HtmlText), an action button
## (base: "pay at least <cost> to become a member" -> the gold shop). Subclasses: MemberShipComingSoonPopup,
## MemberShipNotAvailablePopup override _localize / _onBtnActionClicked / _updateTextNote.
class_name MemberShipNotifyPopup
extends PopupBehavior

var _txtNote: HtmlText = null


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipNotifyPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnAction") as BaseButton).pressed.connect(_onBtnActionClicked)
	_txtNote = MemberShipUtils.html(ui("_txtNote"))
	_nodes["_txtNote"] = _txtNote
	_updateTextNote()
	_localize()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func getTextNote() -> HtmlText:
	return _txtNote


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_member_ship")
	(ui("_txtAction") as Label).text = Localization.text("txt_event_payment")
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_popup_tutorial)


func _onBtnActionClicked() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	hide_popup()


func _updateTextNote() -> void:
	var cost := MemberShipData.getInstance().getCost()
	var currencySymbol := str(GC.MARKET.get("currencySymbol", "$"))
	var string := "<font outline=#000000,1 shadow=#000000,1,-1 size=24 color=#ffffff> Hay nap it nhat <font color=#FCCE00> {1}</font> de tro thanh hoi vien </font>" \
		.replace("{1}", MemberShipBenefitIcon._num(cost) + currencySymbol)
	_txtNote.setString(string)
