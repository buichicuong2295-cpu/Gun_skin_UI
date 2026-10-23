## MedalShopClamSlot — ported from src/game/daily/ui/ClamSlot.js (ClamSlot + MedalShopClamSlot; layout
## Ccs.MedalShopClamSlot from _ccs/open-clam/shop-clam.js with its BounceIdle / OpeningIdle / Static animations)
## The clam of the medal shop's items tab: name (+ info button: reward range, level / VIP bonus), clam image, open time;
## waiting: tap to open; opening: countdown, bobbing; ready: "touch to open", bouncing, red dot. A tap sends the
## open / claim request (DailyModule); CLAIM_CLAM refreshes it to the next clam.
## The node's origin is the slot centre (192 x 308, like MedalShopItemUI).
## Non-live: the "Mở lẹ" cheat button (_layoutCheat) shortens the opening clam ("pearl;<h>;<m>").
class_name MedalShopClamSlot
extends BaseNode

const TAP_SLOP := 12.0

var _info: DailyModuleData.ClamInfo = null
var _clamId := 0
var _clamIdx := 0
var _status := DailyModuleData.CLAM_WAITING_START
var _isShowInfo := false
var _remainTimeCooldown := 0.0
var _clamBase := Vector2.ZERO  # Godot position of _imgClam at Cocos (0, 0)
var _tweens: Array = []
var _txtInfo: Control = null
var _pressPos = null


func _init() -> void:
	super()
	syncAllChild(Ccs.MedalShopClamSlot)
	var clam: Control = ui("_imgClam")
	_clamBase = Vector2(clam.offset_left, clam.offset_top)
	clam.set_anchors_preset(Control.PRESET_TOP_LEFT)
	clam.position = _clamBase
	ui("_bgTimer").visible = false
	ui("_imgPanelInfo").visible = false
	ui("_layoutCheat").visible = CheatModule.getInstance().isEnabled()
	if CheatModule.getInstance().isEnabled():
		GameUtils.initPressableWidget(ui("_layoutCheat"), _cheatClamTime)
	(ui("_btnInfo") as Control).modulate.a = 1.0
	for n in ["_txtName", "_txtTimer", "_txtTimeDuration", "_txtOpening", "_txtTouchToOpen"]:
		var l: Label = ui(n)
		l.clip_text = false
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	InventoryItemUI._setText(ui("_txtTouchToOpen"), Localization.text("TXT_TOUCH_TO_OPEN"))
	var panel: Control = ui("_panel")
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.gui_input.connect(_onPanelInput)
	var info: Control = ui("_imgPanelInfo")
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	info.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_onButtonInfoClicked())
	var btnInfo: Control = ui("_btnInfo")
	btnInfo.mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.CLAIM_CLAM, _onClaimClam)


func _process(delta: float) -> void:
	if _status != DailyModuleData.CLAM_OPENING:
		return
	_remainTimeCooldown -= delta
	if _remainTimeCooldown < 0:
		setClamReadyToClaim()
	else:
		_setValueTimer(_remainTimeCooldown)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnInfo1"):
		_onButtonInfoClicked()


