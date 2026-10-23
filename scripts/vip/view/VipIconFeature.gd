## VipIconFeature — ported from src/game/vip/view/VipIconFeature.js (layout Ccs.VipIconFeature)
## The VIP pack icon of a feature box: small icon, time left when VIP, else lock + shadow; bonus tag (setInfo /
## setPack); tap = VipManager.showPopup(type). Zero-size node, origin = the panel centre.
## ShaderUtils.lightSweep (native only) is not ported.
class_name VipIconFeature
extends BaseNode

var _vipType := VipConstants.TYPE_NONE
var _endTime := 0.0


static func create() -> VipIconFeature:
	return VipIconFeature.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.VipIconFeature)
	name = "VipIconFeature"
	set_process(false)
	ui("_imgTag").visible = false
	var pnl: Control = ui("_imgPnl")
	pnl.mouse_filter = Control.MOUSE_FILTER_STOP
	pnl.gui_input.connect(_onTouch)
	_syncData()


func _onTouch(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var pnl: Control = ui("_imgPnl")
	pnl.pivot_offset = pnl.size * 0.5
	if e.pressed:
		pnl.scale = Vector2.ONE * 0.96
	else:
		pnl.scale = Vector2.ONE
		if Rect2(Vector2.ZERO, pnl.size).has_point(e.position):
			VipManager.getInstance().showPopup(_vipType)


func _syncData() -> void:
	var data := VipData.getInstance()
	var pack := data.getPackShowFeature()
	var hasVip := data.hasVip()
	ui("_imgShadow").visible = not hasVip
	ui("_imgBoxTime").visible = hasVip
	ui("_imgLock").visible = not hasVip
	if pack:
		_vipType = pack.getType()
		if hasVip:
			_setEndTime(pack.getExpireTime() * 0.001)
		Utility.reloadImageTexture(ui("_imgIcon"), VipUtils.getVipIconSmall(pack.getType()))


## +10 s: the info is asked again once it ran out
func _setEndTime(endTime: float) -> void:
	_endTime = endTime + 10
	var remain := _endTime - Time.get_unix_time_from_system()
	if remain <= 86400:
		set_process(true)
	else:
		_setTextTime(remain)


func _setTextTime(remain: float) -> void:
	(ui("_txtTimeLeft") as Label).text = TimeUtil.formatCountdownTime(remain)


func _process(_dt: float) -> void:
	var remain := _endTime - Time.get_unix_time_from_system()
	if remain > 0:
		_setTextTime(remain)
	else:
		setLock()
		set_process(false)


func setLock() -> void:
	ui("_imgLock").visible = true
	ui("_imgShadow").visible = true
	ui("_imgTagShadow").visible = true
	ui("_imgBoxTime").visible = false


## the bonus of a benefit in the tag (shown for PAYMENT_BONUS only)
func setInfo(benefitType: int) -> void:
	var value := VipData.getInstance().getVipBenefitBonus(benefitType)
	var txt: Label = ui("_txtBonus")
	txt.text = VipUtils.formatBenefitBonus(value, benefitType)
	TextUtils.fitTextWidth(txt, 80)
	ui("_imgTag").visible = benefitType == VipConstants.BENEFIT_PAYMENT_BONUS


func setPack(pack: VipData.Info) -> void:
	if pack == null:
		return
	_vipType = pack.getType()
	ui("_imgTag").visible = true
	(ui("_txtBonus") as Label).text = "+" + str(pack.getBonus()) + "%"
	Utility.reloadImageTexture(ui("_imgIcon"), VipUtils.getVipIconSmall(_vipType))
	if pack.isActive():
		_setEndTime(pack.getExpireTime() * 0.001)
	else:
		setLock()


func hideTxtVip() -> void:
	var icon: Control = ui("_imgIcon")
	icon.scale = Vector2.ONE * 1.15
	ui("_imgTxtVip").visible = false
	var pnl: Control = ui("_imgPnl")
	icon.position.y = pnl.size.y * (1 - 0.54) - icon.size.y * 0.5  # cocos y = height * 0.54 (centre)
