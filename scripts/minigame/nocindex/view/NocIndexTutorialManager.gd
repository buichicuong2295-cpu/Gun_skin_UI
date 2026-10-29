## NocIndexTutorialManager — ported from src/game/mini-game/menu/nocindex/view/tutorial/NocIndexTutorialManager.js
## Newcomer onboarding (11 steps, 0-10) on NocIndexTutorialLayer over the real scene. Sandbox: fixed fake prices
## 11 -> 10 -> 15, trades simulated locally through the quick buttons (all in / sell all), no trade popup. Only START
## and the newcomer reward CLAIM hit the server (the candles + reward are real). Highlight = reparent above the dim.
class_name NocIndexTutorialManager
extends RefCounted

const LAYER_Z := 4000  # JS 10000; Godot z_index stops at 4096
const DEFAULT_SCRIPT := [11, 10, 15]
const FAKE_SESSION_MS := 10 * 60 * 1000
const GRANT_FALLBACK_SEC := 3.0
const CANDLE_WORD_SIZE := 28
const CANDLE_ICON_TAG := "<img src=#icons/icon_tokennen.png width=30 height=30>"
const S := NocIndexConstants.TutorialStep
const EV := NocIndexConstants.Event

static var _instance: NocIndexTutorialManager = null

var _scene = null
var _layer: NocIndexTutorialLayer = null
var _step := -1
var _commodity: NocIndexData.Item = null
var _script: Array = []
## [[event, callable]]
var _listeners: Array = []
var _running := false
var _tick := 0
var _canOpenTrade := true
var _rewardPopup: NocIndexChangeRewardPopup = null
var _headerOrigIndex := -1


static func getInstance() -> NocIndexTutorialManager:
	if _instance == null:
		_instance = NocIndexTutorialManager.new()
	return _instance


func start(scene) -> void:
	if _running:
		return
	var data := NocIndexData.getInstance()
	var tut := data.getTutorial()
	if not tut or not tut.shouldRun():
		return
	_scene = scene
	_running = true
	_listeners = []
	_tick = 0
	data.setTutorialActive(true)
	# not the server price script: the BUY step must sit on the bottom 10 and the chart show 11 -> 10 -> 15
	_script = DEFAULT_SCRIPT.duplicate()
	_canOpenTrade = true
	_setupSandbox()
	_layer = NocIndexTutorialLayer.create()
	var parent := ScreenMgr.getCurrScreen()
	if is_instance_valid(parent):
		# last child (input) + drawn above the z-indexed bits of the scene (chart dots / masks)
		_layer.z_index = LAYER_Z
		parent.add_child(_layer)
	# resume: the server already gave the candles -> straight to MARKET (with the sandbox balance back)
	var resumeStep: int = S.MARKET if tut.isCandleGranted() else S.WELCOME
	if resumeStep == S.MARKET:
		data.setCandleBalance(maxf(tut.getStartCandle(), ceilf(_buyPrice())))
		EventBus.dispatchCustomEvent(EV.UpdateAsset)
	_go(resumeStep)


## the live list replaced by ONE sandbox commodity (FUEL): nothing owned, clean history, % = 0
func _setupSandbox() -> void:
	var data := NocIndexData.getInstance()
	var fuelId: int = NocIndexConstants.Commodity.FUEL
	_tick = 0
	var px := roundi(_startPrice() * NocIndexConstants.PriceScale)
	var cfg = NocIndexConstants.ItemConfig.get(fuelId)
	var item := NocIndexData.Item.new()
	item.setID(fuelId)
	item.setName(Localization.text(cfg.name) if cfg else "")
	item.setIcon(cfg.icon if cfg else "")
	item.setQuantity(0)
	item.setAvgCostX(0)
	item.setPreviousPriceX(px)
	item.setCurrentPriceX(px, _tick)
	data.setItems([item])
	_commodity = item
	data.setCandleBalance(0)  # step 1 gives the candles
	# fake session clock frozen at 10:00 until the SESSION step ("each session lasts 10 minutes")
	_seedSessionClock()
	data.freezeSessionRemain(FAKE_SESSION_MS)
	# InfoLoaded: the scene rebuilds the tabs from the new list
	EventBus.dispatchCustomEvent(EV.InfoLoaded)
	EventBus.dispatchCustomEvent(EV.UpdateAsset)


func _seedSessionClock() -> void:
	var now := NocIndexUtils.nowMs()
	NocIndexData.getInstance().overrideSessionTimes(now, now + FAKE_SESSION_MS, now + NocIndexConstants.PriceTickMs)


