## PinballLayer — ported from src/game/wheel/view/pinball/PinballLayer.js + RootWheelLayer.js (layout Ccs.PinballLayer)
## with PinballTable.js as Table and PinballMilestoneLayout.js (+ ProphecyMilestoneWidgetBehavior) as MilestoneLayout
## over the layout's nested instances. The pinball screen (SCREEN_ID.WHEEL): hold the spring and release to shoot a
## ball (the longer, the stronger: 4 forces) that follows a precomputed path into the hole the server chose; the
## hole's gift jumps to its currency; multiples x1 / x? / x? of the gems per shot; auto shoot; the gems spent fill
## the milestone bar (gifts at 3 next milestones, the popup lists all, reset at a time).
## Not ported: the table's cheat button ("pinballgift;<hole>") and orbit debug (PinballTable._initCheat / _initDebug):
## the JS no longer calls them (removed from PinballTable.ctor in 1cd4ac6bf0), _layoutCheat stays hidden.
## TODO(GĐ3): the summary popup (GAME_FUNCTION.USE_PINBALL_SUMMARY is false), ON_PAY_SUCCESS (shop not ported).
class_name PinballLayer
extends BaseNode

const BTN_RELEASED := "Released"
const BTN_PRESSED := "Pressed"

var table: Table = null
var milestoneWidget: MilestoneLayout = null
var _wheelData: WheelData = null
var _costPerTurn := 0
var _currentBetBtnIdx := -1
var _waitingTouchEndedCnt := 0
var _waitingResults: Array = []
var _waitingMilestoneRewardIds: Array = []
var _targetMilestone := 0.0
var _btns: Array = []
var _txtBtns: Array = []
var _isAutoTurn := false
var _btnTurnPressed := false
var _spinEnabled := true
var _isPlaying := false
var _currentGold := 0.0
var _currentTicket := 0.0
var _currentShell := 0.0
var _hintDelegate: ItemHintDelegate = null


func _init() -> void:
	super()
	name = "PinballLayer"
	syncAllChild(Ccs.PinballLayer)
	# setImageTexture("rating.png", forceLocal): the loose file in particular/, not the login.plist frame
	if hasUi("_imgRating"):
		(ui("_imgRating") as TextureRect).texture = ResMgr.getTexture(Res.rating_png)
	_wheelData = WheelData.getInstance()
	_costPerTurn = _wheelData.getCost()
	table = Table.new(ui("_nodeTable"), self)
	milestoneWidget = MilestoneLayout.new(ui("_milestoneWidget"), self)
	_hintDelegate = ItemHintDelegate.new(ui("_layoutRoot"))
	_localize()
	_initButtons()
	milestoneWidget.setPressedCallback(showMilestonesPopup)
	_initLayoutTutorial()
	_setAuto(false)
	_setBtnSpinEnabled(true)
	PinballConstants.initFromFile()


func _enter_tree() -> void:
	WheelNetworkHandler.getInstance().addDelegate(self)
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.WHEEL, false)
	WheelManager.getInstance().setWheelLayer(self)


func _exit_tree() -> void:
	WheelNetworkHandler.getInstance().removeDelegate(self)
	if WheelManager.getInstance().getWheelLayer() == self:
		WheelManager.getInstance().setWheelLayer(null)


func _ready() -> void:
	_syncData()


func _label(n: String) -> Label:
	return ui(n) as Label


func _setText(n: String, s: String) -> void:
	var c = ui(n)
	if c is Label:
		c.text = s
	elif c != null and c.has_method(&"setString"):
		c.setString(s)


func _localize() -> void:
	_setText("_txtTutSpin", Localization.text("txt_pinball_spin_tut"))
	_setText("_txtTutBet", Localization.text("txt_change_gem_here"))
	_setText("_txtPlayHint", Localization.text("txt_hold_for_stronger"))
	_setText("_txtCostUnit", "/ " + Localization.text("TXT_EVT03_PER_SPIN"))
	_setText("_txtAuto", Localization.text("txt_event_auto"))


func _onTap(c: Control, cb: Callable) -> void:
	if c is BaseButton:
		(c as BaseButton).pressed.connect(cb)
	else:
		GameUtils.initPressableWidget(c, cb)


func _initButtons() -> void:
	_onTap(ui("_btnExit"), _onClickButtonClose)
	_onTap(ui("_btnHelp"), _onClickButtonHelp)
	_onTap(ui("_btnInventory"), func(): InventoryLayer.showInventoryUI())
	_onTap(ui("_btnAuto"), func(): _setAuto(not _isAutoTurn))
	_btns = [ui("_btnMulti0"), ui("_btnMulti1"), ui("_btnMulti2")]
	_txtBtns = [ui("_txtMulti0"), ui("_txtMulti1"), ui("_txtMulti2")]
	for i in _btns.size():
		_onTap(_btns[i], _onClickButtonMulti.bind(i))
	var play: Control = ui("_btnPlay")
	play.mouse_filter = Control.MOUSE_FILTER_STOP
	play.gui_input.connect(_onTouchBtnPlay)


