## NocIndexFundingTab — ported from src/game/mini-game/menu/nocindex/view/funding/NocIndexFundingTab.js
## "Gọi vốn": free candle chest (tap = claim, else "remaining" popup; shakes while claimable, countdown to the next
## one), the mRP milestone bar (locked while a top-up fill animation plays), the bonus banner.
## TODO(GĐ3): payment (NocIndexPaymentChannel / NocIndexNodePay / NocIndexButtonPay, gift row, Gold / Gem selector)
## needs ShopModule + PaymentQuickPayAPI + Event15Utils: _nodePay / _layoutChannel / _layoutGiftsHint stay hidden.
class_name NocIndexFundingTab
extends BaseNode

const SPINE_IDLE := "idle"
const SPINE_HAPPY := "happy"
const SHOW_SPINE := false
const FREE_SHAKE_ANGLE := 6.0
const FREE_SHAKE_STEP := 0.06
const FREE_SHAKE_REST := 1.2
const FREE_CANDLE_DIM_OPACITY := 160
const FREE_CANDLE_TEXT_WIDTH := 105.0

var _grandPrize: NocIndexMilestone.GrandPrize = null
var _milestoneRefreshLocked := false
var _freeCandleReady := false
var _freeTimer: Timer = null
var _shakeTween: Tween = null
var _spine: SpineSprite = null
var _spineLoop := ""
var _freeAmount = null


static func adoptFrom(placeholder: Control) -> NocIndexFundingTab:
	var t := NocIndexFundingTab.new()
	EventUiUtils.adopt(t, placeholder)
	NocIndexUi.preferOwnNodes(t)
	t._grandPrize = NocIndexMilestone.GrandPrize.adoptFrom(t.ui("_grandPrize"))
	return t


func fit(sz: Vector2) -> void:
	var panel: Control = ui("_panelContainer")
	NocIndexUi.setPanelSize(panel, Vector2(panel.size.x, sz.y))
	(ui("_txtBannerBonus") as Label).text = Localization.text("txt_noc_index_funding_banner")
	for n in ["_nodePay", "_layoutChannel", "_layoutGiftsHint"]:  # TODO(GĐ3)
		(ui(n) as Control).visible = false
	EventBus.addListenerToNode(self, NocIndexConstants.Event.InfoLoaded, func(_d): refreshMilestone())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.MilestoneUpdated, func(_d): refreshMilestone())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.UpdateAsset, func(_d): _refreshFreeCandle())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.FreeCandleGranted, func(_d): _refreshFreeCandle())
	_initSpine()
	_initFreeCandle()
	refreshMilestone()


func onTabSelected() -> void:
	pass


## the character is off for now (_nodeSpine holds the candle gift of the payment pack)
func _initSpine() -> void:
	if not SHOW_SPINE:
		(ui("_imgNoc") as Control).visible = false
		return
	var sp := SpineUtils.createFromAtlas(Res.spine_noc_char_atlas)
	if not sp:
		return
	(ui("_nodeSpine") as Control).add_child(sp)
	_spine = sp
	(ui("_imgNoc") as Control).visible = false
	_spineLoop = ""
	_syncSpineLoop()


func _syncSpineLoop() -> void:
	if not _spine:
		return
	var want := SPINE_HAPPY if _freeCandleReady else SPINE_IDLE
	if want == _spineLoop:
		return
	_spineLoop = want
	_spine.get_animation_state().set_animation(want, true, 0)


## one "happy" then back to the loop (after a top up)
func playHappyOnce() -> void:
	if not _spine or _spineLoop == "" or _spineLoop == SPINE_HAPPY:
		return
	var st := _spine.get_animation_state()
	st.set_animation(SPINE_HAPPY, false, 0)
	st.add_animation(_spineLoop, 0, true, 0)


func _initFreeCandle() -> void:
	NocIndexUi.pressable(ui("_panelFreeCandle"), _onTapFreeCandle)
	_refreshFreeCandle()
	_freeTimer = Timer.new()
	_freeTimer.wait_time = 1.0
	add_child(_freeTimer)
	_freeTimer.timeout.connect(_refreshFreeCandle)
	_freeTimer.start()


