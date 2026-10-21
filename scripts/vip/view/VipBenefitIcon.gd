## VipBenefitIcon — ported from src/game/vip/view/VipBenefitIcon.js (layout Ccs.VipBenefitIcon)
## One benefit of a VIP pack: icon, name, value ("+10%", "-5%", "30 days"...); tap = the VIP popup's tip.
## Zero-size node, origin = the box centre (SIZE 200 x 60 for the layout).
class_name VipBenefitIcon
extends BaseNode

const SIZE := Vector2(200, 60)

var _data: VipData.Benefit = null
var _vipType := VipConstants.TYPE_NONE
var _tween: Tween = null


static func create() -> VipBenefitIcon:
	return VipBenefitIcon.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.VipBenefitIcon)
	name = "VipBenefitIcon"
	var box: Control = ui("_imgBox")
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_onBtnInfoClicked())


func setInfo(data: VipData.Benefit, type: int) -> void:
	if data == null:
		return
	_data = data
	_vipType = type
	_setIcon(data, type)
	_setBonus(data)


func getBenefit() -> VipData.Benefit:
	return _data


func _setIcon(data: VipData.Benefit, vipType: int) -> void:
	var name_ := ui("_txtBenefitName") as Label
	Utility._settings(name_).font_size = 17
	name_.text = VipUtils.getBenefitName(data.getType(), vipType)
	var icon: Control = ui("_imgIcon")
	Utility.reloadImageTexture(icon, VipUtils.getBenefitIcon(data.getType(), vipType))
	icon.pivot_offset = icon.size * 0.5
	icon.scale = Vector2.ONE
	EventUiUtils.fitMin(icon, 60, 60)


func _setBonus(data: VipData.Benefit) -> void:
	var type := data.getType()
	var isVipRoom := type in [VipConstants.BENEFIT_VIP_ROOM, VipConstants.BENEFIT_VIP_ROOM_ROYAL]
	var txt := ui("_txtBonus") as Label
	txt.text = VipUtils.formatBenefitBonus(data.getValue(), type)
	var maxW := 200.0 if isVipRoom else 90.0
	var w := txt.get_minimum_size().x
	txt.pivot_offset = txt.size * 0.5
	txt.scale = Vector2.ONE * (maxW / w if w > maxW else 1.0)
	# y = box height x (0.5 room / 0.73), Cocos y up: the label's vertical anchor
	var a := 1.0 - (0.5 if isVipRoom else 0.73)
	txt.anchor_top = a
	txt.anchor_bottom = a


func _onBtnInfoClicked() -> void:
	if _data == null:
		return
	var popup = VipManager.getInstance().getPopup()
	if popup and popup.has_method(&"showTip"):
		popup.showTip(_vipType, _data.getType(), -1, global_position + Vector2(0, 30))


## zoom in after delay
func show_(delay: float) -> void:
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	var s := scale
	scale = s * 0.5
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_property(self, "modulate:a", 1.0, 0.1)
	_tween.parallel().tween_property(self, "scale", s, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## a small bounce (ActionUtils.scalePopup)
func idle(delay: float) -> void:
	if _tween:
		_tween.kill()
	var s := scale
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_property(self, "scale", s * 1.1, 0.1)
	_tween.tween_property(self, "scale", s, 0.15)