## 11 (open) -> 10 (bottom, BUY) -> 15 (top, SELL): by value, not by index
func _startPrice() -> float: return _script[0] if _script.size() >= 1 else 11.0
func _buyPrice() -> float: return _script.min() if not _script.is_empty() else 10.0
func _sellPrice() -> float: return _script.max() if not _script.is_empty() else 15.0
func getPriceScript() -> Array: return (_script if not _script.is_empty() else DEFAULT_SCRIPT).duplicate()


## fake price + a tick (the "next price in" clock full again)
func _setPrice(candle: float) -> void:
	var item := _commodity
	if not item:
		return
	item.setPreviousPriceX(item.getCurrentPriceX())
	_tick += 1
	item.setCurrentPriceX(roundi(candle * NocIndexConstants.PriceScale), _tick)
	var data := NocIndexData.getInstance()
	data.overrideSessionTimes(data.getSessionStartTs(), data.getSessionEndTs(),
		NocIndexUtils.nowMs() + NocIndexConstants.PriceTickMs)
	EventBus.dispatchCustomEvent(EV.PriceUpdated)
	EventBus.dispatchCustomEvent(EV.UpdateAsset)


# ──────────────────────── Trade sandbox ────────────────────────

## NocIndexTradeAction.submit comes here instead of the server while the tutorial runs
func handleSandboxTrade(item: NocIndexData.Item, side: int, qty: int, cb: Callable = Callable()) -> void:
	if not item:
		item = _commodity
	if item:
		_sandboxTrade(item, side, qty if qty else 1)
	if cb.is_valid():
		cb.call(ProtoEnum.nocindex.NocIndexResult.NOCINDEX_RESULT_SUCCESS)


func _sandboxTrade(item: NocIndexData.Item, side: int, qty: int) -> void:
	var data := NocIndexData.getInstance()
	var priceX := item.getCurrentPriceX()
	var costCandle := roundf(qty * item.getCurrentPrice())
	if side == NocIndexConstants.TradeSide.BUY:
		data.setCandleBalance(maxf(0, data.getCandleBalance() - costCandle))
		item.applyBuy(qty, priceX)
	else:
		data.setCandleBalance(data.getCandleBalance() + costCandle)
		item.applySell(qty)
	EventBus.dispatchCustomEvent(EV.BalanceChanged)
	EventBus.dispatchCustomEvent(EV.TradeExecuted, {commodity = item.getID()})
	EventBus.dispatchCustomEvent(EV.UpdateAsset)


## the styled "Nến" put into the tutorial texts (txt_noc_candle_format: %d = size, {icon} = the candle icon)
func _candleLabel() -> String:
	var fmt := Localization.text("txt_noc_candle_format")
	return StrUtils.formatStr(fmt.replace("{icon}", CANDLE_ICON_TAG), [CANDLE_WORD_SIZE])


# ──────────────────────── Step machine ────────────────────────

