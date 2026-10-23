## NocIndexScene — ported from src/game/mini-game/menu/nocindex/view/NocIndexScene.js (layout Ccs.NocIndexPopup)
## The NocIndex overlay on the current screen: header + 4 tabs (market / news / ranking / funding) + tab bar.
## Drives the session flow: enter the session, poll prices on the tick, claim the session reward when it settles
## (rewards popup -> RP collect -> next session), free candle, daily ranking reward, milestones, ranking polls.
## Candle / RP / milestone point collect effects fly to the header / tab bar. The offer icon (market tab only) stands
## left of the header timer, the pair centred where the timer was.
## TODO(GĐ4): CUSTOM_EVENT.ON_PAY_SUCCESS (pay window), blind box reveal after ranking rewards
class_name NocIndexScene
extends BaseNode

const SCENE_NAME := "NocIndexScene"
const EV := NocIndexConstants.Event
const T := NocIndexConstants.Tab
const PAY_DEFER_WINDOW_MS := 2000
const COLLECT_SIDE_MARGIN := 50.0
const COLLECT_TOP_MARGIN := 120.0
const COLLECT_Z := 4000
const COLLECT_TEXT_Z := 4001
const COLLECT_TEXT_GAIN := Color8(120, 255, 154)
const COLLECT_TEXT_GAIN_OUTLINE := Color8(28, 76, 48)
const COLLECT_TEXT_LOSS := Color8(255, 120, 120)
const COLLECT_TEXT_LOSS_OUTLINE := Color8(88, 16, 8)
const COLLECT_TEXT_POP_FROM := 0.6
const COLLECT_TEXT_POP_TIME := 0.18
const COLLECT_TEXT_HOLD := 0.9
const COLLECT_TEXT_FADE := 0.5
const COLLECT_TEXT_MOVE_Y := 46.0
const COLLECT_TEXT_SIZE := 26
const COLLECT_TEXT_MAX_CHARS := 12
const COLLECT_TEXT_SIZE_ICON := 34
const COLLECT_TEXT_ICON_SIZE := 42.0
const COLLECT_TEXT_ICON_GAP := 4.0
const COLLECT_TEXT_SIDE_MARGIN := 12.0
const MILESTONE_FILL_TIMEOUT := 6.0
const RANKING_REQ_MIN_GAP_MS := 1000
const RANKING_REQ_AFTER_TICK := 1.0
const RANKING_END_GRACE_MS := 5000
const RANKING_END_POLL_MS := 5000
const RANKING_END_POLL_MAX_MS := 30000
const RANKING_END_MAX_REQ := 20
const OFFER_TIMER_GAP := 8.0  # px between the offer icon and the header timer panel
const OFFER_ICON_SCALE := 0.7  # the layout's 0.9 is too big; under ~0.7 its countdown is hard to read
const OFFER_ICON_OFFSET_Y := -14.0  # Cocos px under the timer's centre (its top must not touch the session flag)
const DEFAULT_BG := "Blue_Box_Container.png"
const TAB_BG := {0: "bg/BG_main.png", 1: "bg/BG_TinTuc.png", 2: "bg/BG_TinTuc.png", 3: "bg/BG_GoiVon.png"}

var _header: NocIndexHeader = null
var _tabBar: NocIndexTabBar = null
var _market = null
var _news = null
var _ranking = null
var _funding = null
var _notify = null
var _iconOffer: NocIndexOfferIcon = null
var _marketTab = null
var _currentTab := 0
var _enterRequested := false
var _claimRequesting := false
var _milestoneClaimPending := false
var _dailyClaimRequesting := false
var _pendingCandleCollect := 0.0
var _pendingMrpCollect := 0.0
var _milestoneTopupPending := false
var _payWindowUntil := 0
var _paySawPopup := false
var _pendingCandleTimer: Timer = null
var _pendingFreeCandle := 0.0
var _pendingSettleClaim = null
var _rankingLastReqMs := 0
var _rankingReqTimer: SceneTreeTimer = null
var _rankingEndNextReqMs := 0
var _rankingEndReqCount := 0
var _sessionEnded := false
var _sellCandleFrozen := false
var _freeGiftConfirmShown := false
var _freeClaimDone := false
var _tutorialWasActive := false
var _tickTimer: Timer = null


func _init() -> void:
	super()
	name = SCENE_NAME
	syncAllChild(Ccs.NocIndexPopup)
	NocIndexUi.preferOwnNodes(self)
	_header = NocIndexHeader.adoptFrom(ui("_header"))
	_tabBar = NocIndexTabBar.adoptFrom(ui("_tabBar"))
	_market = NocIndexMarketTab.adoptFrom(ui("_market"))
	_news = NocIndexNewsTab.adoptFrom(ui("_news"))
	_ranking = NocIndexRankingTab.adoptFrom(ui("_ranking"))
	_funding = NocIndexFundingTab.adoptFrom(ui("_funding"))
	_notify = NocIndexNewsNotify.adoptFrom(ui("_notify"))
	_iconOffer = NocIndexOfferIcon.adoptFrom(ui("_iconOffer"))
	_initHeader()
	_initTabBar()
	_initOfferIcon()
	_initEvents()
	_notify.z_index = 100
	_notify.centerX()


