## NocIndexHeader — ported from src/game/mini-game/menu/nocindex/view/NocIndexHeader.js (layout Ccs.NocIndexHeader)
## Top of NocIndex: avatar, title, candle balance (tap -> funding tab; the number runs, frozen while a collect
## effect flies), session flag "Phiên N/total" + remaining time, next price update countdown + progress, the reward
## estimate bar, close button. The countdown panel slides away on the ranking / funding tabs.
## TODO(GĐ3): HUD avatar frame
class_name NocIndexHeader
extends BaseNode

const TIME_ANIM_DUR := 0.25
const TIME_HIDE_MARGIN := 20.0

var _frozenCandle = null
var _avatar: Avatar = null
var _onBalanceClicked: Callable = Callable()
var _closeCb: Callable = Callable()
var _imgTimeHomePos = null
var _imgTimeShown := true
var _rewardBar: NocIndexRewardBar = null
var _rankingTotal: NocIndexRankingTotalReward = null
var _timeTween: Tween = null
var _secTimer := 0.0


static func adoptFrom(placeholder: Control) -> NocIndexHeader:
	var h := NocIndexHeader.new()
	EventUiUtils.adopt(h, placeholder)
	NocIndexUi.preferOwnNodes(h)
	h._initHeader()
	return h


## width of the scene: the header panel and its percent-width children follow
func fitWidth(width: float) -> void:
	var p: Control = ui("_panelContainer")
	if width <= 0 or absf(p.size.x - width) < 0.01:
		return
	NocIndexUi.setPanelSize(p, Vector2(width, p.size.y))


func getHeight() -> float:
	return (ui("_panelContainer") as Control).size.y


func _initHeader() -> void:
	_rewardBar = NocIndexRewardBar.adoptFrom(ui("_rewardBar"))
	_rankingTotal = NocIndexRankingTotalReward.adoptFrom(ui("_rankingTotal"))
	setRankingTotalVisible(false)
	(ui("_txtCountdownTitle") as Label).text = Localization.text("txt_noc_index_next_update")
	_initAvatar()
	NocIndexUi.pressable(ui("_imgBalanceBg"), func():
		if _onBalanceClicked.is_valid():
			_onBalanceClicked.call())
	CCZOrder.setLocalZOrder(ui("button_plus_2_2"), 1)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnClose") and _closeCb.is_valid():
		_closeCb.call()


func setOnBalanceClicked(cb: Callable) -> void: _onBalanceClicked = cb
func setCloseCallback(cb: Callable) -> void: _closeCb = cb


func _initAvatar() -> void:
	var img: Control = ui("_imgAvatar")
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
	_avatar.name = "_avatar"
	_avatar.position = img.size * 0.5
	_avatar.adaptWithSize(img.size.x, img.size.y)
	if _avatar.has_method(&"setBorderVisible"):
		_avatar.setBorderVisible(false)
	_avatar.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))
	img.add_child(_avatar)


func syncData() -> void:
	var data := NocIndexData.getInstance()
	(ui("_txtTitle") as Label).text = Localization.text("txt_noc_index_title")
	var candle: float = _frozenCandle if _frozenCandle != null else data.getDisplayCandle()
	_animateBalance(candle, _frozenCandle != null)
	_refreshSession()
	_refreshCountdown()
	_refreshProgress()
	_refreshRewardBar()


## the balance runs to the new number (+ the coin pops); immediate while frozen
func _animateBalance(target: float, immediate: bool) -> void:
	var label: Label = ui("_txtBalance")
	var t := roundf(target)
	var changed := label.has_meta(&"_nocVal") and roundf(label.get_meta(&"_nocVal")) != t
	NocIndexUtils.tweenLabelNumber(self, label, t, 0.0 if immediate else NocIndexUtils.PRICE_ANIM_SEC,
		func(v): return MeowUtils.formatNumber(roundf(v), 7, true))
	if not immediate and changed:
		NocIndexUtils.popNode(ui("_imgTokenSmall"), 1.25)


func _refreshSession() -> void:
	var data := NocIndexData.getInstance()
	(ui("_txtSession") as Label).text = Localization.text("txt_noc_index_session_no") \
		.replace("{current}", str(data.getSessionNo())).replace("{total}", str(data.getSessionsPerDay()))
	_refreshRemainTime()


func _refreshRemainTime() -> void:
	(ui("_txtRemainTime") as Label).text = TimeUtil.toMMSS(NocIndexData.getInstance().getSessionRemainMs() / 1000.0)


func _refreshCountdown() -> void:
	(ui("_txtCountdown") as Label).text = TimeUtil.toMMSS(NocIndexData.getInstance().getNextTickMs() / 1000.0)


func _refreshRewardBar() -> void:
	if is_instance_valid(_rewardBar):
		_rewardBar.refresh()
	if is_instance_valid(_rankingTotal):
		_rankingTotal.refresh()


## the price phase: 0 -> 100 % over one PriceTickMs
func _refreshProgress() -> void:
	var remain := NocIndexData.getInstance().getNextTickMs()
	var period := float(NocIndexConstants.PriceTickMs)
	var pct := clampf((1 - remain / period) * 100 if period > 0 else 0.0, 0, 100)
	(ui("_progress") as Range).value = pct


## countdown texts every second, progress every frame (0.1 s in the JS)
func _process(dt: float) -> void:
	_refreshProgress()
	_secTimer += dt
	if _secTimer >= 1.0:
		_secTimer = 0
		_refreshCountdown()
		_refreshRemainTime()


func getCandleHudNode() -> Control: return ui("_imgTokenSmall")
func getCandleHudPanel() -> Control: return ui("_imgBalanceBg")
func getSessionNode() -> Control: return ui("_imgFlag")


func getRewardButton() -> Control:
	return _rewardBar.ui("_btnOpen") if _rewardBar else null


## freeze the shown candles at (real - pending) until the collect effect arrives
func freezeCandleBy(pendingAmount: float) -> void:
	_frozenCandle = maxf(0, NocIndexData.getInstance().getDisplayCandle() - pendingAmount)
	_animateBalance(_frozenCandle, true)


func unfreezeCandle() -> void:
	_frozenCandle = null
	syncData()


## ranking tab: the ranking gold total replaces the reward estimate
func setRankingTotalVisible(showRankingTotal: bool) -> void:
	if is_instance_valid(_rankingTotal):
		_rankingTotal.visible = showRankingTotal
	if is_instance_valid(_rewardBar):
		_rewardBar.visible = not showRankingTotal


## the countdown panel slides up and hides (ranking / funding) or drops back (ease back)
func setTimeBarVisible(v: bool, animated: bool = true) -> void:
	var img: Control = ui("_imgTime")
	if _imgTimeHomePos == null:
		_imgTimeHomePos = img.position
	if _imgTimeShown == v:
		return
	_imgTimeShown = v
	var home: Vector2 = _imgTimeHomePos
	var hidePos := home - Vector2(0, img.size.y + TIME_HIDE_MARGIN)
	if _timeTween:
		_timeTween.kill()
	if not animated:
		img.position = home if v else hidePos
		img.visible = v
		return
	_timeTween = img.create_tween()
	if v:
		img.visible = true
		img.position = hidePos
		_timeTween.tween_property(img, "position", home, TIME_ANIM_DUR).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_timeTween.tween_property(img, "position", hidePos, TIME_ANIM_DUR).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_timeTween.tween_callback(func(): img.visible = false)