func _go(step: int) -> void:
	if not _running or not is_instance_valid(_layer):
		return
	_step = step
	match step:
		S.WELCOME:
			_layer.reset()
			_layer.showWelcome(Localization.text("txt_noc_tut_welcome"), _onStart, _onSkip)

		S.GRANT_CANDLE:
			# balance >= the buy price, or "Tất tay" buys 0 at MARKET
			var gData := NocIndexData.getInstance()
			var gTut := gData.getTutorial()
			gData.setCandleBalance(maxf(gTut.getStartCandle() if gTut else 0.0, ceilf(_buyPrice())))
			EventBus.dispatchCustomEvent(EV.UpdateAsset)
			# the candles fly to the HUD (drawn in the scene, under the dim): dim back once they arrive
			_layer.reset()
			_layer.setDimVisible(false)
			var shown := [false]
			var showGrantStep := func(_d = null):
				if shown[0] or not is_instance_valid(_layer):
					return
				shown[0] = true
				_layer.setDimVisible(true)
				_layer.showStep({
					target = _node("candle"), hand = true,
					noInput = true,  # only to look at: the candle HUD opens the funding tab
					handAnchor = Vector2(0.5, 0.5), handDpos = Vector2(-40, -40),
					tooltip = StrUtils.formatStr(Localization.text("txt_noc_tut_grant"), [_candleLabel()]),
					tapToContinue = true, onNext = func(): _go(S.SESSION),
				})
			_once(EV.TutorialCandleArrived, showGrantStep)
			_delay(GRANT_FALLBACK_SEC, showGrantStep)

		S.SESSION:
			var dSess := NocIndexData.getInstance()
			dSess.unfreezeSessionRemain()
			dSess.overrideSessionTimes(dSess.getSessionStartTs(), dSess.getSessionEndTs(),
				NocIndexUtils.nowMs() + NocIndexConstants.PriceTickMs)
			EventBus.dispatchCustomEvent(EV.UpdateAsset)
			_layer.showStep({
				target = _node("session"), hand = true,
				handAnchor = Vector2(0.5, 0),
				noInput = true,
				tooltip = Localization.text("txt_noc_tut_session"),
				tapToContinue = true, onNext = func(): _go(S.MARKET),
			})

		S.MARKET:
			NocIndexData.getInstance().unfreezeSessionRemain()  # the resume path skips SESSION
			# the price dips to the bottom; the hand points at "Tất tay" (no tap to continue). Its place is read when the
			# hand shows: on a resume start() just swapped the list for the sandbox one (InfoLoaded), the market rebuilds
			# and lays out after this (the hand pointed above the button's old place)
			_setPrice(_buyPrice())
			_layer.showStep({
				target = _node("body"),
				targetWorldPos = func(): return _tradeBtnWorldPos(NocIndexConstants.TradeSide.BUY),
				hand = true, handDpos = Vector2(40, -40),
				tooltip = StrUtils.formatStr(Localization.text("txt_noc_tut_market"), [NocIndexConstants.PriceTickMs / 1000]),
			})

		S.PRICE_UP:
			# the market stays lit a moment ("bought"), then the price jumps to the top, then the "Bán sạch" hand
			_canOpenTrade = false
			_layer.showStep({target = _node("body")})
			_delay(0.8, func():
				_setPrice(_sellPrice())
				_delay(0.7, func():
					var pos = _tradeBtnWorldPos(NocIndexConstants.TradeSide.SELL)
					_layer.showTooltip(Localization.text("txt_noc_tut_price_up"))
					if pos != null:
						_layer.showHand(pos, Vector2(40, -40))
					_canOpenTrade = true))

		S.REWARD_MECHANIC:
			# the reward bar is in the header: light the "Đổi" button itself (else the dim eats the tap)
			var rewardBtn = _node("reward")
			var rewardBtnPos = _rewardBtnWorldPos()
			_layer.showStep({
				target = rewardBtn,
				targetWorldPos = rewardBtnPos,
				hand = rewardBtnPos != null, handDpos = Vector2(-40, -40),
				tooltip = StrUtils.formatStr(Localization.text("txt_noc_tut_reward"), [_candleLabel()]),
			})

		S.CLAIM:
			_layer.reset()
			_onClaim()

		S.GRADUATE:
			_layer.showStep({
				tooltip = Localization.text("txt_noc_tut_graduate"),
				tapToContinue = true, onNext = func(): finish(true),
			})


# ──────────────────────── Step actions (server) ────────────────────────

## [start]: START gives the candles -> step 1 once they are in
func _onStart() -> void:
	_once(EV.BalanceChanged, func(_d = null): _go(S.GRANT_CANDLE))
	NocIndexNetworkHandler.getInstance().sendStartTutorial()


func _onSkip() -> void:
	NocIndexNetworkHandler.getInstance().sendSkipTutorial()
	finish(false)


## step 9: the claim answer carries the end-of-session rewards -> popup
func _onClaim() -> void:
	var entry := []
	var cb := func(d):
		if d and d.get("rewardClaimed", false):
			_dropListener(entry[0])
			_showSessionEndReward(d.get("rewards", []))
	entry.append([EV.TutorialUpdated, cb])
	EventBus.addCustomListener(EV.TutorialUpdated, cb)
	_listeners.append(entry[0])
	var itemId := NocIndexData.getInstance().getSelectedRewardItemId()
	if not itemId:
		itemId = NocIndexConstants.RewardItemId.GOLD
	NocIndexNetworkHandler.getInstance().sendClaimTutorialReward(itemId)


## the rewards popup above the overlay (popup mode); no rewards -> graduate
func _showSessionEndReward(rewards: Array) -> void:
	var toGraduate := func():
		if is_instance_valid(_layer):
			_layer.setPopupMode(false)
		_go(S.GRADUATE)
	if rewards.is_empty():
		toGraduate.call()
		return
	if is_instance_valid(_layer):
		_layer.setPopupMode(true)
	var popup := NocIndexRewardsPopup.create()
	popup.setRewards(rewards)
	var tut := NocIndexData.getInstance().getTutorial()
	popup.setFinalCandle(tut.getFinalCandle() if tut else 0.0)
	if tut:
		popup.setSessionSummary(tut.getStartCandle(), tut.getFinalCandle())
	popup.setCallback(func(_p = null): toGraduate.call())
	popup.showPopup()