## the header / tab bar span the width; the body fills what is between them
func _layoutScene() -> void:
	var panel: Control = ui("_panelContainer")
	_header.fitWidth(panel.size.x)
	_tabBar.fitWidth(panel.size.x)
	var body: Control = ui("_layoutBody")
	body.anchor_top = 0
	body.anchor_bottom = 0
	body.offset_left = 0
	body.offset_right = 0
	body.anchor_left = 0
	body.anchor_right = 1
	var top := _header.position.y + _header.getHeight()
	var bottom := _tabBar.position.y - _tabBar.getHeight()
	body.offset_top = top
	body.offset_bottom = bottom
	body.pivot_offset = Vector2(body.size.x * 0.5, 0)


func _initHeader() -> void:
	_header.setOnBalanceClicked(_switchTab.bind(T.FUNDING))
	_header.setCloseCallback(_onClose)
	_header.syncData()


## the offer icon beside the header timer: its place comes from _layoutOfferWithTimer, not the layout's percent
func _initOfferIcon() -> void:
	if not is_instance_valid(_iconOffer):
		return
	var p := _iconOffer.position
	_iconOffer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_iconOffer.position = p
	_iconOffer.scale = Vector2.ONE * OFFER_ICON_SCALE
	_iconOffer.setOnVisibleChanged(func(_shown): _layoutOfferWithTimer())


## an offer: [offer icon][timer] centred on the timer's layout place, the icon on the timer's centre y (lowered by
## OFFER_ICON_OFFSET_Y); no offer: the timer back in the middle
func _layoutOfferWithTimer() -> void:
	if not is_instance_valid(_header):
		return
	var icon := _iconOffer
	if not is_instance_valid(icon) or not icon.visible:
		_header.setTimeBarShiftX(0)
		return
	var home := _header.getTimeBarHomeGlobalPos()
	var timeBar: Control = _header.ui("_imgTime")
	var headerScale := (timeBar.get_parent() as CanvasItem).get_global_transform().get_scale().x
	var iconScale := icon.get_global_transform().get_scale().x
	var offerW := icon.getIconSize().x * iconScale
	var lead := offerW + OFFER_TIMER_GAP * headerScale  # the icon + gap before the timer
	var totalW := lead + _header.getTimeBarWidth() * headerScale
	_header.setTimeBarShiftX(lead * 0.5 / headerScale if headerScale > 0 else 0.0)
	icon.global_position = Vector2(home.x - totalW * 0.5 + offerW * 0.5, home.y - OFFER_ICON_OFFSET_Y * headerScale)


func _initTabBar() -> void:
	_tabBar.setOnTabChanged(_switchTab)
	_tabBar.setActiveTab(T.MARKET)
	_tabBar.syncBadges()


func _on(ev: String, cb: Callable) -> void:
	EventBus.addListenerToNode(self, ev, cb)


func _initEvents() -> void:
	var refreshHeader := func(_d = null): _header.syncData()
	_on(EV.InfoLoaded, func(_d):
		_sessionEnded = false
		_header.syncData()
		_renderTab(_currentTab)
		_maybeClaimFreeCandle()
		_maybeEnterSession()
		_flushPendingSettle()
		_tryOpenDailyRankingClaim())
	_on(EV.UpdateAsset, func(_d):
		_header.syncData()
		_tabBar.syncBadges())
	_on(EV.PriceUpdated, func(_d):
		_header.syncData()
		_scheduleRankingAfterTick())
	_on(EV.RewardPreviewUpdated, refreshHeader)
	_on(EV.BalanceChanged, _onBalanceChanged)
	_on(EV.SessionEntered, func(_d):
		_header.syncData()
		_renderTab(_currentTab)
		_maybeClaimFreeCandle()
		_tryOpenDailyRankingClaim())
	_on(EV.FreeCandleGranted, func(d):
		_header.syncData()
		if d == null or d.get("failed", false) or not (d.get("granted", 0) > 0):
			return
		# the session claim popup comes first: the free candle waits for it
		if NocIndexData.getInstance().getPendingSessionClaim():
			_pendingFreeCandle = d.granted
		else:
			_showFreeCandlePopup(d.granted))
	_on(EV.RankingUpdated, func(d):
		_tabBar.syncBadges()
		if d and d.get("scoreDelta", 0):
			playRankingScoreDelta(d.scoreDelta))
	_on(EV.DailyRankingPending, func(_d): _tabBar.syncBadges())
	_on(EV.DailyRankingClaimed, _onDailyRankingClaimed)
	_on(EV.NewsReceived, func(d):
		_tabBar.syncBadges()
		_maybeShowNewsNotify(d))
	_on(EV.SettleReceived, _onSettleReceived)
	_on(EV.MilestoneUpdated, _onMilestoneUpdated)
	_on(EV.SessionEnded, func(_d): _onSessionEnded())


