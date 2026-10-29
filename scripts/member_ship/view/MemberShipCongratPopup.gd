## MemberShipCongratPopup — ported from src/game/member-ship/view/MemberShipCongratPopup.js
## (layout Ccs.MemberShipCongratPopup) A card and its benefits with a note: unlocked (setCongrat), the monthly rating
## result (setRatingType: down / down insured / keep, MemberShipUtils.buildRatingText). Closing it opens the main
## popup.
## EffectConfetti runs on setCongrat.
class_name MemberShipCongratPopup
extends PopupBehavior

const BENEFIT_DY := 70.0

var _benefits: Array = []  # MemberShipBenefitMilestone
var _txtNote: HtmlText = null
var _cardId := -1
var _effectConfetti: EffectConfetti = null


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipCongratPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnOk") as BaseButton).pressed.connect(_onBtnOk)
	_txtNote = MemberShipUtils.html(ui("_txtNote"))
	_nodes["_txtNote"] = _txtNote
	_effectConfetti = EffectConfetti.create()  # _initConfetti
	add_child(_effectConfetti)
	_localize()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _localize() -> void:
	(ui("_txtOk") as Label).text = Localization.text("txt_ok")
	(ui("_txtTitle") as Label).text = Localization.text("txt_congrat")
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_congrat)


func _onBtnOk() -> void:
	hide_popup()


func getBenefits() -> Array:
	return _benefits


func getTextNote() -> HtmlText:
	return _txtNote


func getCardId() -> int:
	return _cardId


func setCardID(id: int) -> void:
	_cardId = id
	Utility.reloadImageTexture(ui("_imgCard"), MemberShipUtils.getCardFile(id))
	Utility.reloadImageTexture(ui("_imgIcon"), MemberShipUtils.getCardIconFile(id))
	MemberShipUtils.alignCardIcon(ui("_imgIcon"), ui("_imgCard"), id)
	MemberShipUtils.applyCardEffect(ui("_imgCard"), id)
	MemberShipUtils.applyIconSpine(ui("_imgIcon"), id)
	syncBenefits(id)


func setCongrat(id: int) -> void:
	setCardID(id)
	var string := "<font outline=#3E3A9A,2 size=24 color=#ffffff>" + Localization.text("txt_member_ship_unlock") + "</font>"
	string = string.replace("{1}", "<font outline=#562F1F,2 size=26 color=#FCCE00> " + Localization.text("txt_member_ship_card_" + str(id)) + "</font>")
	_txtNote.setString(string)
	_effectConfetti.run()


## setRatingType(cardId, type, previousCardId): previousCardId = the rank before the rating (DOWN_INSURED only);
## this popup has no place for the voucher note
func setRatingType(cardId: int, type: int, previousCardId: int = 0) -> void:
	setCardID(cardId)
	var text := MemberShipUtils.buildRatingText(cardId, type, previousCardId)
	(ui("_txtTitle") as Label).text = text["title"]
	_txtNote.setString(text["note"])


func syncBenefits(id: int) -> void:
	var cardInfo := MemberShipData.getInstance().getMemberShipCardInfo(id)
	var benefits := cardInfo.getTotalBenefits() if cardInfo else []
	_benefits = MemberShipUtils.fillBenefitList(ui("_scrollView"), benefits, BENEFIT_DY, 5)


func _onHideDone() -> void:
	super()
	MemberShipModule.getInstance().showPopup()
