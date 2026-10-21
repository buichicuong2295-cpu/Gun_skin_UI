## MemberShipTakeVoucherPopup — ported from src/game/member-ship/view/MemberShipResetPopup.js (MemberShipTakeVoucherPopup)
## The vouchers handed out before the monthly reset (MEMBER_SHIP_VOUCHERS_LIST): "the rating resets in N days".
class_name MemberShipTakeVoucherPopup
extends MemberShipResetPopup


func _ready() -> void:
	super()
	_syncTextInfo()


func _syncTextInfo() -> void:
	var now := Time.get_datetime_dict_from_system()
	var lastDayOfMonth := MemberShipModule._daysInMonth(int(now["year"]), int(now["month"]))
	var remainDay := lastDayOfMonth - int(now["day"])
	var strNote := Localization.text("txt_membership_reset_soon")
	strNote = "<font size=23 color=#FFFFFF outline=#562F1F,2>" + strNote + "</font>"
	strNote = strNote.replace("{num}", "<font size=25 color=#FCCE00 outline=#562F1F,2>" + " " + str(remainDay) + "</font>")
	_txtNote.setString(strNote)
	(ui("_txtTitle") as Label).text = Localization.text("txt_member_ship")


func setCardID(id: int) -> void:
	super(id)
	var note := ui("_txtVoucherNote") as Label
	note.text = Localization.text("txt_gift_voucher_reward_3" if id <= 0 else "txt_gift_voucher_reward_2")