## candles pushed up (top up / free / tutorial): the HUD keeps the old number until the collect arrives
func _onBalanceChanged(d) -> void:
	_queueTopupMrp(d.get("addedMrp", 0) if d else 0)
	if d and d.get("sellCandle", 0) > 0:
		_header.freezeCandleBy(d.sellCandle)
		_sellCandleFrozen = true
		_header.syncData()
		return
	if not d or not (d.get("addedCandle", 0) > 0):
		_header.syncData()
		return
	# the push comes before the pay popup: always defer + poll, flushed soon when no popup shows
	_pendingCandleCollect += d.addedCandle
	_header.freezeCandleBy(_pendingCandleCollect)
	_header.syncData()
	_startPendingCandleWatch()


## news toast unless the tab mutes it (news / ranking)
func _maybeShowNewsNotify(d) -> void:
	if not is_instance_valid(_notify) or _isNewsNotifyMuted(_currentTab):
		return
	var newsList := NocIndexData.getInstance().getNews()
	var n = d.news if d and d.has("news") else (newsList[0] if not newsList.is_empty() else null)
	if not n:
		return
	var tradeOpen := has_node(NocIndexTradePopup.SCENE_NAME)
	_notify.showNews(n, NocIndexNewsNotify.PERCENT_Y_TRADE_POPUP if tradeOpen else null)


func _isNewsNotifyMuted(tabId: int) -> bool:
	return tabId == T.NEWS or tabId == T.RANKING


func repositionNewsNotify(tradeOpen: bool) -> void:
	if is_instance_valid(_notify):
		_notify.reposition(NocIndexNewsNotify.PERCENT_Y_TRADE_POPUP if tradeOpen else null)


func _closeTradePopupIfOpen() -> void:
	var popup := get_node_or_null(NocIndexTradePopup.SCENE_NAME)
	if popup:
		popup.hidePopup()


## milestones have no claim button: reached ones are claimed right away (GDD §2.7)
func _onMilestoneUpdated(d) -> void:
	if d and d.get("claimed", false):
		_milestoneClaimPending = false
		if not (d.get("rewards", []) as Array).is_empty():
			InboxRewardLayer.showLayer(d.rewards)
	if not _milestoneTopupPending:
		_maybeClaimMilestone()


## top-up mRP fills the milestone bar after the pay popup (only on the funding tab)
func _queueTopupMrp(addedMrp) -> void:
	var n := roundi(float(addedMrp))
	if n <= 0 or not _isFundingMilestoneVisible():
		return
	_funding.setMilestoneRefreshLocked(true)
	_milestoneTopupPending = true
	_pendingMrpCollect += n
	_startPendingCandleWatch()


func _isFundingMilestoneVisible() -> bool:
	return _currentTab == T.FUNDING and is_instance_valid(_funding) and _funding.visible


func _maybeClaimMilestone() -> void:
	if _milestoneClaimPending or not NocIndexData.getInstance().hasMilestoneClaimable():
		return
	_milestoneClaimPending = true
	NocIndexNetworkHandler.getInstance().sendClaimMilestoneReward(0)


## free candles: the HUD keeps the old number, the popup closes -> collect -> trade suggestion
func _showFreeCandlePopup(amount: float) -> void:
	if not (amount > 0):
		return
	_header.freezeCandleBy(amount)
	var popup := NocIndexFreeCandlePopup.create()
	popup.setCandle(amount)
	popup.setCallback(func():
		var fromPos = popup.getCandleWorldPos()
		playCandleCollect(fromPos, amount, func():
			_header.unfreezeCandle()
			_showTradeSuggestPopup(amount)))
	popup.showPopup(self)


func _showTradeSuggestPopup(amount: float) -> void:
	var data := NocIndexData.getInstance()
	if data.isTutorialActive() or not data.isInSession() or data.getItems().is_empty():
		return
	NocIndexTradeSuggestPopup.create().setCandle(amount).showPopup(self)


func _flushPendingFreeCandle() -> void:
	if _pendingFreeCandle > 0:
		var amount := _pendingFreeCandle
		_pendingFreeCandle = 0
		_showFreeCandlePopup(amount)


# ──────────────────────── Collect effects ────────────────────────

## candles burst at fromWorldPos (null = bottom middle) and fly to the HUD candle icon
func playCandleCollect(fromWorldPos, amount: float, onArrive: Callable = Callable()) -> void:
	var frozen := _sellCandleFrozen
	_sellCandleFrozen = false
	var arrive := func():
		if frozen and is_instance_valid(_header):
			_header.unfreezeCandle()
		if onArrive.is_valid():
			onArrive.call()
	var desNode := _header.getCandleHudNode() if _header else null
	if not (amount > 0) or not is_instance_valid(desNode):
		arrive.call()
		return
	var win := GameUtils.getWinSize(self)
	if fromWorldPos == null:
		fromWorldPos = Vector2(win.x * 0.5, win.y * 0.3)
	GameUtils.collectItem(NocIndexConstants.CandleItemId, amount, fromWorldPos, desNode, _collectParent(), 0, arrive)


