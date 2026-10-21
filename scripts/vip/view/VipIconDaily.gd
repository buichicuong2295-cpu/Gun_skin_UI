## VipIconDaily — ported from src/game/vip/view/VipIconDaily.js (layout Ccs.VipIconDaily)
## One VIP pack in the daily gift box: its small icon + glow, the time left when active, else lock + shadow;
## tap = VipManager.showPopup(type). Zero-size node, origin = the icon centre.
class_name VipIconDaily
extends BaseNode

var _vipType := VipConstants.TYPE_NONE
var _endTime := 0.0
var _counting := false


static func create() -> VipIconDaily:
	return VipIconDaily.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.VipIconDaily)
	name = "VipIconDaily"
	set_process(false)
	var pnl: Control = ui("_pnl")
	pnl.mouse_filter = Control.MOUSE_FILTER_STOP
	pnl.gui_input.connect(_onTouch)
	_syncData()


func _onTouch(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var pnl: Control = ui("_pnl")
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
	ui("_imgLock").visible = not hasVip
	ui("_txtTimeLeft").visible = hasVip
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
	ui("_txtTimeLeft").visible = false


func getVipType() -> int:
	return _vipType


func setPack(pack: VipData.Info) -> void:
	if pack == null:
		return
	_vipType = pack.getType()
	Utility.reloadImageTexture(ui("_imgIcon"), VipUtils.getVipIconSmall(_vipType))
	Utility.reloadImageTexture(ui("_imgGlow"), VipUtils.getVipGlow(_vipType))
	if pack.isActive():
		ui("_imgShadow").visible = false
		ui("_imgLock").visible = false
		ui("_txtTimeLeft").visible = true
		_setEndTime(pack.getExpireTime() * 0.001)
	else:
		setLock()
