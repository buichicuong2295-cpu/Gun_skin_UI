## MemberShipBenefitContainer — ported from src/game/member-ship/view/MemberShipBenefitContainer.js
## (layout Ccs.MemberShipBenefitContainer) The quest layer's membership box: the card's frame (grey without a card)
## and the benefit note (REFRESH_QUEST: "+N quest refreshes"); tap: the membership popup.
## Zero-size node, origin = the box's anchor point.
class_name MemberShipBenefitContainer
extends BaseNode


static func create() -> MemberShipBenefitContainer:
	return MemberShipBenefitContainer.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipBenefitContainer)
	name = "MemberShipBenefitContainer"
	var box := ui("_imgBox") as Control
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			MemberShipModule.getInstance().showPopup())


func setBenefitID(id: int) -> void:
	var text := ""
	var data := MemberShipData.getInstance()
	var currentLevel := data.getCurrentLevel()
	var boxFile := "frame_member_ship_profile_1.png" if currentLevel <= 0 else "frame_member_ship_profile_%d.png" % currentLevel
	var box := ui("_imgBox") as Control
	UIUtils.loadTexture(box, boxFile)
	var txtBenefit := ui("_txtBenefit") as Label
	if data.isHavingCard():
		GameUtils.setGrayScaleEnabled(box, false)
		Utility.setTextColor(txtBenefit, Color("#FFFF00"))
		Utility.setOutline(txtBenefit, Color("#9B2906"), 2)
	else:
		GameUtils.setGrayScaleEnabled(box, true)
		Utility.setTextColor(txtBenefit, Color.WHITE)
		Utility.setOutline(txtBenefit, Color.BLACK, 2)
	if id == MemberShipConstants.BENEFIT.REFRESH_QUEST:
		text = Localization.text("txt_member_buff_quest").replace("{num}", MemberShipBenefitIcon._num(data.getCurrentBenefitBuff(id)))
	(ui("_txtNote") as Label).text = text


func getHeight() -> float:
	return (ui("_imgBox") as Control).size.y