func playRankingPointCollect(fromWorldPos, amount: float, onArrive: Callable = Callable()) -> void:
	_playNocIndexPointCollect("icons/icon_tokennen.png", amount, "RP", fromWorldPos, _tabBar.getRankingHudNode(),
		onArrive, "icons/icon_tokennen.png")


## a ranking score change after a price phase: only "±N" at the ranking tab icon
func playRankingScoreDelta(delta) -> void:
	var d := roundi(float(delta))
	if d == 0:
		return
	var desNode := _tabBar.getRankingHudNode()
	if not is_instance_valid(desNode):
		return
	_pulseCollectTarget(desNode)
	_showPointCollectText(_clampCollectPos(GameUtils.getWorldPosition(desNode)), d, "", "icons/icon_tokennen.png")


## a daily ranking reward item flies from fromPos to the header (candles to the HUD)
func playRewardItemCollect(itemId: int, amount: float, fromPos, delay: float = 0.0) -> void:
	var n := roundi(amount)
	if n <= 0:
		return
	if itemId == NocIndexConstants.CandleItemId:
		playCandleCollect(fromPos, n)
		return
	_playItemCollectTo(itemId, n, fromPos, _defaultRewardCollectPos(), delay)


func _defaultRewardCollectPos() -> Vector2:
	var win := GameUtils.getWinSize(self)
	return _clampCollectPos(Vector2(win.x * 0.5, win.y - 60))


func _playItemCollectTo(itemId: int, amount: int, fromPos, toPos: Vector2, delay: float) -> void:
	var win := GameUtils.getWinSize(self)
	if fromPos == null:
		fromPos = Vector2(win.x * 0.5, win.y * 0.3)
	var frames := GameUtils.getAnimFrames(itemId)
	if frames.is_empty() or ResMgr.getFrame(str(frames[0])) == null:
		var icon := ItemUtils.getItemImage(itemId)
		if icon != "" and ResMgr.getFrame(icon):
			frames = [icon]
	if frames.is_empty():
		return
	var spriteAmount := GameUtils._getItemAmountForCollectingAmin(itemId, amount)
	var parent := _collectParent()
	ActionUtils.collectItems(parent, "noc_index_reward_" + str(itemId), frames, spriteAmount, fromPos, toPos,
		Callable(), 1, RewardActions.ICON_DESIGN_SIZE, null,
		func(): GameUtils.animEarnItem(itemId, amount, parent, toPos, 0), Callable(), delay)


func playMilestonePointCollect(fromWorldPos, amount: float, onArrive: Callable = Callable()) -> void:
	var desNode = _funding.getMilestoneHudNode() if is_instance_valid(_funding) else null
	_playNocIndexPointCollect("icons/icon_TangTruong.png", amount, Localization.text("txt_noc_index_ranking_point"),
		fromWorldPos, desNode, onArrive)


## RP / mRP icons fly to desNode, then "+N" (with an icon instead of the suffix when given)
func _playNocIndexPointCollect(frameKey: String, amount: float, suffix: String, fromWorldPos, desNode, onArrive: Callable,
		textIconFrame: String = "") -> void:
	var n := roundi(amount)
	if n <= 0 or not is_instance_valid(desNode):
		if onArrive.is_valid():
			onArrive.call()
		return
	var win := GameUtils.getWinSize(self)
	if fromWorldPos == null:
		fromWorldPos = Vector2(win.x * 0.5, win.y * 0.3)
	var toPos := _clampCollectPos(GameUtils.getWorldPosition(desNode))
	ActionUtils.collectItems(_collectParent(), "noc_index_collect_" + suffix, [frameKey], clampi(n, 1, 15), fromWorldPos,
		toPos, func(): _pulseCollectTarget(desNode), 1, Vector2(46, 46), null,
		func():
			_showPointCollectText(toPos, n, "" if textIconFrame != "" else suffix, textIconFrame)
			if onArrive.is_valid():
				onArrive.call(), Callable(), 0, COLLECT_Z)


## the current screen (the lobby HUD would hide effects drawn inside the overlay); its origin is the world origin
func _collectParent() -> Node:
	var s := ScreenMgr.getCurrScreen()
	return s if is_instance_valid(s) else self


## keep the target (and the "+N" rising above it) on screen
func _clampCollectPos(pos: Vector2) -> Vector2:
	var win := GameUtils.getWinSize(self)
	return Vector2(clampf(pos.x, COLLECT_SIDE_MARGIN, win.x - COLLECT_SIDE_MARGIN),
		clampf(pos.y, COLLECT_SIDE_MARGIN, win.y - COLLECT_TOP_MARGIN))


func _pulseCollectTarget(node: CanvasItem) -> void:
	if not is_instance_valid(node) or node.has_meta(&"_nocPulse"):
		return
	node.set_meta(&"_nocPulse", true)
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5
	var s: Vector2 = node.scale
	var t := node.create_tween()
	t.tween_property(node, "scale", s + Vector2(0.12, 0.12), 0.06)
	t.tween_property(node, "scale", s, 0.08)
	t.tween_callback(func(): node.remove_meta(&"_nocPulse"))