## a tap (not a list drag): the info button area toggles the info, the rest opens / claims
func _onPanelInput(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		_pressPos = e.global_position
		_disableInfoPanel()
		return
	if _pressPos == null or (e.global_position - _pressPos).length() > TAP_SLOP:
		_pressPos = null
		return
	_pressPos = null
	var btnInfo: Control = ui("_btnInfo")
	if btnInfo.get_global_rect().has_point(e.global_position):
		_onButtonInfoClicked()
	else:
		_onActionPearl()


func _onActionPearl() -> void:
	if _status == DailyModuleData.CLAM_WAITING_START or _status == DailyModuleData.CLAM_READY_TO_CLAIM:
		DailyModule.getInstance().sendOpenClamReq(_clamId, _clamIdx)


func _onButtonInfoClicked() -> void:
	_isShowInfo = not _isShowInfo
	ui("_imgPanelInfo").visible = _isShowInfo


func _disableInfoPanel() -> void:
	_isShowInfo = false
	ui("_imgPanelInfo").visible = false


func _onClaimClam(cmd) -> void:
	if cmd and cmd.get("clamId") == _clamId:
		refresh()


func refresh() -> void:
	var best := DailyModuleData.getInstance().getClamToShow()
	if best:
		setInfo(best)


func getClamId() -> int:
	return _clamId


func setInfo(info: DailyModuleData.ClamInfo) -> void:
	_info = info
	_setClamId(info.getId())
	_clamIdx = info.getIndex()
	setStatus(info.getState())
	var r := info.getRangeReward()
	if r.size() == 2:
		addTextInfo(r[0], r[1], DailyModuleData.getInstance().getClamBonus())


func setStatus(state: String) -> void:
	# MedalShopClamSlot.setStatus
	ui("_reddot").visible = false
	ui("_txtTimer").visible = false
	ui("_txtOpening").visible = false
	ui("_txtTouchToOpen").visible = false
	_playStatic()
	match state:
		DailyModuleData.CLAM_DISABLE:
			setClamDisable()
			setTimeDuration(_info.getOpenTimeDuration())
		DailyModuleData.CLAM_OPENING:
			setIsOpening(_info.getRemainTime())
		DailyModuleData.CLAM_READY_TO_CLAIM:
			setClamReadyToClaim()
		_:
			_status = DailyModuleData.CLAM_WAITING_START
			setTimeDuration(_info.getOpenTimeDuration())


func setTimeDuration(time: float) -> void:
	var l: Label = ui("_txtTimeDuration")
	l.visible = true
	l.text = Localization.text("txt_time_open_duration").replace("@time@", TimeUtil.formatDurationTime(time, 2))
	TextUtils.fitTextWidth(l, (ui("_panel") as Control).size.x - 20)


func _setClamId(clamId: int) -> void:
	_clamId = clamId
	var cfg: Dictionary = DailyModuleData.CLAM_CONFIG.get(clamId, {})
	if cfg.is_empty():
		return
	var nameLabel: Label = ui("_txtName")
	nameLabel.text = Localization.text(cfg["name"])
	TextUtils.fitTextWidth(nameLabel, 150)
	var clam: TextureRect = ui("_imgClam")
	clam.texture = ResMgr.getTexture(cfg["images"][0])
	# _btnInfo1.x = name's right edge + 15 (Cocos, in _btnInfo)
	var btn: Control = ui("_btnInfo1")
	var info: Control = ui("_btnInfo")
	var w := nameLabel.get_minimum_size().x * nameLabel.scale.x
	var panelW: float = (ui("_panel") as Control).offset_right - (ui("_panel") as Control).offset_left
	var infoW := (info.anchor_right - info.anchor_left) * panelW + info.offset_right - info.offset_left
	var x := infoW * 0.5 + w * 0.5 + 15
	var bw := btn.offset_right - btn.offset_left
	btn.anchor_left = 0
	btn.anchor_right = 0
	btn.offset_left = x - bw * 0.5
	btn.offset_right = x + bw * 0.5


## per clam the clam sits lower on its shadow (Cocos y, applied while static)
func _adjustY() -> float:
	var h: float = (ui("_imgPearlShadow") as Control).size.y
	match _clamId:
		9001:
			return h * -1.05
		9003, 9004:
			return h * -0.4
		9005:
			return h * -0.45
		9006:
			return h * -0.25
	return 0.0


func setClamReadyToClaim() -> void:
	_status = DailyModuleData.CLAM_READY_TO_CLAIM
	_stopTweens()
	var bg: Control = ui("_bgTimer")
	bg.visible = true
	ui("_imgHighLight").visible = true
	ui("_imgClock").visible = false
	var timer: Label = ui("_txtTimer")
	Utility._settings(timer).font_size = 18
	timer.text = Localization.text("TXT_TIPS_REWARD")
	TextUtils.fitTextWidth(timer, bg.size.x * 0.8)
	ui("_txtTimeDuration").visible = false
	_setDisable(false)
	# MedalShopClamSlot: no pointing bubble, "touch to open" + red dot + bounce
	bg.visible = false
	ui("_txtOpening").visible = false
	ui("_reddot").visible = true
	ui("_txtTouchToOpen").visible = true
	timer.visible = false
	_playBounceIdle()


func setClamDisable() -> void:
	_status = DailyModuleData.CLAM_DISABLE
	ui("_imgHighLight").visible = false
	_setDisable(true)


func setIsOpening(remainTime: float) -> void:
	if remainTime <= 0:
		return
	_status = DailyModuleData.CLAM_OPENING
	_setDisable(false)
	_remainTimeCooldown = remainTime
	ui("_txtTimeDuration").visible = false
	ui("_bgTimer").visible = true
	_setValueTimer(remainTime)
	ui("_imgHighLight").visible = true
	var timer: Label = ui("_txtTimer")
	Utility._settings(timer).font_size = 30
	timer.visible = true
	ui("_imgClock").visible = false
	ui("_txtOpening").visible = true
	_playOpeningIdle(0.4)


func _setValueTimer(t: float) -> void:
	(ui("_txtTimer") as Label).text = TimeUtil.formatCountdownTime(t)


func _setDisable(disable: bool) -> void:
	var c := Color8(160, 160, 160) if disable else Color.WHITE
	(ui("_btnInfo1") as CanvasItem).self_modulate = c
	(ui("_imgPearlShadow") as CanvasItem).self_modulate = c
	(ui("_txtTimeDuration") as CanvasItem).self_modulate = c


## reward range (gold, medal / 200, gem / 1000), the level bonus and the VIP shell bonus, as rich text in the info panel
func addTextInfo(mn: float, mx: float, bonus: float) -> void:
	var texts := infoTexts(mn, mx, bonus)
	var panel: Control = ui("_imgPanelInfo")
	var ps := Vector2(panel.offset_right - panel.offset_left, panel.offset_bottom - panel.offset_top)
	var sz := ps - Vector2(15, 15)
	var fontSize := 15 if GC.DEFAULT_LANGUAGE == LangsConfig.RU else 18
	if is_instance_valid(_txtInfo):
		_txtInfo.queue_free()
	_txtInfo = Control.new()
	_txtInfo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_txtInfo)
	_txtInfo.position = ps * 0.5
	# Cocos y 30 / -15 / -45 around the centre
	for pair in [[texts[0], 30.0], [texts[1], -15.0], [texts[2], -45.0]]:
		var rt := CustomRichText.create(pair[0], sz, Utility.getDefaultFont(), fontSize)
		rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_txtInfo.add_child(rt)
		rt.position = Vector2(0, -pair[1]) - sz * 0.5