func _initLayoutTutorial() -> void:
	var tut: Control = ui("_layoutTutorial")
	tut.visible = false
	tut.mouse_filter = Control.MOUSE_FILTER_STOP
	tut.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed:
			tut.visible = false)


func showMilestonesPopup() -> void:
	PopupManager.showLayer(PinballMsPopup.new(), "PinballMsPopup")


func _setAuto(value: bool) -> void:
	ui("_imgCheckAutoPlay").visible = value
	var current := _isAutoTurn
	_isAutoTurn = value
	if value and not current and not _btnTurnPressed:
		_runAutoTurn()


func _setMultiData(multiList: Array) -> void:
	for b in _btns:
		b.visible = false
	for i in multiList.size():
		if i >= _btns.size():
			break
		_btns[i].visible = true
		(_txtBtns[i] as Label).text = "x" + MeowUtils.formatNumber(multiList[i], 5, true)
	var visibleBtns := _btns.filter(func(b): return b.visible)
	var layout: Control = ui("_layoutBetButtons")
	var dx := layout.size.x * 0.3
	var n := visibleBtns.size()
	for i in n:
		var b: Control = visibleBtns[i]
		var cx := layout.size.x * 0.5 + (i - (n - 1) * 0.5) * dx
		b.position.x = cx - b.size.x * 0.5


func _setRewards(rewards: Array) -> void:
	var hasItem := false
	for r in rewards:
		if r and not r.getItemId() in [ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.MEDAL]:
			hasItem = true
			break
	ui("_btnInventory").visible = hasItem
	table.syncData(rewards)


func _syncData() -> void:
	_costPerTurn = _wheelData.getCost()
	_wheelData.initSessionData()
	_setMultiData(_wheelData.getSpinOptions())
	_syncCurrency()
	_setRewards(_wheelData.getWheelItems())
	_currentBetBtnIdx = -1
	_onClickButtonMulti(_wheelData.getDefaultMultiIndex())
	milestoneWidget.setData(_wheelData.getCurrentAccumulate(), _wheelData.getMilestones())
	milestoneWidget.setResetTime(_wheelData.getMilestoneResetTime())


func _syncCurrency() -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	_setGold(float(me.get("gold", 0)))
	_setTicket(float(me.get("ticket", 0)))
	_setShell(float(me.get("medal", 0)))


func _setGold(v: float) -> void:
	_currentGold = v
	_label("_txtGold").text = MeowUtils.formatNumber(v, 5, true)


func _setTicket(v: float) -> void:
	_currentTicket = v
	_label("_txtDiamond").text = MeowUtils.formatNumber(v, 5, true)


func _setShell(v: float) -> void:
	_currentShell = v
	_label("_txtShell").text = MeowUtils.formatNumber(v, 5, true)


func _setCost(cost: float) -> void:
	_label("_txtTokenCost").text = MeowUtils.formatNumber(cost, 7, false)


func _setCurrentBetIndex(index: int) -> void:
	if index == _currentBetBtnIdx:
		return
	_currentBetBtnIdx = index
	_wheelData.setMultipleIndex(index)
	for i in _btns.size():
		var b: Control = _btns[i]
		b.pivot_offset = b.size * 0.5
		b.scale = Vector2.ONE if i == index else Vector2.ONE * 0.7


func _setBtnSpinEnabled(enabled: bool) -> void:
	_spinEnabled = enabled
	var play: Control = ui("_btnPlay")
	play.modulate = Color.WHITE if enabled else Color.GRAY
	play.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


func _updateMultiple() -> void:
	var multiple := _getMultiple()
	table.setMultiple(multiple)
	_setCost(_costPerTurn * multiple)


func _setBtnSpinState(state: String) -> void:
	var file := "PinballButtonSpinPressed.png" if state == BTN_PRESSED else "PinballButtonSpin.png"
	var play = ui("_btnPlay")
	if play is TextureButton:
		(play as TextureButton).texture_normal = ResMgr.getTexture(file)
	elif play is TextureRect:
		(play as TextureRect).texture = ResMgr.getTexture(file)


func _onClickButtonHelp() -> void:
	var tut: Control = ui("_layoutTutorial")
	tut.visible = true
	for n in ["_layoutTutBet", "_layoutTutSpin"]:
		var b: Control = ui(n)
		b.modulate.a = 0.0
		b.rotation_degrees = -90
		var t := b.create_tween().set_parallel()
		t.tween_property(b, "modulate:a", 1.0, 0.3)
		t.tween_property(b, "rotation_degrees", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _onClickButtonClose() -> void:
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)


func _getMultiple() -> int:
	return _wheelData.getMultiAtIndex(_currentBetBtnIdx)