## "±N" (+ suffix or an icon) at the target: green rising, red falling; pops, holds, fades
func _showPointCollectText(toPos: Vector2, amount: int, suffix: String, iconFrame: String = "") -> void:
	var loss := amount < 0
	var body := ("-" if loss else "+") + MeowUtils.formatNumber(absi(amount), COLLECT_TEXT_MAX_CHARS, true)
	var txt := Utility.createText(body + " " + suffix if suffix != "" else body,
		COLLECT_TEXT_SIZE_ICON if iconFrame != "" else COLLECT_TEXT_SIZE)
	Utility.setTextColor(txt, COLLECT_TEXT_LOSS if loss else COLLECT_TEXT_GAIN)
	Utility.setOutline(txt, COLLECT_TEXT_LOSS_OUTLINE if loss else COLLECT_TEXT_GAIN_OUTLINE, 2)
	txt.size = txt.get_combined_minimum_size()
	var node := Node2D.new()
	node.z_index = COLLECT_TEXT_Z
	node.add_child(txt)
	var width := txt.size.x
	var tex := ResMgr.getFrame(iconFrame) if iconFrame != "" else null
	if tex:
		var icon := Sprite2D.new()
		icon.texture = tex
		var mx := maxf(tex.get_size().x, tex.get_size().y)
		if mx > 0:
			icon.scale = Vector2.ONE * COLLECT_TEXT_ICON_SIZE / mx
		var iconW := tex.get_size().x * icon.scale.x
		var total := width + COLLECT_TEXT_ICON_GAP + iconW
		txt.position = Vector2(-total / 2, -txt.size.y / 2)
		icon.position = Vector2(total / 2 - iconW / 2, 0)
		node.add_child(icon)
		width = total
	else:
		txt.position = -txt.size / 2
	var parent := _collectParent()
	parent.add_child(node)
	node.position = GameUtils.toLocal(parent, _clampCollectTextX(toPos, width))
	node.scale = Vector2.ONE * COLLECT_TEXT_POP_FROM
	node.create_tween().tween_property(node, "scale", Vector2.ONE, COLLECT_TEXT_POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var t := node.create_tween()
	t.tween_property(node, "position:y", COLLECT_TEXT_MOVE_Y if loss else -COLLECT_TEXT_MOVE_Y,
		COLLECT_TEXT_HOLD + COLLECT_TEXT_FADE).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(node, "modulate:a", 0.0, COLLECT_TEXT_FADE).set_delay(COLLECT_TEXT_HOLD)
	t.tween_callback(node.queue_free)


func _clampCollectTextX(pos: Vector2, width: float) -> Vector2:
	var w := GameUtils.getWinSize(self).x
	var half := width * 0.5 + COLLECT_TEXT_SIDE_MARGIN
	var x := w * 0.5 if half * 2 > w else clampf(pos.x, half, w - half)
	return Vector2(x, pos.y)


# ──────────────────────── Deferred top-up collect ────────────────────────

## a pay popup still covers the HUD (or the window right after the push is still open)
func _isPaySuccessPopupShowing() -> bool:
	var parent := PopupManager.getParentForPopup()
	var hasPopup := is_instance_valid(parent) and (parent.has_node("popup_buy_success") or parent.has_node("InboxRewardLayer"))
	if hasPopup:
		_paySawPopup = true
		return true
	if _paySawPopup:
		return false
	return Time.get_ticks_msec() < _payWindowUntil


func _startPendingCandleWatch() -> void:
	if _pendingCandleTimer:
		return
	_pendingCandleTimer = Timer.new()
	_pendingCandleTimer.wait_time = 0.3
	add_child(_pendingCandleTimer)
	_pendingCandleTimer.timeout.connect(func():
		if _pendingCandleCollect <= 0 and _pendingMrpCollect <= 0:
			_stopPendingCandleWatch()
			return
		if not _isPaySuccessPopupShowing():
			_flushPendingCandle()
			_flushPendingMrp()
			_stopPendingCandleWatch())
	_pendingCandleTimer.start()


func _stopPendingCandleWatch() -> void:
	if _pendingCandleTimer:
		_pendingCandleTimer.queue_free()
		_pendingCandleTimer = null


func _flushPendingCandle() -> void:
	if _pendingCandleCollect > 0:
		if _paySawPopup and is_instance_valid(_funding):
			_funding.playHappyOnce()
		playCandleCollect(null, _pendingCandleCollect, func():
			_header.unfreezeCandle()
			if NocIndexData.getInstance().isTutorialActive():
				EventBus.dispatchCustomEvent(EV.TutorialCandleArrived))
		_pendingCandleCollect = 0
	else:
		_header.unfreezeCandle()
	_paySawPopup = false
	_payWindowUntil = 0


func _flushPendingMrp() -> void:
	if not (_pendingMrpCollect > 0):
		if _milestoneTopupPending:
			_finishTopupMilestone()
		return
	var amount := _pendingMrpCollect
	_pendingMrpCollect = 0
	var state := {finished = false}
	var finish := func():
		if state.finished:
			return
		state.finished = true
		_finishTopupMilestone()
	# earnScore may not call back at the max milestone: timeout so the bar does not stay locked
	get_tree().create_timer(MILESTONE_FILL_TIMEOUT).timeout.connect(func():
		if is_instance_valid(self):
			finish.call())
	playMilestonePointCollect(null, amount, func():
		if is_instance_valid(_funding):
			_funding.earnMilestone(amount, finish)
		else:
			finish.call())


func _finishTopupMilestone() -> void:
	if is_instance_valid(_funding):
		_funding.setMilestoneRefreshLocked(false)
		_funding.refreshMilestone()
	_milestoneTopupPending = false
	_maybeClaimMilestone()


# ──────────────────────── Session settle ────────────────────────

## a settled session: auto-claim first (GDD §2.3); the reward popup comes with the claim response
func _onSettleReceived(claim) -> void:
	var data := NocIndexData.getInstance()
	var inTutorial := data.isTutorialActive() or data.shouldRunTutorial()
	if not inTutorial:
		_header.syncData()
	if not claim:
		return
	if claim.get("claimFailed", false):
		_claimRequesting = false
		return
	if claim.get("claimed", false):
		_claimRequesting = false
		_enterRequested = false
		if inTutorial:
			_pendingSettleClaim = claim
			return
		_showSessionClaimDone(claim)
		return
	if inTutorial:
		return
	_autoClaimSessionReward(claim)


func _flushPendingSettle() -> void:
	var claim = _pendingSettleClaim
	if not claim:
		return
	var data := NocIndexData.getInstance()
	if data.isTutorialActive() or data.shouldRunTutorial():
		return
	_pendingSettleClaim = null
	_showSessionClaimDone(claim)


func _autoClaimSessionReward(claim) -> void:
	if not claim or not claim.get("sessionId", 0) or _claimRequesting:
		return
	_claimRequesting = true
	NocIndexNetworkHandler.getInstance().sendClaimSessionReward(claim.sessionId)


## rewards popup (or a message when the session only gave RP) -> RP collect -> free candle -> next session
func _showSessionClaimDone(claim) -> void:
	var rp := roundi(float(claim.get("settlementRp", 0)))
	var onDone := func(fromPos = null):
		_closeTradePopupIfOpen()
		_playSettlementRpCollect(rp, fromPos, func():
			_flushPendingFreeCandle()
			_maybeEnterSession())
	var rewards: Array = claim.get("rewards", [])
	if not rewards.is_empty():
		var popup := NocIndexRewardsPopup.create()
		popup.setRewards(rewards)
		popup.setFinalCandle(claim.get("finalSessionCandle", 0))
		popup.setSessionSummary(claim.get("openingCandleCapital", 0), claim.get("finalAssetCandle", 0),
			claim.get("settlementPnlCandle", 0), claim.get("settlementPnlRateBps", 0))
		popup.setCallback(onDone)
		popup.showPopup(self)
		return
	_showSessionClaimMessage(func(): onDone.call(null))


func _playSettlementRpCollect(rp: int, fromPos, onComplete: Callable) -> void:
	if rp <= 0:
		onComplete.call()
		return
	playRankingPointCollect(fromPos, rp, func():
		_refreshRankingAfterSettle()
		onComplete.call())


func _refreshRankingAfterSettle() -> void:
	_tabBar.syncBadges()
	EventBus.dispatchCustomEvent(EV.RankingUpdated)


## message box "claimed" with a "Nhận" button; OK or close both continue
func _showSessionClaimMessage(onDone: Callable) -> void:
	var state := {handled = false}
	var finish := func():
		if state.handled:
			return
		state.handled = true
		onDone.call()
	var popup := PopupManager.inform(Localization.text("txt_noc_index_claim_done"), "", finish)
	if popup and popup.has_method(&"setTextBtnOk"):
		popup.setTextBtnOk(Localization.text("TXT_CLAIM"))
	if popup:
		popup.tree_exited.connect(finish)


## enter the session when not in one and the door is open (or run the tutorial first)
func _maybeEnterSession() -> void:
	var data := NocIndexData.getInstance()
	if data.shouldRunTutorial() and not data.isTutorialActive():
		NocIndexTutorialManager.getInstance().start(self)
		return
	if data.isTutorialActive():
		return
	var pending = data.getPendingSessionClaim()
	if pending:
		_autoClaimSessionReward(pending)
		return
	if _enterRequested or data.isInSession() or data.isEnterClosed():
		return
	_enterRequested = true
	NocIndexNetworkHandler.getInstance().sendEnterSession(data.getSelectedRewardItemId())


func _switchTab(tabId: int) -> void:
	_currentTab = tabId
	_tabBar.setActiveTab(tabId)
	if _isNewsNotifyMuted(tabId) and is_instance_valid(_notify):
		_notify.hideNews()
	_header.setTimeBarVisible(not (tabId == T.RANKING or tabId == T.FUNDING), true)
	_header.setRankingTotalVisible(tabId == T.RANKING)
	if is_instance_valid(_iconOffer):
		_iconOffer.setTabAllowed(tabId == T.MARKET)
	if tabId == T.RANKING:
		_resetRankingEndPoll()
		requestRanking("scene:tabRanking")
	_renderTab(tabId)


## NocIndexManager.openAndClaimDailyRanking while the scene is open
func consumeOpenDailyRankingClaim() -> void:
	_tryOpenDailyRankingClaim(true)


## the embedded ranking claim (NocIndexManager.openAndClaimDailyRanking): the ranking tab, then the claim once the
## info says the session is entered (or entering is closed); no pending reward = nothing to claim
func _tryOpenDailyRankingClaim(force: bool = false) -> void:
	var manager := NocIndexManager.getInstance()
	if not force and not manager.hasOpenDailyRankingClaimPending():
		return
	_switchTab(T.RANKING)
	var data := NocIndexData.getInstance()
	if not data.getPendingDailyRankingReward():
		manager.clearOpenDailyRankingClaimPending()
		return
	if not data.isInSession() and not data.isEnterClosed():
		return
	manager.clearOpenDailyRankingClaimPending()
	claimDailyRankingByUser()


## the user taps "Nhận" on the closed ranking (asks first when the session ends in <= 2 min)
func claimDailyRankingByUser() -> void:
	var data := NocIndexData.getInstance()
	var pending = data.getPendingDailyRankingReward()
	if not pending or _dailyClaimRequesting:
		return
	if data.isSessionEndingSoon():
		NocIndexConfirmPopup.showRemainTimeConfirm("txt_noc_index_claim_ranking", func(): _sendClaimDailyRanking(pending.rewardId))
		return
	_sendClaimDailyRanking(pending.rewardId)


func _sendClaimDailyRanking(rewardId: int) -> void:
	if _dailyClaimRequesting:
		return
	_dailyClaimRequesting = true
	NocIndexNetworkHandler.getInstance().sendClaimDailyRankingReward(rewardId)


## auto-claim the free candles only right after the tutorial; otherwise the user claims them on the funding tab
func _maybeClaimFreeCandle() -> void:
	var data := NocIndexData.getInstance()
	if data.isTutorialActive() or data.shouldRunTutorial():
		_tutorialWasActive = true
		return
	if not _tutorialWasActive or _freeClaimDone or not data.isInSession():
		return
	if not data.isFreeSessionCandleAvailable():
		_tutorialWasActive = false
		return
	if data.isSessionEndingSoon():
		if _freeGiftConfirmShown:
			return
		_freeGiftConfirmShown = true
		NocIndexConfirmPopup.showRemainTimeConfirm("txt_noc_index_claim_candle", func():
			_tutorialWasActive = false
			_sendClaimFreeCandle())
		return
	_tutorialWasActive = false
	_sendClaimFreeCandle()


func _sendClaimFreeCandle() -> void:
	if _freeClaimDone:
		return
	_freeClaimDone = true
	NocIndexNetworkHandler.getInstance().sendClaimDailyFreeCandle()


## the free candle panel (funding tab); enters the session first when needed
func claimFreeCandleByUser() -> void:
	var data := NocIndexData.getInstance()
	if data.isTutorialActive() or not data.isFreeCandleReady():
		return
	if not data.isInSession():
		_maybeEnterSession()
		return
	var send := func():
		_freeClaimDone = false
		_sendClaimFreeCandle()
	if data.isSessionEndingSoon():
		NocIndexConfirmPopup.showRemainTimeConfirm("txt_noc_index_claim_candle", send)
		return
	send.call()


func _onDailyRankingClaimed(d) -> void:
	_dailyClaimRequesting = false
	_tabBar.syncBadges()
	if not d or d.get("claimFailed", false):
		return
	var rewards: Array = d.get("rewards", [])
	var popup := NocIndexRankingRewardsPopup.create()
	popup.setInfo(rewards, d.get("rank", 0))
	popup.setCallback(func(): _openBlindBoxRewards(rewards))
	popup.showPopup(self)


## blind boxes among the rewards: reload the inventory (opens them through the global flow)
func _openBlindBoxRewards(rewards: Array) -> void:
	for r in rewards:
		if ItemsManager.getInstance().checkItemGroup(r.getID(), ItemConstants.GROUP.BLIND_BOX):
			LobbyModule.getInstance().sendUpdateInventory()
			return


## the tabs are in the layout: show one, fit it the first time, refresh it when selected again
func _renderTab(tabId: int) -> void:
	_applyTabBg(tabId)
	var sz := (ui("_layoutBody") as Control).size
	for pair in [[T.MARKET, _market], [T.NEWS, _news], [T.RANKING, _ranking], [T.FUNDING, _funding]]:
		var node = pair[1]
		if not is_instance_valid(node):
			continue
		var active: bool = pair[0] == tabId
		node.visible = active
		if active and not node.has_meta(&"_nocFitted"):
			node.set_meta(&"_nocFitted", true)
			node.fit(sz)
		elif active:
			node.onTabSelected()
	_marketTab = _market if tabId == T.MARKET else null


func _applyTabBg(tabId: int) -> void:
	UIUtils.loadTexture(ui("_imgBgr"), TAB_BG.get(tabId, DEFAULT_BG))


func _onClose() -> void:
	queue_free()


## added to the current screen (z 0 like the JS: the common popups stay above)
func showScene() -> void:
	var parent := ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent) or parent.has_node(SCENE_NAME):
		return
	parent.add_child(self)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	NocIndexManager.getInstance().setScene(self)
	NocIndexNetworkHandler.getInstance().clearPriceRequestPending()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layoutScene()
	_switchTab(T.MARKET)
	_layoutOfferWithTimer()
	Sound.playMusic(SoundEffects.soundMusic_noc_index, true)
	_tickTimer = Timer.new()
	_tickTimer.wait_time = 1.0
	add_child(_tickTimer)
	_tickTimer.timeout.connect(func():
		_checkPriceTickDue()
		_checkRankingEndDue())
	_tickTimer.start()