# ──────────────────────── Hooks from the views ────────────────────────

## market tab taps: only the right quick button of the step trades (sandbox, at once)
##   MARKET + Tất tay -> buy all at the bottom -> PRICE_UP
##   PRICE_UP + Bán sạch -> sell all at the top -> "GIAO DỊCH THÀNH CÔNG" -> REWARD_MECHANIC
func handleTradeButton(item: NocIndexData.Item, side: int) -> void:
	if not _canOpenTrade:
		return
	if not item:
		item = _commodity
	if not item:
		return
	if _step == S.MARKET and side == NocIndexConstants.TradeSide.BUY:
		var qty := NocIndexUtils.maxBuy(NocIndexData.getInstance().getDisplayCandle(), item.getCurrentPrice())
		if qty < 1:
			return
		_canOpenTrade = false
		NocIndexTradeAction.submit(item, NocIndexConstants.TradeSide.BUY, qty, func(ok):
			_canOpenTrade = true
			if ok:
				_go(S.PRICE_UP))
		return
	if _step == S.PRICE_UP and side == NocIndexConstants.TradeSide.SELL:
		var owned := item.getOwnedQty()
		if owned < 1:
			return
		# bubble / hand / dim off first: the sell popup opens inside the sandbox callback
		if is_instance_valid(_layer):
			_layer.reset()
			_layer.setPopupMode(true)
		_canOpenTrade = false
		NocIndexTradeAction.submit(item, NocIndexConstants.TradeSide.SELL, owned, func(ok):
			if not ok:
				_canOpenTrade = true
				if is_instance_valid(_layer):
					_layer.setPopupMode(false)
				return
			_delay(0.1, func(): _goAfterSellPopup(S.REWARD_MECHANIC)))


## once the sell popup closes: dim back + the step (no popup -> go on)
func _goAfterSellPopup(step: int) -> void:
	var advanced := [false]
	var advance := func():
		if advanced[0]:
			return
		advanced[0] = true
		if is_instance_valid(_layer):
			_layer.setPopupMode(false)
		_go(step)
	var popup = _scene.get_node_or_null(NocIndexSellSucessPopup.SCENE_NAME) if is_instance_valid(_scene) else null
	if not is_instance_valid(popup):
		advance.call()
		return
	popup.setHideCallback(advance)


## the reward bar "Đổi" (REWARD_MECHANIC only): the same embedded popup; the hand leads to Gold then "Đổi" -> CLAIM
func handleRewardButton(popup: NocIndexChangeRewardPopup) -> void:
	if _step != S.REWARD_MECHANIC or not is_instance_valid(popup):
		return
	var R := NocIndexConstants.RewardItemId
	var data := NocIndexData.getInstance()
	# taught: Diamond chosen by default -> the hand moves the user to Gold
	data.setSelectedRewardItemId(R.DIAMOND)
	# no closing by hand; the final commit forces Gold
	popup.tutBlockClose = true
	popup.tutCommit = func(): data.setSelectedRewardItemId(R.GOLD)
	var doneGuard := [false]
	popup.tutOnDone = func():
		if popup._selectedItemId != R.GOLD or doneGuard[0]:
			return
		doneGuard[0] = true
		popup.onDoneBase()  # commit (Gold forced) + hide
		popup.setTutorialInputTarget(0, false)
		_restoreRewardPopup(popup, false)  # input stays locked until the hide anim ends
		_restoreHeaderZ()
		_delay(0.15, func():
			if is_instance_valid(popup):
				popup.clearTutorialInputTarget()
			_rewardPopup = null
			if is_instance_valid(_layer):
				_layer.setPopupMode(false)
			_go(S.CLAIM))
	# beat 1: the hand on Gold; Gold picked -> beat 2: the hand on "Đổi"
	popup.tutOnSelect = func(itemId: int):
		if itemId != R.GOLD:
			return
		popup.tutOnSelect = Callable()
		popup.setTutorialInputTarget(0, false)
		if is_instance_valid(_layer):
			_layer.hideHand()
		_delay(0.15, func():
			var p = _nodeWorldPos(popup.ui("_btnDone"))
			if p != null and is_instance_valid(_layer):
				_layer.showHand(p, Vector2(0, -50))
				popup.setTutorialInputTarget(0, true))
	popup.showPopup()
	popup.setTutorialInputTarget(0, false)
	_rewardPopup = popup
	# popup mode: no dim, no tap eating (the popup works as outside the tutorial)
	if is_instance_valid(_layer):
		_layer.clearHighlight()
		_layer.hideHand()
		_layer.hideTooltip()
		_layer.setPopupMode(true)
	_bringHeaderFront()
	_delay(0.35, func():
		var opt = _rewardOption(popup, R.GOLD)
		var p = _nodeWorldPos(opt.ui("_panelContainer") if opt else null)
		if p != null and is_instance_valid(_layer):
			_layer.showHand(p, Vector2(40, -40))
			popup.setTutorialInputTarget(R.GOLD, false))


