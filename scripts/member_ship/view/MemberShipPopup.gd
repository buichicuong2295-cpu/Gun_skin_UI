## MemberShipPopup — ported from src/game/member-ship/view/MemberShipPopup.js (layout Ccs.MemberShipPopup)
## The membership popup: the card's header (card, icon, name, active / not active), the point bar to the next card
## (MemberShipPaymentMilestone), the note (points to reach by the rating date; tap: the extend popup), the current
## card's benefits (MemberShipBenefitMilestone rows in a ScrollList), pay (MemberShipModule.goToPay), info (leveling
## popup), help (tutorial popup). MemberShipModule.showPopup opens it.
class_name MemberShipPopup
extends PopupBehavior

const BENEFIT_DY := 70.0

var _benefitMilestones: Array = []
var _paymentMilestone: MemberShipPaymentMilestone = null
var _txtNote: HtmlText = null


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipPopup)
	_initPopup()
	_initState()
	_initEvents()
	_createHTMLTexts()
	_localize()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _localize() -> void:
	var txtPay := ui("_txtPay") as Label
	txtPay.text = Localization.text("shop_title_pay_now")
	(ui("_txtInfo") as Label).text = Localization.text("txt_member_ship_info")
	(ui("_txtBenefit") as Label).text = "- " + Localization.text("txt_benefit") + " -"
	TextUtils.fitTextWidth(txtPay, (ui("_btnPay") as Control).size.x)
	Utility.reloadImageTexture(ui("_imgTitle"), "txt_member_ship.png")
	Utility.reloadImageTexture(ui("_imgBenefit"), "txt_member_ship_benefit.png")
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_popup_body)


func _initState() -> void:
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_imgPopupHeader") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _initEvents() -> void:
	(ui("_btnPay") as BaseButton).pressed.connect(_onBtnPayClicked)
	(ui("_btnInfo") as BaseButton).pressed.connect(_onBtnInfoClicked)
	(ui("_btnHelp") as BaseButton).pressed.connect(_onBtnHelpClicked)
	GameUtils.initPressableWidget(ui("_layoutNote"), func(): MemberShipExtendPopup.showPopup(false))


func _createHTMLTexts() -> void:
	_txtNote = MemberShipUtils.html(ui("_txtNote"))
	_nodes["_txtNote"] = _txtNote


func _ready() -> void:
	super()
	_addPaymentMilestone()
	_syncData()
	MemberShipModule.getInstance().setPopup(self)


func _exit_tree() -> void:
	if MemberShipModule.getInstance().getPopup() == self:
		MemberShipModule.getInstance().setPopup(null)


func _addPaymentMilestone() -> void:
	var header := ui("_imgPopupHeader") as Control
	_paymentMilestone = MemberShipPaymentMilestone.create()
	header.add_child(_paymentMilestone)
	_paymentMilestone.position = UIUtils.cocosToLocal(header, Vector2(header.size.x * 0.5, header.size.y * 0.26))


func getPaymentMilestone() -> MemberShipPaymentMilestone:
	return _paymentMilestone


func getBenefitMilestones() -> Array:
	return _benefitMilestones


func getTextNote() -> HtmlText:
	return _txtNote


func _onBtnPayClicked() -> void:
	MemberShipModule.getInstance().goToPay()
	hide_popup()
	# TODO: LogUtils.logPaymentAction(MEMBER_SHIP, CLICK)


func _onBtnInfoClicked() -> void:
	MemberShipModule.getInstance().showLevelingPopup()


func _onBtnHelpClicked() -> void:
	MemberShipTutorialPopup.showPopup()


func _syncData() -> void:
	var data := MemberShipData.getInstance()
	var currentCard := data.getCurrentMemberShipCardInfo()
	setRemainTime(data.getRemainTime(), data.getExpireTime())
	setCardInfo(data.getCurrentMemberId())
	setBenefits(currentCard.getTotalBenefits() if currentCard else [])
	setRatingTime(data.getRatingTime())


## the note: the points still to collect by the rating date (no promotion: the rating date only)
func setRatingTime(time: float) -> void:
	var data := MemberShipData.getInstance()
	var format := Localization.text("txt_member_ship_note")
	var d := MemberShipUtils.localDate(time)
	var dateStr := "%d/%d/%d" % [d["day"], d["month"], d["year"]]
	var point4M := data.getPoint4M()
	var promotionPoint := data.getPromotionPoint()
	var pointsToNextRank := MeowUtils.formatNumber(promotionPoint - point4M, 7, true)
	var fontSize := 21  # (VN; JS: 18 es / pt, 20 en, 17 tw / cn)
	var text := ""
	var textFontSize := 0
	if promotionPoint > 0:
		text = format \
			.replace("{1}", MemberShipUtils.highlighted(pointsToNextRank + " " + Localization.text("txt_member_point"), fontSize)) \
			.replace("{2}", MemberShipUtils.highlighted(dateStr, fontSize))
		textFontSize = fontSize
	else:
		text = Localization.text("txt_member_ship_note_1").replace("{1}", MemberShipUtils.highlighted(dateStr, 26))
		textFontSize = 24
	if _txtNote:
		_txtNote.setString(MemberShipUtils.font(text + "  " + MemberShipUtils.img("icon_explore.png"),
			{"size": textFontSize, "color": "#e89a5c"}))


func setCardInfo(memberId: int) -> void:
	var cardIcon: String = MemberShipModule.getInstance().getCurrentCardIcon()["normalIcon"]
	var imgCard := ui("_imgCard") as Control
	Utility.reloadImageTexture(ui("_imgCardName"), MemberShipUtils.getCardNameFile(memberId))
	Utility.reloadImageTexture(imgCard, MemberShipUtils.getCardFile(memberId))
	MemberShipUtils.applyCardEffect(imgCard, memberId)
	Utility.reloadImageTexture(ui("_imgIcon"), cardIcon)
	UIUtils.loadTexture(ui("_imgPopupHeader"), MemberShipUtils.getPopupFile(memberId))
	match memberId:
		MemberShipConstants.MEMBER_ID.CA_HO:
			MemberShipUtils.alignCardIcon(ui("_imgIcon"), imgCard, memberId)
		4:
			UIUtils.setCocosPosition(ui("_imgIcon"), Vector2(imgCard.size.x * 0.5, imgCard.size.y * 0.5))
		_:
			UIUtils.setCocosPosition(ui("_imgIcon"), Vector2(imgCard.size.x * 0.5, imgCard.size.y * 0.5628))
	# the icon follows the current rank (getCurrentCardIcon), the spine too
	MemberShipUtils.applyIconSpine(ui("_imgIcon"), MemberShipData.getInstance().getCurrentMemberId())


func setRemainTime(remainTime: float, _expireTime: float) -> void:
	var txt := ui("_txtRemainTime") as Label
	if remainTime > 0:
		Utility.setTextColor(txt, Color("#9FFF75"))
		txt.text = Localization.text("txt_feature_actived")
	else:
		Utility.setTextColor(txt, Color("#f12020"))
		txt.text = Localization.text("txt_feature_deactived")


func setBenefits(benefits: Array) -> void:
	_benefitMilestones = MemberShipUtils.fillBenefitList(ui("_scrollViewBenefit"), benefits, BENEFIT_DY, 5)
