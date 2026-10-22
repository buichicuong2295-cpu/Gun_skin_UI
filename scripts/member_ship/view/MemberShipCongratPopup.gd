## MemberShipCongratPopup — ported from src/game/member-ship/view/MemberShipCongratPopup.js
## (layout Ccs.MemberShipCongratPopup) A card and its benefits with a note: unlocked (setCongrat), the monthly rating
## result (setRatingType: down / keep) or a trial card (setTrial). Closing it opens the main popup.
## TODO: EffectConfetti on setCongrat (the effect is not ported).
class_name MemberShipCongratPopup
extends PopupBehavior

const BENEFIT_DY := 70.0

var _benefits: Array = []  # MemberShipBenefitMilestone
var _txtNote: HtmlText = null
var _cardId := -1


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipCongratPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnOk") as BaseButton).pressed.connect(_onBtnOk)
	_txtNote = MemberShipUtils.html(ui("_txtNote"))
	_nodes["_txtNote"] = _txtNote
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
	Utility.reloadImageTexture(ui("_imgCard"), "member_card_%d.png" % id)
	Utility.reloadImageTexture(ui("_imgIcon"), "member_icon_%d.png" % id)
	syncBenefits(id)


func setCongrat(id: int) -> void:
	setCardID(id)
	var string := "<font outline=#3E3A9A,2 size=24 color=#ffffff>" + Localization.text("txt_member_ship_unlock") + "</font>"
	string = string.replace("{1}", "<font outline=#562F1F,2 size=26 color=#FCCE00> " + Localization.text("txt_member_ship_card_" + str(id)) + "</font>")
	_txtNote.setString(string)
	# TODO: this._effectConfetti.run()


func setRatingType(cardId: int, type: int) -> void:
	setCardID(cardId)
	var cardName := Localization.text("txt_member_ship_card_" + str(cardId))
	var str_ := ""
	var title := ui("_txtTitle") as Label
	match type:
		MemberShipConstants.RATING.DOWN:
			str_ = Localization.text("txt_member_notify_rank_down")
			if cardId == 0:
				str_ = Localization.text("txt_none_member_ship")
			title.text = Localization.text("txt_what_a_pity")
		MemberShipConstants.RATING.KEEP:
			str_ = Localization.text("txt_member_notify_rank_keep")
			title.text = Localization.text("txt_congrat")
	str_ = "<font size=23 color=#FFFFFF outline=#562F1F,2>" + str_ + "</font>"
	str_ = str_.replace("{1}", "<font size=25 color=#FCCE00 outline=#562F1F,2>" + " " + cardName + "</font>")
	_txtNote.setString(str_)


func setTrial(id: int) -> void:
	setCardID(id)
	var string := "<font outline=#3E3A9A,2 size=24 color=#ffffff>" + Localization.text("txt_member_trial") + "</font>"
	string = string.replace("{1}", "<font outline=#562F1F,2 size=26 color=#FCCE00> " + Localization.text("txt_member_ship_card_" + str(id)) + "</font>")
	_txtNote.setString(string)


func syncBenefits(id: int) -> void:
	var cardInfo := MemberShipData.getInstance().getMemberShipCardInfo(id)
	var benefits := cardInfo.getTotalBenefits() if cardInfo else []
	_benefits = MemberShipUtils.fillBenefitList(ui("_scrollView"), benefits, BENEFIT_DY, 5)


func _onHideDone() -> void:
	super()
	MemberShipModule.getInstance().showPopup()