## the tutorial hooks off the embedded popup
func _restoreRewardPopup(popup: NocIndexChangeRewardPopup, restoreInput: bool = true) -> void:
	if not is_instance_valid(popup):
		return
	if restoreInput:
		popup.clearTutorialInputTarget()
	popup.clearTutorialHooks()


## the header (holding the embedded popup) above the body
func _bringHeaderFront() -> void:
	if not is_instance_valid(_scene) or not is_instance_valid(_scene._header):
		return
	var h: Control = _scene._header
	if _headerOrigIndex < 0:
		_headerOrigIndex = h.get_index()
	h.get_parent().move_child(h, -1)


func _restoreHeaderZ() -> void:
	if _headerOrigIndex < 0:
		return
	if is_instance_valid(_scene) and is_instance_valid(_scene._header):
		var h: Control = _scene._header
		h.get_parent().move_child(h, _headerOrigIndex)
	_headerOrigIndex = -1


func _rewardOption(popup: NocIndexChangeRewardPopup, itemId: int):
	var opts: Array = popup._options if popup else []
	for o in opts:
		if o.getItemId() == itemId:
			return o
	return opts[0] if not opts.is_empty() else null


## global point of a node (its anchor point)
func _nodeWorldPos(node):
	if not is_instance_valid(node):
		return null
	return (node as Control).get_global_transform() * (node as Control).pivot_offset


func _rewardBtnWorldPos():
	if not is_instance_valid(_scene) or not _scene._header:
		return null
	return _nodeWorldPos(_scene._header.getRewardButton())


func _tradeBtnWorldPos(side: int):
	if not is_instance_valid(_scene) or not _scene._marketTab:
		return null
	return _nodeWorldPos(_scene._marketTab.getFirstTradeButton(side))


func _node(key: String) -> Control:
	if not is_instance_valid(_scene):
		return null
	match key:
		"candle": return _scene._header.getCandleHudPanel() if _scene._header else null
		"session": return _scene._header.getSessionNode() if _scene._header else null
		"body": return _scene.ui("_layoutBody")
		"reward": return _scene._header.getRewardButton() if _scene._header else null
	return null


func _once(ev: String, cb: Callable) -> void:
	var entry := []
	var wrapped := func(d = null):
		_dropListener(entry[0])
		cb.call(d)
	entry.append([ev, wrapped])
	EventBus.addCustomListener(ev, wrapped)
	_listeners.append(entry[0])


func _dropListener(entry: Array) -> void:
	_listeners.erase(entry)
	EventBus.removeListener(entry[0], entry[1])


## scheduleOnce on the layer (dropped with it)
func _delay(sec: float, cb: Callable) -> void:
	var layer := _layer
	if not is_instance_valid(layer):
		return
	layer.get_tree().create_timer(sec).timeout.connect(func():
		if is_instance_valid(layer) and layer.is_inside_tree():
			cb.call())


func _removeListeners() -> void:
	for e in _listeners:
		EventBus.removeListener(e[0], e[1])
	_listeners = []


## claimed = the reward taken; false = skipped / left
func finish(_claimed: bool) -> void:
	var scene = _teardown()
	# the real session: a fresh snapshot (the sandbox changed the local data)
	if is_instance_valid(scene):
		scene._enterRequested = false
		NocIndexNetworkHandler.getInstance().sendInfoRequest()


## overlay + embedded popup hooks off, state reset; no network (onDisconnect)
func _teardown():
	_removeListeners()
	NocIndexData.getInstance().unfreezeSessionRemain()
	NocIndexData.getInstance().setTutorialActive(false)
	if is_instance_valid(_rewardPopup):
		_restoreRewardPopup(_rewardPopup)
		_rewardPopup.hidePopup()
	_rewardPopup = null
	_restoreHeaderZ()
	if is_instance_valid(_layer):
		_layer.reset()
		_layer.queue_free()
	_layer = null
	_running = false
	_commodity = null
	var scene = _scene
	_scene = null
	return scene


func isRunning() -> bool: return _running


## lost connection: the overlay goes (the "lost connection" popup must show and take taps); resumes on reopen
func onDisconnect() -> void:
	if not _running:
		return
	_teardown()