## the multiple the gems allow (steps down when not playing): 0 none, -1 wait
func _getPossibleMultiple() -> int:
	var gem := float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0))
	while true:
		var multiple := _getMultiple()
		if multiple * _costPerTurn <= gem:
			return multiple
		if _currentBetBtnIdx <= 0:
			return 0
		if _isPlaying:
			return -1
		_onClickButtonMulti(_currentBetBtnIdx - 1)
	return 0


## the node a gift flies to (gold / gems / shells / the inventory)
func _getDesNodeForReward(itemId: int) -> CanvasItem:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return ui("_iconGold")
		ItemConstants.ITEM_ID.GEM:
			return ui("_iconDiamond")
		ItemConstants.ITEM_ID.MEDAL:
			return ui("_iconShell")
	return ui("_btnInventory")


func _canvasCentre(c: CanvasItem) -> Vector2:
	var local: Vector2 = (c as Control).size * 0.5 if c is Control else Vector2.ZERO
	return c.get_global_transform_with_canvas() * local


func _toLocal(canvasPos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * canvasPos


func _runAutoTurn() -> void:
	if not _spinEnabled or not is_inside_tree():
		return
	if not _onTouchBtnPlayBegan():
		return
	_sendPlayRequest()
	_setBtnSpinState(BTN_PRESSED)
	get_tree().create_timer(randf_range(0.05, 0.15)).timeout.connect(func():
		if is_instance_valid(self):
			_onTouchBtnPlayEnded()
			_setBtnSpinState(BTN_RELEASED))


func _showTurnResult(r: Dictionary) -> void:
	var reward := _wheelData.getItemWithIndex(int(r.get("itemIndex", 0)))
	if reward == null:
		return
	var spent := _getMultiple() * _costPerTurn
	if not milestoneWidget.isMax():
		_runAnimMilestone(spent, float(r.get("milestone", 0)), r.get("milestoneRewards", []))
	_setTicket(float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0)))
	table.releaseSpring()
	table.showTurnResult(table.getForceId(), reward, _onReachReward)
	var cooldown := PinballConstants.AUTO_SHOOT_COOLDOWN_TIME if _isAutoTurn else PinballConstants.SHOOT_COOLDOWN_TIME
	get_tree().create_timer(maxf(cooldown, 0.01)).timeout.connect(func():
		if not is_instance_valid(self):
			return
		_setBtnSpinEnabled(true)
		if _isAutoTurn:
			get_tree().create_timer(0.2).timeout.connect(func():
				if is_instance_valid(self):
					_runAutoTurn()))


func _sendPlayRequest() -> void:
	var multiple := _getMultiple()
	if multiple <= 0:
		return
	_waitingTouchEndedCnt += 1
	WheelNetworkHandler.getInstance().sendWheelTurnRequest(multiple)


func _onClickButtonMulti(index: int) -> void:
	if _isPlaying:
		NotifyUtil.notify(Localization.text("sm_not_end_turn"))
		return
	_setCurrentBetIndex(index)
	_updateMultiple()


func _onTouchBtnPlay(e: InputEvent) -> void:
	if _isAutoTurn or not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if e.pressed:
		_onTouchBtnPlayBegan()
		if _btnTurnPressed:
			_setBtnSpinState(BTN_PRESSED)
			_sendPlayRequest()
	elif _btnTurnPressed:
		_onTouchBtnPlayEnded()
		_setBtnSpinState(BTN_RELEASED)


func _onTouchBtnPlayBegan() -> bool:
	var multiple := _getPossibleMultiple()
	if multiple <= 0:
		if multiple == 0:
			PopupManager.showPopupOutOfGem()
		_setAuto(false)
		_btnTurnPressed = false
		return false
	_btnTurnPressed = true
	_setBtnSpinState(BTN_PRESSED)
	table.runAnimSpringCompress(_isAutoTurn)
	return true


func _onTouchBtnPlayEnded() -> void:
	_btnTurnPressed = false
	_waitingTouchEndedCnt -= 1
	_isPlaying = true
	_setBtnSpinEnabled(false)
	table.stopSpring()
	if _waitingResults.size() > 0:
		_showTurnResult(_waitingResults.pop_back())


func _onReachReward(holeId: int) -> void:
	var original := _wheelData.getItemWithIndex(holeId)
	if original == null:
		return
	var reward := original.clone()
	reward.setAmount(reward.getAmount() * _getMultiple())
	if holeId in PinballConstants.SPECIAL_HOLE_IDS:
		_showRewardPopup(reward)
	else:
		_claimReward(reward, table.getLayoutCanvasPos(holeId))


## the best hole: the claim layer 1.5 s, then the gifts fly
func _showRewardPopup(reward: WheelData.Item) -> void:
	var layer := RewardManager.createClaimItemLayer([RewardItemData.createWithData(reward.getItemId(), reward.getAmount())])
	if layer == null:
		_claimReward(reward, Vector2.ZERO)
		return
	layer.setHideCallback(_claimReward.bind(reward, Vector2.ZERO))
	layer.disableClaimEffect()
	layer.show_layer()
	get_tree().create_timer(1.5).timeout.connect(func():
		if is_instance_valid(layer):
			layer.hide_layer())