func _refreshFreeCandleAmount(amount: float) -> void:
	if _freeAmount == amount:
		return
	_freeAmount = amount
	var txt: Label = ui("_txtCandleFree")
	txt.text = "x" + NocIndexUtils.formatCandle(amount)
	TextUtils.fitTextWidth(txt, FREE_CANDLE_TEXT_WIDTH)


## claimable: no timer + shake; else the countdown to nextTime; hidden when the server sends no amount
func _refreshFreeCandle() -> void:
	var data := NocIndexData.getInstance()
	var ready := data.isFreeSessionCandleAvailable()
	_freeCandleReady = ready
	var panel: Control = ui("_panelFreeCandle")
	var amount := data.getFreeSessionCandleAmount()
	panel.visible = amount > 0
	if amount <= 0:
		_stopFreeCandleShake()
		return
	_refreshFreeCandleAmount(amount)
	(ui("_imgTimer") as Control).visible = not ready
	(ui("_imgBox") as Control).modulate.a = 1.0 if ready else FREE_CANDLE_DIM_OPACITY / 255.0
	if not ready:
		var ms := maxf(0, data.getFreeCandleNextTime() - NocIndexUtils.nowMs())
		(ui("_txtRemainTime") as Label).text = TimeUtil.toHHMMSS(ms / 1000)
	if ready:
		_playFreeCandleShake()
	else:
		_stopFreeCandleShake()
	_syncSpineLoop()


## wobble left / right in bursts, rest, forever
func _playFreeCandleShake() -> void:
	if _shakeTween:
		return
	var panel: Control = ui("_panelFreeCandle")
	panel.pivot_offset = panel.size * 0.5
	panel.rotation_degrees = 0
	var a := FREE_SHAKE_ANGLE
	var t := FREE_SHAKE_STEP
	_shakeTween = panel.create_tween().set_loops()
	for st in [[a, t], [-a, t * 2], [a, t * 2], [0.0, t]]:  # Cocos rotation is clockwise (= Godot)
		_shakeTween.tween_property(panel, "rotation_degrees", -st[0], st[1]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shakeTween.tween_interval(FREE_SHAKE_REST)


func _stopFreeCandleShake() -> void:
	if not _shakeTween:
		return
	_shakeTween.kill()
	_shakeTween = null
	(ui("_panelFreeCandle") as Control).rotation_degrees = 0


func _onTapFreeCandle() -> void:
	if _freeCandleReady:
		var scene = NocIndexManager.getInstance().getScene()
		if scene:
			scene.claimFreeCandleByUser()
		return
	_showFreeCandleRemainPopup()


func _showFreeCandleRemainPopup() -> void:
	var ms := maxf(0, NocIndexData.getInstance().getFreeCandleNextTime() - NocIndexUtils.nowMs())
	var popup := NocIndexConfirmPopup.create()
	popup.setMessage(StrUtils.formatStr(Localization.text("txt_noc_index_candle_free_remain"), [TimeUtil.toHHMMSS(ms / 1000)]))
	popup.setSingleOk()
	popup.showPopup()


func refreshMilestone() -> void:
	if _milestoneRefreshLocked or not is_instance_valid(_grandPrize):
		return
	var ms := NocIndexData.getInstance().getMilestone()
	if ms:
		_grandPrize.setInfo(ms)


func setMilestoneRefreshLocked(v: bool) -> void:
	_milestoneRefreshLocked = v


## fill delta mRP on the bar (from the old value), then snap to the server state
func earnMilestone(delta: float, cb: Callable = Callable()) -> void:
	var ms := NocIndexData.getInstance().getMilestone()
	var done := func():
		if cb.is_valid():
			cb.call()
	if not is_instance_valid(_grandPrize) or not _grandPrize._grandPrizeData or not (delta > 0):
		if ms and is_instance_valid(_grandPrize):
			_grandPrize.setInfo(ms)
		done.call()
		return
	_grandPrize.earnScore(delta, func():
		if ms:
			_grandPrize.setInfo(ms)
		done.call())


func getGrandPrize() -> NocIndexMilestone.GrandPrize:
	return _grandPrize if is_instance_valid(_grandPrize) else null


## the mRP target of the collect, only while the tab shows
func getMilestoneHudNode() -> Control:
	if not visible or not is_instance_valid(_grandPrize):
		return null
	return _grandPrize.getNodeClaimToken()
