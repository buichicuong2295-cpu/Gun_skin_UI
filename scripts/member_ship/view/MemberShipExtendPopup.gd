## MemberShipExtendPopup — ported from src/game/member-ship/view/MemberShipExtendPopup.js
## (layout Ccs.MemberShipExtendPopup) "Keep your card": the card below (the level the points fall to), the current
## card (points to pay to keep it this month / already relegated) and the next one (points to reach it), the points
## expiring and when; pay = MemberShipModule.goToPay (+ closes the main popup). Shown from the main popup's note /
## point bar and by the lobby at the end of the month (MemberShipModule.canShowExtendPopup).
class_name MemberShipExtendPopup
extends PopupBehavior

const POPUP_NAME := "MemberShipExtendPopup"

var _point1 := 0.0
var _point2 := 0.0
var _point3 := 0.0


## MemberShipExtendPopup.showPopup(hideBtnPayment)
static func showPopup(hideBtnPayment: bool = false, hideCallback := Callable()) -> MemberShipExtendPopup:
	var popup := MemberShipExtendPopup.new()
	if not MemberShipModule._addPopup(popup, POPUP_NAME):
		return null
	popup.setHideCallback(hideCallback)
	popup._updateData()
	popup.show_popup()
	if hideBtnPayment:
		popup.hideBtnPayment()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipExtendPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnPay") as BaseButton).pressed.connect(_onBtnPayClicked)


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _ready() -> void:
	super()
	MemberShipModule.getInstance().writeLogExtendPopup("MemberShipExtendPopupView")  # LOG_CONSTANTS PopupView


func _onBtnPayClicked() -> void:
	var module := MemberShipModule.getInstance()
	module.goToPay()
	module.writeLogExtendPopup("MemberShipExtendPopupClickPay")
	Event15Manager.getInstance().setPopupFromFeature("MemberShipExtend")  # LOG_CONSTANTS.FEATURE_ID.MEMBER_SHIP_EXTEND
	hide_popup()
	var popup = module.getPopup()
	if popup:
		popup.hide_popup()


func _onBtnDescriptionClicked() -> void:
	MemberShipModule.getInstance().showLevelingPopup()


func _html(n: String) -> HtmlText:
	var t := MemberShipUtils.html(ui(n))
	_nodes[n] = t
	return t


func getPoints() -> Array:
	return [_point1, _point2, _point3]


func _updateData() -> void:
	var data := MemberShipData.getInstance()
	var date := MemberShipUtils.localDate(data.getRatingTime())
	var day: int = date["day"]
	var month: int = date["month"]
	var dateStr := "%d/%d" % [day, month]
	var currentPoint := data.getCurrentPoint()
	var promotionPoint := data.getPromotionPoint()
	var relegationPoint := data.getRelegationPoint()
	var expirePoint := data.getExpirePoint()
	var cardId := data.getCurrentLevel()
	if not data.isHavingCard():
		cardId = 0
	var downLevel := data.getLevelByPoint(currentPoint)
	if downLevel == cardId:
		downLevel -= 1
	# dateExpireSoon.setMonth(month - 3)
	var expMonth: int = month - 3
	var expYear: int = date["year"]
	if expMonth < 1:
		expMonth += 12
		expYear -= 1
	var dateStrExpire := "%d/%d" % [expMonth, expYear]
	_point1 = relegationPoint - currentPoint
	_point2 = relegationPoint - currentPoint
	_point3 = promotionPoint - currentPoint
	_updateNodeInfo(ui("_nodePrevious"), ui("_imgCardPrevious"), ui("_imgIconPrevious"), _html("_txtPrevious"), downLevel, relegationPoint - currentPoint, month)
	_updateNodeInfo(ui("_nodeCurrent"), ui("_imgCardCurrent"), ui("_imgIconCurrent"), _html("_txtCurrent"), cardId, relegationPoint - currentPoint, month)
	_updateNodeInfo(ui("_nodeNext"), ui("_imgCardNext"), ui("_imgIconNext"), _html("_txtNext"), cardId + 1, promotionPoint - currentPoint - expirePoint, month)
	if cardId != 0:  # (no txt_member_ship_0: the name box is hidden)
		Utility.reloadImageTexture(ui("_imgCardName"), "txt_member_ship_%d.png" % cardId)
	var textNote := "<font size=22 color=#5C2714 >" + Localization.text("txt_member_expire_point") + "</font>"
	textNote = textNote \
		.replace("{1}", "<font outline=#562F1F,2 size=24 color=#FCCE00 > {1} </font>") \
		.replace("{2}", "<font outline=#562F1F,2 size=24 color=#FCCE00 > {2} </font>") \
		.replace("{3}", "<font outline=#562F1F,2 size=24 color=#FCCE00 > {3} </font>") \
		.replace("{1}", MeowUtils.formatNumber(expirePoint, 7, true) + "  " + "<img src=#member_ship_token.png scale=0.65>") \
		.replace("{2}", dateStrExpire) \
		.replace("{3}", dateStr)
	var note := _html("_txtNote")
	if note:
		note.setString(textNote)


func _updateNodeInfo(node: Control, card: Control, icon: Control, text: HtmlText, cardId: int, point: float, month: int) -> void:
	if cardId < 0:
		cardId = 0
	var maxLevel := MemberShipData.getInstance().getMaxCardLevel()
	if cardId > maxLevel:
		if node:
			node.visible = false
		return
	var pointStr := MeowUtils.formatNumber(point, 7, true) + "  " + "<img src=#member_ship_token.png scale=0.55>"
	Utility.reloadImageTexture(card, "member_card_black.png" if cardId == 0 else "member_card_%d.png" % cardId)
	if cardId != 0:  # (no member_icon_0: hidden below)
		Utility.reloadImageTexture(icon, "member_icon_%d.png" % cardId)
	if cardId == 0:
		card.scale = Vector2.ONE * 1.5
		icon.visible = false
	var string := ""
	if node == ui("_nodePrevious"):
		if cardId == 0:
			string = "<font size=22 color=#5C2714 >" + Localization.text("txt_member_ship_card_0") + "</font>"
		else:
			string = "<font size=22 color=#5C2714 >" + Localization.text("txt_member_ship_down_rank") + "</font>"
		if point <= 0 and cardId != 0 and text:
			text.visible = false
	elif node == ui("_nodeCurrent"):
		if cardId == 0:
			string = "<font size=22 color=#5C2714 >" + Localization.text("txt_member_ship_card_0") + "</font>"
			(ui("_nodePrevious") as Control).visible = false
			(ui("_imgNameBox") as Control).visible = false
			card.scale = Vector2.ONE * 1.8
		elif point <= 0:
			string = "<font size=24 color=#5C2714 >" + Localization.text("txt_had_relegation") + "</font>"
			string = string.replace("{1}", str(month))
		else:
			string = "<font size=24 color=#5C2714>" + Localization.text("txt_member_extend_point_1") + "</font>"
			string = string.replace("{1}", "<font outline=#562F1F,2 size=28 color=#FCCE00 > {1} </font>").replace("{1}", pointStr)
			string = string.replace("{2}", str(month))
	elif node == ui("_nodeNext"):
		if point <= 0:
			node.visible = false
		else:
			string = "<font size=20 color=#5C2714>" + Localization.text("txt_member_extend_point_2") + "</font>"
			string = string.replace("{1}", "<font outline=#562F1F,2 size=24 color=#FCCE00 > {1} </font>").replace("{1}", pointStr)
	if text:
		text.setString(string)


func hideBtnPayment() -> void:
	(ui("_btnPay") as Control).visible = false