# ──────────────────────── Ranking polls ────────────────────────

## the only place that asks for a ranking snapshot (deduped by minGapMs)
func requestRanking(reason: String, minGapMs: int = 0) -> bool:
	var data := NocIndexData.getInstance()
	if not data.isAvailable() or data.isTutorialActive():
		return false
	var gap := minGapMs if minGapMs > 0 else RANKING_REQ_MIN_GAP_MS
	var now := Time.get_ticks_msec()
	if _rankingLastReqMs > 0 and now - _rankingLastReqMs < gap:
		return false
	_rankingLastReqMs = now
	NocIndexNetworkHandler.getInstance().sendRankingRequest(reason)
	return true


## a price phase changes the scores: ask one beat later (the server re-scores first)
func _scheduleRankingAfterTick() -> void:
	var t := get_tree().create_timer(RANKING_REQ_AFTER_TICK)
	_rankingReqTimer = t
	t.timeout.connect(func():
		if _rankingReqTimer == t and is_instance_valid(self):
			requestRanking("scene:priceTick"))


## no "ranking ended" push: poll after the reset time (grace, then backoff, at most RANKING_END_MAX_REQ)
func _checkRankingEndDue() -> void:
	var data := NocIndexData.getInstance()
	if not data.isAvailable() or data.isTutorialActive():
		return
	var resetTs := data.getRankingResetTs()
	if not (resetTs > 0):
		return
	if NocIndexUtils.nowMs() < resetTs:
		_resetRankingEndPoll()
		return
	if _rankingEndReqCount >= RANKING_END_MAX_REQ:
		return
	var now := Time.get_ticks_msec()
	if _rankingEndNextReqMs <= 0:
		_rankingEndNextReqMs = now + RANKING_END_GRACE_MS
		return
	if now < _rankingEndNextReqMs:
		return
	if not requestRanking("scene:endDue", RANKING_END_POLL_MS):
		return
	_rankingEndReqCount += 1
	_rankingEndNextReqMs = now + mini(RANKING_END_POLL_MS * maxi(1, _rankingEndReqCount), RANKING_END_POLL_MAX_MS)


