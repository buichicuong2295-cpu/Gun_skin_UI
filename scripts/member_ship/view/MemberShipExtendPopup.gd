## MemberShipExtendPopup — ported from src/game/member-ship/view/MemberShipExtendPopup.js
## (layout Ccs.MemberShipExtendPopup) "Keep your card": the rank below (the one the 3-month points fall to, else the
## rank right under by rank), the current rank (points to pay to keep it this month / already relegated) and the next
## one by rank (4-month points to reach it), the points expiring and when; pay = MemberShipModule.goToPay (+ closes the main popup). Shown from the main popup's note /
## point bar and by the lobby at the end of the month (MemberShipModule.canShowExtendPopup).
class_name MemberShipExtendPopup
extends PopupBehavior

const POPUP_NAME := "MemberShipExtendPopup"

var _point1 := 0.0  # the points to keep the rank (3 months)
var _point2 := 0.0
var _point3 := 0.0  # the points to reach the next rank (4 months)
var _previousCardScale := 1.0
var _currentCardScale := 1.0
var _nextCardScale := 1.0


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
	_previousCardScale = (ui("_imgCardPrevious") as Control).scale.x
	_currentCardScale = (ui("_imgCardCurrent") as Control).scale.x
	_nextCardScale = (ui("_imgCardNext") as Control).scale.x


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
	var point3M := data.getPoint3M()
	var point4M := data.getPoint4M()
	var promotionPoint := data.getPromotionPoint()
	var relegationPoint := data.getRelegationPoint()
	var expirePoint := data.getExpirePoint()
	var NA := MemberShipConstants.MEMBER_ID.NOT_AVAILABLE
	var cardId := data.getCurrentMemberId()
	if not data.isHavingCard():
		cardId = NA
	var downCardId := data.getMemberIdByPoint(point3M)
	# the points still keep the rank: the rank lost is the one right under by rank
	if downCardId == cardId:
		downCardId = data.getPreviousMemberId(cardId)
	# dateExpireSoon.setMonth(month - 4)
	var expMonth: int = month - 4
	var expYear: int = date["year"]
	if expMonth < 1:
		expMonth += 12
		expYear -= 1
	var dateStrExpire := "%d/%d" % [expMonth, expYear]
	var pointsToMaintain := relegationPoint - point3M
	var pointsToPromote := promotionPoint - point4M
	_point1 = pointsToMaintain
	_point2 = pointsToMaintain
	_point3 = pointsToPromote
	var hasCard := cardId > NA
	(ui("_nodePrevious") as Control).visible = hasCard
	(ui("_imgNameBox") as Control).visible = hasCard
	_updatePreviousRank(downCardId, pointsToMaintain)
	_updateCurrentRank(cardId, pointsToMaintain, month)
	_updateNextRank(data.getNextMemberId(cardId), pointsToPromote)
	if hasCard:  # (no txt_member_ship_0: the name box is hidden)
		Utility.reloadImageTexture(ui("_imgCardName"), MemberShipUtils.getCardNameFile(cardId))
	var textNote := Localization.text("txt_member_expire_point") \
		.replace("{1}", _buildPointText(expirePoint, 24, 0.65)) \
		.replace("{2}", MemberShipUtils.highlighted(dateStrExpire, 24)) \
		.replace("{3}", MemberShipUtils.highlighted(dateStr, 24))
	var note := _html("_txtNote")
	if note:
		note.setString(MemberShipUtils.font(textNote, {"size": 22, "color": "#5C2714"}))


func _updatePreviousRank(cardId: int, pointsToMaintain: float) -> void:
	var NA := MemberShipConstants.MEMBER_ID.NOT_AVAILABLE
	cardId = maxi(cardId, NA)
	_updateCardAppearance(ui("_imgCardPrevious"), ui("_imgIconPrevious"), cardId, _previousCardScale)
	var hasCard := cardId != NA
	var text := _html("_txtPrevious")
	if text == null:
		return
	text.visible = not hasCard or pointsToMaintain > 0
	text.setString(MemberShipUtils.font(Localization.text("txt_member_ship_down_rank" if hasCard else "txt_member_ship_card_0"),
		{"size": 22, "color": "#5C2714"}))


func _updateCurrentRank(cardId: int, pointsToMaintain: float, month: int) -> void:
	var NA := MemberShipConstants.MEMBER_ID.NOT_AVAILABLE
	cardId = maxi(cardId, NA)
	_updateCardAppearance(ui("_imgCardCurrent"), ui("_imgIconCurrent"), cardId, _currentCardScale)
	var text := ""
	var fontSize := 24
	if cardId == NA:
		text = Localization.text("txt_member_ship_card_0")
		fontSize = 22
		(ui("_imgCardCurrent") as Control).scale = Vector2.ONE * 1.8
	elif pointsToMaintain <= 0:
		text = Localization.text("txt_had_relegation").replace("{1}", str(month))
	else:
		text = Localization.text("txt_member_extend_point_1") \
			.replace("{1}", _buildPointText(pointsToMaintain, 28, 0.55)) \
			.replace("{2}", str(month))
	var t := _html("_txtCurrent")
	if t:
		t.setString(MemberShipUtils.font(text, {"size": fontSize, "color": "#5C2714"}))


func _updateNextRank(cardId: int, pointsToPromote: float) -> void:
	var NA := MemberShipConstants.MEMBER_ID.NOT_AVAILABLE
	cardId = maxi(cardId, NA)
	var showNextRank := cardId != NA and pointsToPromote > 0
	(ui("_nodeNext") as Control).visible = showNextRank
	if not showNextRank:
		return
	_updateCardAppearance(ui("_imgCardNext"), ui("_imgIconNext"), cardId, _nextCardScale)
	var text := Localization.text("txt_member_extend_point_2").replace("{1}", _buildPointText(pointsToPromote, 24, 0.55))
	var t := _html("_txtNext")
	if t:
		t.setString(MemberShipUtils.font(text, {"size": 20, "color": "#5C2714"}))


## the black card for no rank (this popup only)
func _updateCardAppearance(card: Control, icon: Control, cardId: int, defaultScale: float) -> void:
	var hasCard := cardId != MemberShipConstants.MEMBER_ID.NOT_AVAILABLE
	Utility.reloadImageTexture(card, MemberShipUtils.getCardFile(cardId) if hasCard else "member_card_black.png")
	if hasCard:  # (no member_icon_0: hidden below)
		Utility.reloadImageTexture(icon, MemberShipUtils.getCardIconFile(cardId))
	MemberShipUtils.alignCardIcon(icon, card, cardId)
	MemberShipUtils.applyCardEffect(card, cardId)
	MemberShipUtils.applyIconSpine(icon, cardId)
	card.scale = Vector2.ONE * (defaultScale if hasCard else 1.5)
	icon.visible = hasCard


func _buildPointText(point: float, fontSize: int, iconScale: float) -> String:
	return MemberShipUtils.highlighted(MeowUtils.formatNumber(point, 7, true) + "  " + MemberShipUtils.img("member_ship_token.png", iconScale), fontSize)


func hideBtnPayment() -> void:
	(ui("_btnPay") as Control).visible = false
