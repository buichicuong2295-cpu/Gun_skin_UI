## MemberShipRatingPopup — ported from src/game/member-ship/view/MemberShipRatingPopup.js
## (layout Ccs.MemberShipRatingPopup) The monthly rating result: "congratulations" (keep) / "what a pity" (down)
## title, the card and a note. (MemberShipModule.showRatingPopup uses MemberShipCongratPopup, as the JS; this one is
## opened by MemberShipRatingPopup.showPopup only.)
class_name MemberShipRatingPopup
extends PopupBehavior

var _type: int = MemberShipConstants.RATING.DOWN
var _txtDescription: HtmlText = null


static func showPopup(cardId: int, type: int) -> MemberShipRatingPopup:
	var popup := MemberShipRatingPopup.new()
	if not MemberShipModule._addPopup(popup, "MemberShipRatingPopup"):
		return null
	popup.setRatingType(type)
	popup.setCardId(cardId)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipRatingPopup)
	_initPopup()
	(ui("_btnPlay") as BaseButton).pressed.connect(hide_popup)
	_txtDescription = MemberShipUtils.html(ui("_txtDescription"))
	_nodes["_txtDescription"] = _txtDescription
	_localize()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _localize() -> void:
	(ui("_txtPlay") as Label).text = Localization.text("txt_accept")
	Utility.reloadImageTexture(ui("_imgTitle1"), "ChucMung_5.png")
	Utility.reloadImageTexture(ui("_imgTitle2"), "TiecQua_2.png")


func setRatingType(type: int) -> void:
	_type = type
	match type:
		MemberShipConstants.RATING.DOWN:
			(ui("_imgTitle1") as Control).visible = false
			(ui("_imgTitle2") as Control).visible = true
		MemberShipConstants.RATING.KEEP:
			(ui("_imgTitle1") as Control).visible = true
			(ui("_imgTitle2") as Control).visible = false


func setCardId(cardId: int) -> void:
	Utility.reloadImageTexture(ui("_imgCard"), "member_card_%d.png" % cardId)
	Utility.reloadImageTexture(ui("_imgIcon"), "member_icon_%d.png" % cardId)
	var cardName := Localization.text("txt_member_ship_card_" + str(cardId))
	var str_ := ""
	match _type:
		MemberShipConstants.RATING.DOWN:
			str_ = Localization.text("txt_member_notify_rank_down")
			if cardId == 0:
				str_ = Localization.text("txt_none_member_ship")
		MemberShipConstants.RATING.KEEP:
			str_ = Localization.text("txt_member_notify_rank_keep")
	str_ = "<font size=26 color=#FFFFFF outline=#562F1F,2>" + str_ + "</font>"
	str_ = str_.replace("{1}", "<font size=26 color=#FCCE00 outline=#562F1F,2>" + " " + cardName + "</font>")
	if _txtDescription:
		_txtDescription.setString(str_)