## fromCanvas: where the gift starts (canvas position; zero = the screen centre)
func _claimReward(reward: WheelData.Item, fromCanvas: Vector2) -> void:
	var holeId := reward.getIndex()
	var itemId := reward.getItemId()
	var amount := reward.getAmount()
	if fromCanvas == Vector2.ZERO:
		fromCanvas = get_viewport_rect().size * 0.5
	Sound.playSoundEffect(SoundEffects.pinball_reach_reward)
	var des := _getDesNodeForReward(itemId)
	var toCanvas := _canvasCentre(des)
	if holeId in PinballConstants.SPECIAL_HOLE_IDS:
		var win := GameUtils.getWinSize(self)
		var fromWorld := Vector2(fromCanvas.x, win.y - fromCanvas.y)
		GameUtils.collectItem(itemId, mini(int(amount), 20), fromWorld, des, self, 0.0, func(): _onClaimDone(itemId, amount))
	else:
		var w := PinballRewardWidget.create()
		w.showLight()
		add_child(w)
		w.setData(itemId, amount)
		_jumpTo(w, fromCanvas, Vector2(randf_range(-10, 10), -randf_range(40, 70)), toCanvas, func():
			GameUtils.animEarnItem(itemId, amount, self, GameUtils.getWorldPosition(des))
			w.queue_free()
			_onClaimDone(itemId, amount))
	if table.isPlaying():
		_isPlaying = false


## cc.jumpBy(0.5, d, 50) + scale 1.2, then moveTo(target) + scale 0.8 (canvas positions)
func _jumpTo(node: Control, fromCanvas: Vector2, d: Vector2, toCanvas: Vector2, done: Callable) -> void:
	var from := _toLocal(fromCanvas)
	var to := _toLocal(toCanvas)
	node.position = from
	var t := node.create_tween()
	t.parallel().tween_property(node, "scale", Vector2.ONE * 1.2, 0.5)
	t.parallel().tween_method(func(k: float):
		node.position = from + d * k + Vector2(0, -50 * 4.0 * k * (1.0 - k)), 0.0, 1.0, 0.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.1)
	t.tween_property(node, "scale", Vector2.ONE * 0.8, 0.4)
	t.parallel().tween_property(node, "position", to, 0.4)
	t.tween_callback(done)


func onWheelEnterResponse(_r = null) -> void:
	_syncData()


func onWheelLeaveResponse(_r = null) -> void:
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)


func onWheelTurnResponse(r: Dictionary) -> void:
	var code := int(r.get("result", 0))
	if code == WheelNetworkHandler.RESULT_SUCCESS:
		var gift := _wheelData.getItemWithIndex(int(r.get("itemIndex", 0)))
		if gift == null:
			return
		_wheelData.onTurnSuccess(gift)
		if _waitingTouchEndedCnt > 0:  # the result before the release
			_waitingResults.append(r)
		else:
			_showTurnResult(r)
	else:
		_isPlaying = false
		table.resetUI()
		PopupManager.showPopupSomethingWentWrong(code)


## the gems spent fly to the bar, which fills to the next milestones (their gifts jump out)
func _runAnimMilestone(ticketSpent: float, milestone: float, milestoneIds: Array) -> void:
	if milestoneWidget.isMax():
		return
	_targetMilestone = milestone
	_waitingMilestoneRewardIds.append_array(milestoneIds)
	if ticketSpent <= 0:
		_animToNextRewardAndClaim()
		return
	var token: CanvasItem = milestoneWidget.getTokenNode()
	var from := GameUtils.getWorldPosition(ui("_iconDiamond"))
	GameUtils.collectItem(ItemConstants.ITEM_ID.GEM, mini(int(ticketSpent), 5), from, token, self)
	get_tree().create_timer(0.4).timeout.connect(func():
		if is_instance_valid(self):
			_animToNextRewardAndClaim())


func _animToNextRewardAndClaim() -> void:
	var nearest := milestoneWidget.getNearestGift()
	if nearest == null:
		return
	var nearestMs := nearest.getRequiredToken()
	var next := minf(nearestMs, _targetMilestone)
	var diff := next - milestoneWidget.getCurrent()
	var duration := minf(0.5, 2.0 / maxi(_waitingMilestoneRewardIds.size(), 1))
	duration = maxf(minf(diff / 15.0, duration), 0.01)
	milestoneWidget.playAnimAddAccumulate(next, func():
		if nearestMs > next:
			return
		_claimMilestoneReward(nearest)
		milestoneWidget.refreshMilestones()
		if _waitingMilestoneRewardIds.size() > 0 and not milestoneWidget.isMax():
			_waitingMilestoneRewardIds.pop_back()
			_animToNextRewardAndClaim(), duration)


