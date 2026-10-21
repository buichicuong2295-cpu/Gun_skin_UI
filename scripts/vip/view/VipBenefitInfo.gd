## VipBenefitInfo — ported from src/game/vip/view/VipBenefitInfo.js (layout Ccs.VipBenefitInfo)
## The tip under a benefit of the VIP popup: what the benefit does (value), the HUD frame's attributes or the
## coupon's description. Zero-size node, origin = the tip's top centre.
class_name VipBenefitInfo
extends BaseNode

var _tween: Tween = null


static func create() -> VipBenefitInfo:
	return VipBenefitInfo.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.VipBenefitInfo)
	name = "VipBenefitInfo"


func _setText(s: String, fontSize: int) -> void:
	var t = ui("_txtInfo")
	if t is Label:
		Utility._settings(t).font_size = fontSize
		t.text = s
	elif t != null and t.has_method(&"setString"):
		t.setString(s)


func setInfo(vipType: int, benefitType: int) -> void:
	var pack := VipData.getInstance().getPack(vipType)
	if pack == null:
		return
	var benefit := pack.getBenefit(benefitType)
	if benefit == null:
		return
	var str_ := ""
	var size := 18
	var txtValue := VipUtils._num(benefit.getValue())
	match benefitType:
		VipConstants.BENEFIT_PAYMENT_BONUS, VipConstants.BENEFIT_QUEST_BONUS, VipConstants.BENEFIT_SHELL_BONUS:
			str_ = Localization.text("txt_vip_benefit_info_%d" % benefitType).replace("@num@", txtValue + "%")
		VipConstants.BENEFIT_SUPER_MODE_BOOSTER:
			str_ = Localization.text("txt_vip_benefit_info_%d" % benefitType).replace("@num@", txtValue)
		VipConstants.BENEFIT_AVATAR_FRAME:
			size = 24
			var config = ItemsManager.getInstance().getItemConfig(VipUtils.getAvatarHudIdWithVipType(vipType))
			if config and config.getAttributes().size() > 0 and config.has_method(&"getAttributesDescription"):
				str_ = config.getAttributesDescription()
		VipConstants.BENEFIT_VIP_COUPON:
			size = 24
			var config2 = ItemsManager.getInstance().getItemConfig(ItemConstants.ITEM_ID.VIP_COUPON)
			if config2:
				str_ = config2.getDescription()
	_setText(str_, size)


func show_(vipType: int, benefitType: int, autoHideTime: float = -1) -> void:
	setInfo(vipType, benefitType)
	visible = true
	modulate.a = 0.0
	scale = Vector2.ONE * 0.7
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_tween.tween_property(self, "scale", Vector2.ONE * 1.1, 0.15)
	_tween.chain().tween_property(self, "scale", Vector2.ONE, 0.15)
	if autoHideTime > 0:
		_tween.chain().tween_interval(autoHideTime)
		_tween.chain().tween_callback(hide_)


func hide_() -> float:
	if not visible:
		return 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.tween_property(self, "scale", Vector2.ONE * 1.1, 0.15)
	_tween.chain().tween_property(self, "scale", Vector2.ONE * 0.7, 0.15)
	_tween.chain().tween_callback(func(): visible = false)
	return 0.3
