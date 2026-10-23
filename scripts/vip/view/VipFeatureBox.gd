## VipFeatureBox — ported from src/game/vip/view/VipFeatureBox.js (layout Ccs.VipFeatureBox)
## "VIP benefit" box of a feature (quest bonus...): VipIconFeature at the left, the benefit note;
## tap = VipManager.showPopup(). Zero-size node, origin = the box centre.
class_name VipFeatureBox
extends BaseNode

var _iconFeature: VipIconFeature = null


static func create() -> VipFeatureBox:
	return VipFeatureBox.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.VipFeatureBox)
	name = "VipFeatureBox"
	_initIconFeature()
	_initStates()
	_localize()


func _localize() -> void:
	(ui("_txtVip") as Label).text = Localization.text("txt_vip_benefit")


func _initIconFeature() -> void:
	var box: Control = ui("_imgBox")
	_iconFeature = VipIconFeature.create()
	_iconFeature.scale = Vector2.ONE * 0.65
	_iconFeature.position = Vector2(box.size.x * 0.175, box.size.y * (1 - 0.52))
	box.add_child(_iconFeature)


func _initStates() -> void:
	var box: Control = ui("_imgBox")
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.pivot_offset = box.size * 0.5
	box.gui_input.connect(_onBoxTouched)


func _onBoxTouched(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var box: Control = ui("_imgBox")
	if e.pressed:
		box.scale = Vector2.ONE * 0.975
	else:
		box.scale = Vector2.ONE
		if Rect2(Vector2.ZERO, box.size).has_point(e.position):
			VipManager.getInstance().showPopup()


func setType(type: int) -> void:
	var txtNote: Label = ui("_txtNote")
	var txt := ""
	if type == VipConstants.BENEFIT_NONE:
		txt = Localization.text("txt_vip_note")
		Utility._settings(txtNote).font_size = 23
		txtNote.remove_meta(&"_defaultFontSize")
	else:
		txt = Localization.text("txt_vip_benefit_info_" + str(type)).replace("@num@",
			VipUtils._num(VipData.getInstance().getVipBenefitBonus(type)) + "%")
	txtNote.text = txt
	TextUtils.adjustFontSizeWithArea(txtNote, Vector2(280, 70))