func _claimMilestoneReward(reward: PinballMilestoneRewardWidget) -> void:
	var w := PinballMilestoneRewardWidget.create()
	var itemId := reward.getItemId()
	var amount := reward.getAmount()
	w.setData(itemId, amount)
	w.setIsHighlight(true)
	add_child(w.root)
	var des := _getDesNodeForReward(itemId)
	_jumpTo(w.root, _canvasCentre(reward.root), Vector2(randf_range(-10, 10), randf_range(70, 100)), _canvasCentre(des),
		func():
			GameUtils.animEarnItem(itemId, amount, self, GameUtils.getWorldPosition(des))
			w.root.queue_free()
			_onClaimDone(itemId, amount))


func _onClaimDone(itemId: int, amount: float) -> void:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			_setGold(_currentGold + amount)
		ItemConstants.ITEM_ID.GEM:
			_setTicket(_currentTicket + amount)
		ItemConstants.ITEM_ID.MEDAL:
			_setShell(_currentShell + amount)
		_:
			var inv: Control = ui("_btnInventory")
			inv.pivot_offset = inv.size * 0.5
			var t := inv.create_tween()
			t.tween_property(inv, "scale", Vector2.ONE * 1.2, 0.2)
			t.tween_property(inv, "scale", Vector2.ONE, 0.2)
	_getPossibleMultiple()


## ItemHintDelegate (the milestone gifts)
func showItemHintAtNode(itemId: int, autoHide: float, node: CanvasItem, offsetY: float = 0) -> void:
	_hintDelegate.showItemHintAtNode(itemId, autoHide, node, offsetY)


func getBetButtons() -> Array:
	return _btns


func isAutoTurn() -> bool:
	return _isAutoTurn


# ──────────────────────── Table (PinballTable.js) ────────────────────────