## ClamSlot.addTextInfo texts: "random from min - max <icon>", "Lv N +(bonus - vip)% <icon>", "VIP +vip% <icon>"
static func infoTexts(mn: float, mx: float, bonus: float) -> Array:
	var icon := "common_small_gold.png"
	match DailyModuleData.getInstance().getClamGiftId():
		ItemConstants.ITEM_ID.MEDAL:
			mn = floorf(mn / 200)
			mx = floorf(mx / 200)
			icon = "icon_medal_small.png"
		ItemConstants.ITEM_ID.GEM:
			mn = floorf(mn / 1000)
			mx = floorf(mx / 1000)
			icon = "common_small_diamond.png"
	var fmt := "<stroke = @stroke@>@level@ @num@</stroke><stroke = @stroke@><color = @color@> @bonus@</color></stroke><scale = 0.5><image = @item@></image></scale>"
	var stroke := "2;#000000"
	var hl := "#FCF02A"
	var t1 := Localization.text("txt_description_clam_1").replace("@stroke@", stroke).replace("@color@", hl) 		.replace("@rangeGift@", MeowUtils.formatNumber(mn, 9, true) + " - " + MeowUtils.formatNumber(mx, 9, true)) 		.replace("@item@", icon)
	var vipBonus := VipData.getInstance().getVipBenefitBonusValue(VipConstants.BENEFIT_SHELL_BONUS)
	var t2 := fmt.replace("@bonus@", "+" + VipUtils._num(floorf(bonus) - vipBonus) + "%").replace("@stroke@", stroke).replace("@color@", hl) 		.replace("@level@", Localization.text("txt_level")).replace("@num@", str(LobbyModule.getInstance().getMyUserInfo().get("level", 0))) 		.replace("@item@", icon)
	var t3 := fmt.replace("@bonus@", "+" + VipUtils._num(vipBonus) + "%").replace("@stroke@", stroke).replace("@color@", hl) 		.replace("@level@", "VIP").replace("@num@", "").replace("@item@", icon)
	return [t1, t2, t3]