func _resetRankingEndPoll() -> void:
	_rankingEndReqCount = 0
	_rankingEndNextReqMs = 0


## a price request when the tick countdown reaches 0 (after the end: until the server settles the session)
func _checkPriceTickDue() -> void:
	var data := NocIndexData.getInstance()
	if not data.isAvailable() or _sessionEnded or data.isTutorialActive() or data.getNextTickTs() <= 0:
		return
	if NocIndexUtils.nowMs() >= data.getSessionEndTs():
		if data.isInSession() and not data.getPendingSessionClaim():
			NocIndexNetworkHandler.getInstance().sendPriceUpdateRequest()
		return
	if data.getNextTickMs() > 0:
		return
	NocIndexNetworkHandler.getInstance().sendPriceUpdateRequest()


## SESSION_ENDED: stop polling + popup; closing it asks the info again
func _onSessionEnded() -> void:
	if _sessionEnded:
		return
	_sessionEnded = true
	var popup := NocIndexSessionEndedPopup.create()
	popup.setCallback(_onSessionEndedAck)
	popup.showPopup(self)


func _onSessionEndedAck() -> void:
	_closeTradePopupIfOpen()
	_enterRequested = false
	NocIndexNetworkHandler.getInstance().sendInfoRequest()


## the NocIndex rewards are given server side: reload the profile, back to the lobby music
func _exit_tree() -> void:
	_stopPendingCandleWatch()
	if NocIndexManager.getInstance().getScene() == self:
		NocIndexManager.getInstance().setScene(null)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	var screen := ScreenMgr.getCurrScreen()
	if screen and screen.has_method(&"playMusic"):
		screen.playMusic()