## the table: 12 holes (_reward1..12), the ball, the spring; balls follow the paths of PinballConstants
class Table extends RefCounted:
	const FRAME_TIME := 1.0 / 60
	const MIN_SPRING := 0.4
	const MAX_SPRING := 1.8

	var root: Control = null
	var _owner: PinballLayer = null
	var _rewardLayouts := {}  # hole id -> Control
	var _rewardWidgets: Array = []
	var _ballPool: Array = []
	var _results: Array = []
	var _physic: Control
	var _ball: Control
	var _spring: Control
	var _disc: Control
	var _originalDiscY := 0.0
	var _rangeDiscY := [0.0, 0.0]
	var _originalBallY := 0.0
	var _ballDy := 0.0
	var _ballX := 0.0
	var _lastSoundMs := 0
	var _springTweens: Array = []

	func _init(r: Control, o: PinballLayer) -> void:
		root = r
		_owner = o
		_physic = n("_layoutPhysic")
		_ball = n("_imgBall")
		_spring = n("_imgSpring")
		_disc = n("_imgDisc")
		for holeId in PinballConstants.MAP_LAYOUT_HOLE_ID:
			var layout: Control = n(PinballConstants.REWARD_PREFIX + str(PinballConstants.MAP_LAYOUT_HOLE_ID[holeId]))
			if layout == null:
				continue
			layout.visible = false
			_rewardLayouts[holeId] = layout
		n("_layoutCheat").visible = false
		_originalDiscY = _cocosY(_disc)
		_rangeDiscY = [MIN_SPRING * _originalDiscY, MAX_SPRING * _originalDiscY]
		_ballX = _cocosX(_ball)
		_originalBallY = _cocosY(_ball)
		_ballDy = _originalDiscY - _rangeDiscY[0]

	func n(nodeName: String) -> Node:
		return root.find_child(nodeName, true, false)

	## Cocos y of the anchor point of a node anchored at its parent's bottom (anchor_top = 1)
	static func _cocosY(c: Control) -> float:
		return -(c.offset_top + c.pivot_offset.y)

	static func _setCocosY(c: Control, y: float) -> void:
		var h := c.offset_bottom - c.offset_top
		c.offset_top = -y - c.pivot_offset.y
		c.offset_bottom = c.offset_top + h

	static func _cocosX(c: Control) -> float:
		return c.anchor_left * (c.get_parent() as Control).size.x + c.offset_left + c.pivot_offset.x

	## a ball's centre at a Cocos point of _layoutPhysic
	func _placeBall(ball: Control, p: Vector2) -> void:
		ball.position = Vector2(p.x, _physic.size.y - p.y) - ball.pivot_offset

	func syncData(rewards: Array) -> void:
		_rewardWidgets = []
		for reward in rewards:
			var holeId: int = reward.getIndex()
			var layout: Control = _rewardLayouts.get(holeId)
			if layout == null:
				continue
			var w := PinballRewardWidget.create()
			w.setData(reward.getItemId(), reward.getAmount())
			if holeId in PinballConstants.SPECIAL_HOLE_IDS:
				w.setIsGrandReward()
			if holeId in PinballConstants.HIGHLIGHTED_HOLE_IDS:
				w.showLight(true)
			var prev := layout.get_node_or_null("rewardWidget")
			if prev:
				layout.remove_child(prev)
				prev.queue_free()
			layout.add_child(w)
			layout.self_modulate.a = 0.0  # setOpacity(0) without cascade: only the hole's frame
			layout.visible = true
			w.position = layout.size * 0.5
			_rewardWidgets.append(w)

	func getRewardWidgets() -> Array:
		return _rewardWidgets

	func setMultiple(multiple: int) -> void:
		for w in _rewardWidgets:
			w.setMultiple(multiple)

	func _killSpring() -> void:
		for t in _springTweens:
			if t:
				t.kill()
		_springTweens = []

	func resetSpring() -> void:
		_killSpring()
		var t := _spring.create_tween()
		t.tween_property(_spring, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var d := _disc.create_tween()
		d.tween_method(func(y: float): _setCocosY(_disc, y), _cocosY(_disc), _originalDiscY, 0.2) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_springTweens = [t, d]

	func resetBallState() -> void:
		_ball.visible = true
		var b := _ball.create_tween()
		b.tween_method(func(y: float): _placeBall(_ball, Vector2(_ballX, y)), _originalBallY + 30, _originalBallY, 0.5) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_springTweens.append(b)

	func resetUI() -> void:
		resetSpring()
		resetBallState()

	## the force (0..3) from how far the spring was compressed
	func getForceId() -> int:
		var percent := (1.0 - _spring.scale.y) / (1.0 - MIN_SPRING)
		percent = minf(floorf(percent * 1000) / 1000, 1.0)
		return maxi(ceili(percent * PinballConstants.VELOCITY_COUNT) - 1, 0)

	func getLayout(holeId: int) -> Control:
		return _rewardLayouts.get(holeId)

	## the hole's centre (canvas position)
	func getLayoutCanvasPos(holeId: int) -> Vector2:
		var l := getLayout(holeId)
		if l == null:
			return root.get_viewport_rect().size * 0.5
		return l.get_global_transform_with_canvas() * (l.size * 0.5)

	## (as the JS: true when no ball is running)
	func isPlaying() -> bool:
		return _results.is_empty()

	func runAnimSpringCompress(isAuto: bool) -> void:
		_killSpring()
		_ball.visible = true
		_spring.scale = Vector2.ONE
		_setCocosY(_disc, _originalDiscY)
		_placeBall(_ball, Vector2(_ballX, _originalBallY))
		var duration := 0.15 if isAuto else 0.5
		var s := _spring.create_tween()
		s.tween_property(_spring, "scale", Vector2(1.2, MIN_SPRING), duration)
		var d := _disc.create_tween()
		d.tween_method(func(y: float): _setCocosY(_disc, y), _originalDiscY, _rangeDiscY[0], duration)
		var b := _ball.create_tween()
		b.tween_method(func(y: float): _placeBall(_ball, Vector2(_ballX, y)), _originalBallY, _originalBallY - _ballDy, duration)
		_springTweens = [s, d, b]

	func stopSpring() -> void:
		_killSpring()

	func releaseSpring() -> void:
		Sound.playSoundEffect(SoundEffects.button_click)
		_killSpring()
		var s := _spring.create_tween()
		s.tween_property(_spring, "scale", Vector2(0.7, MAX_SPRING * 1.1), 0.05)
		s.tween_property(_spring, "scale", Vector2(0.7, MAX_SPRING * 0.9), 0.02)
		s.tween_property(_spring, "scale", Vector2(0.7, MAX_SPRING), 0.01)
		s.tween_callback(resetUI)
		var maxY: float = _rangeDiscY[1]
		var d := _disc.create_tween()
		for step in [[maxY * 1.1, 0.05], [maxY * 0.9, 0.02], [maxY, 0.01]]:
			d.tween_method(func(y: float): _setCocosY(_disc, y), _cocosY(_disc), step[0], step[1])
		_springTweens = [s, d]

	func _getBallFromPool() -> Control:
		var ball: Control
		if _ballPool.is_empty():
			ball = _ball.duplicate() as Control
			ball.name = "ball"
			_physic.add_child(ball)
			_physic.move_child(ball, 0)
		else:
			ball = _ballPool.pop_front()
		ball.visible = true
		ball.scale = Vector2.ONE
		_placeBall(ball, Vector2(_ballX, _originalBallY))
		return ball

	## the ball runs the path of that force into the hole, then callback(holeId)
	func showTurnResult(forceId: int, reward: WheelData.Item, callback: Callable) -> void:
		var holeId := reward.getIndex()
		var orbit := PinballConstants.getPathToReward(forceId, holeId)
		if orbit == null:
			callback.call(holeId)
			return
		_ball.visible = false
		_results.append({"holeId": holeId, "points": orbit.points, "collisions": orbit.collisionIndices,
			"collisionIndex": 0, "pointIndex": 0, "callback": callback, "ball": _getBallFromPool(), "acc": 0.0})
		_owner.set_process(true)

	## runSimulation: one path point per frame (60 fps)
	func process(dt: float) -> bool:
		if _results.is_empty():
			return false
		var next := []
		var hit := false
		for r in _results:
			var points: PackedVector2Array = r["points"]
			var index: int = r["pointIndex"]
			if index >= points.size():
				_onReachReward(r["ball"], r["holeId"], r["callback"])
				continue
			next.append(r)
			var cols: PackedInt32Array = r["collisions"]
			if r["collisionIndex"] < cols.size() and index >= cols[r["collisionIndex"]]:
				hit = true
				r["collisionIndex"] += 1
			r["acc"] += dt
			var frames := int(r["acc"] / FRAME_TIME)
			r["acc"] -= frames * FRAME_TIME
			r["pointIndex"] += frames
			_placeBall(r["ball"], points[index])
		if hit:
			_playCollisionSound()
		_results = next
		return not _results.is_empty()

	func _playCollisionSound() -> void:
		var now := Time.get_ticks_msec()
		if now - _lastSoundMs < 100:
			return
		_lastSoundMs = now
		Sound.playSoundEffect(SoundEffects.pinball_peg_collision)

	func _shakeLayout(w: Control) -> void:
		var x0: float = w.get_meta(&"x0", w.position.x)
		w.set_meta(&"x0", x0)
		w.position.x = x0
		var t := w.create_tween()
		var dur := 0.2 / 5
		for dx in [-5.0, 5.0, -5.0, 5.0, -5.0, 0.0]:
			t.tween_property(w, "position:x", x0 + dx, dur)

	func _onReachReward(ball: Control, holeId: int, callback: Callable) -> void:
		var layout := getLayout(holeId)
		_shakeLayout(layout)
		var c := _physic.get_global_transform_with_canvas().affine_inverse() * \
			(layout.get_global_transform_with_canvas() * Vector2(layout.size.x * 0.5, 0))
		var t := ball.create_tween().set_parallel()
		t.tween_property(ball, "scale", Vector2.ZERO, 0.2)
		t.tween_property(ball, "position", c - ball.pivot_offset, 0.2)
		t.chain().tween_callback(func():
			ball.visible = false
			_ballPool.append(ball)
			callback.call(holeId))


func _process(dt: float) -> void:
	if not table.process(dt):
		set_process(false)


# ──────────────────────── MilestoneLayout (PinballMilestoneLayout.js) ────────────────────────

## the gems-spent bar: the 3 next milestones (the last one shown is the final gift), the hint "reset at hh:mm"
class MilestoneLayout extends RefCounted:
	var root: Control = null
	var _owner: PinballLayer = null
	var _nodeGifts: Array = []
	var _rewardWidgets: Array = []  # PinballMilestoneRewardWidget
	var _milestones: Array = []
	var _isMax := false
	var _current := 0.0
	var _required := 0.0
	var _pressedCallback := Callable()
	var _expireTime := 0.0
	var _tween: Tween = null
	var _timer: Timer = null

	func _init(r: Control, o: PinballLayer) -> void:
		root = r
		_owner = o
		PinballConstants.applyFrames(n, PinballConstants.MILESTONE_LAYOUT_FRAMES)
		_nodeGifts = [n("_nodeGift1"), n("_nodeGift2"), n("_nodeGift3")]
		for i in 3:
			_rewardWidgets.append(PinballMilestoneRewardWidget.new(n("_rewardWidget%d" % (i + 1))))
		_rewardWidgets[0].setIsHighlight(true)
		for name_ in ["_layoutContainer", "_layoutBtnInfo", "_imgBg"]:
			GameUtils.initPressableWidget(n(name_), _onPressed)
		for i in 3:
			GameUtils.initPressableWidget(_nodeGifts[i], _onGiftPressed.bind(i))
		_timer = Timer.new()
		_timer.one_shot = true
		_timer.timeout.connect(onTimeExpired)
		root.add_child(_timer)

	func n(nodeName: String) -> Node:
		return root.find_child(nodeName, true, false)

	func getTokenNode() -> CanvasItem:
		return n("_imgToken")

	func getNearestGift() -> PinballMilestoneRewardWidget:
		for i in range(_nodeGifts.size() - 1, -1, -1):
			if _nodeGifts[i].visible:
				return _rewardWidgets[i]
		return null

	func setData(currentAccumulate: float, milestones: Array) -> void:
		_milestones = milestones
		_updateMilestones(currentAccumulate, milestones)

	func refreshMilestones() -> void:
		_updateMilestones(_current, _milestones)

	func _updateMilestones(currentAccumulate: float, milestones: Array) -> void:
		var finalMs = milestones[-1] if milestones.size() > 0 else null
		var notClaimed := milestones.filter(func(m): return m.getAccumulateRequired() > currentAccumulate).slice(0, 3)
		var cnt := notClaimed.size()
		for i in _nodeGifts.size():
			_nodeGifts[i].visible = i < cnt
		_isMax = cnt <= 0
		if cnt > 0:
			_setProgress(currentAccumulate, notClaimed[0].getAccumulateRequired())
			setGifts(notClaimed, finalMs)
		else:
			_current = currentAccumulate
			var prog: Control = n("_layoutProgress")
			var txt := n("_txtProgress") as Label
			txt.text = Localization.text("txt_max")
			txt.position.x = prog.size.x * 0.5 - txt.size.x * 0.5
			_setProgressWidth(prog.size.x)
		var hint: Control = n("_nodeHint")
		Table._setCocosY(hint, -24.0 if _isMax else -35.0)

	func _setProgressWidth(w: float) -> void:
		var img: Control = n("_imgProgress")
		img.size.x = maxf(w, 0)

	func _setProgress(current: float, required: float) -> void:
		_current = floorf(current)
		_required = required
		var txt := n("_txtProgress") as Label
		txt.text = "%s/%s" % [MeowUtils.formatNumber(_current, 15, false), MeowUtils.formatNumber(required, 15, false)]
		var visibleCnt := _nodeGifts.filter(func(g): return g.visible).size()
		var nextGift: Control = _nodeGifts[visibleCnt - 1] if visibleCnt > 0 else _nodeGifts[0]
		var fullWidth := nextGift.position.x + nextGift.pivot_offset.x
		_setProgressWidth(fullWidth * current / required if required > 0 else 0.0)
		txt.size = txt.get_minimum_size()
		txt.position.x = fullWidth * 0.5 - txt.size.x * 0.5

	func getCurrent() -> float: return _current
	func isMax() -> bool: return _isMax

	## rewards nearest first; slot 0 (the far right) shows the final milestone
	func setGifts(rewards: Array, finalReward = null) -> void:
		var list := rewards.duplicate()
		list.reverse()
		for i in _nodeGifts.size():
			var node: Control = _nodeGifts[i]
			var reward = list[i] if i < list.size() else null
			if i == 0 and finalReward != null:
				reward = finalReward
			if reward == null:
				node.visible = false
				continue
			node.visible = true
			var w: PinballMilestoneRewardWidget = _rewardWidgets[i]
			w.setData(reward.getItemId(), reward.getItemAmount())
			w.setRequiredToken(reward.getAccumulateRequired())

	func _onGiftPressed(i: int) -> void:
		var w: PinballMilestoneRewardWidget = _rewardWidgets[i]
		_owner.showItemHintAtNode(w.getItemId(), 2, _nodeGifts[i], 25)

	func playAnimAddAccumulate(current: float, callback: Callable, duration: float = 0.5) -> void:
		if _isMax:
			callback.call()
			return
		if _tween:
			_tween.kill()
		_tween = root.create_tween()
		var req := _required
		_tween.tween_method(func(v: float): _setProgress(v, req), _current, current, duration)
		_tween.tween_callback(callback)

	func stopAnimAddAccumulate() -> void:
		if _tween:
			_tween.kill()

	## "reset at 00h00" (local time), or "reset on login" once passed
	func setResetTime(resetTime: float) -> void:
		_expireTime = resetTime
		var remain := resetTime - TimeUtil.now()
		if remain > 0:
			_timer.start(remain)
			_setHint(Localization.text("txt_pinball_milestone_reset_at").replace("{time}",
				"<font color=#ffff00>%s</font>" % formatHour(resetTime)))
		else:
			_setHint(Localization.text("txt_pinball_milestone_reset_on_login"))

	static func formatHour(unix: float) -> String:
		var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		var dt := Time.get_datetime_dict_from_unix_time(int(unix) + bias)
		return "%02dh%02d" % [dt["hour"], dt["minute"]]

	func _setHint(s: String) -> void:
		var t = n("_txtHintReset")
		if t is Label:
			var rich := HtmlText.createFromText(t, true)
			rich.setString(s)
		elif t != null and t.has_method(&"setString"):
			t.setString(s)

	func onTimeExpired() -> void:
		var t: Control = n("_txtHintReset")
		t.pivot_offset = t.size * 0.5
		var tw := t.create_tween()
		tw.tween_property(t, "scale", Vector2.ONE * 0.1, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(t, "modulate:a", 0.0, 0.1).set_delay(0.2)
		tw.tween_callback(func(): _setHint(Localization.text("txt_pinball_milestone_reset_on_login")))
		tw.tween_property(t, "modulate:a", 1.0, 0.1)
		tw.parallel().tween_property(t, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	func setPressedCallback(cb: Callable) -> void:
		_pressedCallback = cb

	func _onPressed() -> void:
		if _pressedCallback.is_valid():
			_pressedCallback.call()