# ──────────────────────── Animations (shop-clam.js) ────────────────────────

func _stopTweens() -> void:
	for t in _tweens:
		if t:
			t.kill()
	_tweens.clear()


func _clamAt(cocos: Vector2) -> Vector2:
	return _clamBase + Vector2(cocos.x, -cocos.y)


## playCCSAnimStatic (+ ClamSlot.adjust)
func _playStatic() -> void:
	_stopTweens()
	var clam: Control = ui("_imgClam")
	clam.scale = Vector2(0.9, 0.9)
	clam.rotation = 0
	clam.position = _clamAt(Vector2(0, _adjustY()))
	(ui("_imgPearlShadow") as Control).scale = Vector2.ONE


## playCCSAnimBounceIdle(0, null, -1): shadow wobbles, the clam hops and squashes, forever
func _playBounceIdle() -> void:
	_stopTweens()
	var clam: Control = ui("_imgClam")
	var shadow: Control = ui("_imgPearlShadow")
	clam.position = _clamAt(Vector2.ZERO)
	clam.scale = Vector2(0.9, 0.9)
	clam.rotation = 0
	shadow.scale = Vector2.ONE
	var f := 1.0 / 60
	var ts := shadow.create_tween().set_loops()
	for st in [[1.04, 10], [0.98, 20], [1.01, 10], [0.98, 10], [1.0, 10]]:
		ts.tween_property(shadow, "scale", Vector2(st[0], 1), st[1] * f)
	var tp := clam.create_tween().set_loops()
	tp.tween_property(clam, "position", _clamAt(Vector2(0, -4)), 10 * f).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tp.tween_property(clam, "position", _clamAt(Vector2(0, 8)), 20 * f).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tp.tween_property(clam, "position", _clamAt(Vector2(0, -4)), 10 * f)
	tp.tween_property(clam, "position", _clamAt(Vector2(0, 4)), 10 * f)
	tp.tween_property(clam, "position", _clamAt(Vector2.ZERO), 10 * f)
	var tsc := clam.create_tween().set_loops()
	for st in [[0.87, 10], [0.92, 20], [0.89, 10], [0.9, 20]]:
		tsc.tween_property(clam, "scale", Vector2(0.9, st[0]), st[1] * f)
	var tr := clam.create_tween().set_loops()
	for st in [[0.0, 10], [2.0, 20], [1.0, 10], [-1.0, 10], [0.0, 10]]:
		tr.tween_property(clam, "rotation_degrees", st[0], st[1] * f)
	_tweens.append_array([ts, tp, tsc, tr])


## playCCSAnimOpeningIdle(0, null, -1, speed): the clam bobs 5 px
func _playOpeningIdle(speed: float) -> void:
	_stopTweens()
	var clam: Control = ui("_imgClam")
	clam.position = _clamAt(Vector2.ZERO)
	clam.rotation = 0
	var d := 30.0 / (60 * speed)
	var t := clam.create_tween().set_loops()
	t.tween_property(clam, "position", _clamAt(Vector2(0, 5)), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(clam, "position", _clamAt(Vector2.ZERO), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(t)


## fades in like the shop items (MedalShopTab: fadeIn 0.3 after the delay)
func show_item(delay: float) -> void:
	modulate.a = 0
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(self, "modulate:a", 1.0, 0.3)


func hasRedDot() -> bool:
	return _status == DailyModuleData.CLAM_READY_TO_CLAIM


## createLayoutCheat / _cheatClamTime: cheat "pearl;<hours>;<minutes>" of the time left (a minute less when under 10 s
## of the minute are left), not under 70 s
func _cheatClamTime() -> void:
	var remainTime := _remainTimeCooldown
	if remainTime == 0:
		return
	if remainTime < 70:
		GuiSystemToast.showSystemToast("Còn ít giây thôi, không cheat được, đợi tí nha")
		return
	var hours := floori(remainTime / 3600)
	var minutes := floori(fmod(remainTime, 3600) / 60)
	var seconds := fmod(remainTime, 60)
	if seconds < 10:
		minutes -= 1
		if minutes < 0:
			hours -= 1
			minutes = 59
	CheatModule.getInstance().sendCmd("pearl;%d;%d" % [hours, minutes])
