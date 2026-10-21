## Event33Popup — ported from src/game/event/event33/view/Event33Popup.js (layout Ccs.Event33Popup)
## (+ PopupBehavior, ItemHintDelegate mixins). The gift wheel (8 slots) and the multiplier wheel spin together: the
## reward is gift x multiple x the mode's reward multiple. Normal play = 1 turn, quick play (3+ turns) = the frenzy
## animation then the claim layer; the slots with options can be swapped (change gift popup); sub tokens fill the
## grand prize bar.
## TODO(GĐ3): ShopModule.openShop (gold / diamond / token buttons).
class_name Event33Popup
extends PopupBehavior

const SCENE_LAYOUT_NOTIFY := 3  # EVENT33_CONFIG.SCENE_LAYOUT.NOTIFY
const REWARD_WIDTH := 60.0  # EVENT33_CONFIG.REWARD_WIDTH

var _giftId := 0
var _gifts: Array = []  # Event33Wheel.GiftItem[]
var _multipleId := 0
var _multiples: Array = []  # Event33Wheel.MultipleItem[]
var _currentX := 1.0
var _token := 0.0
var _gold := 0.0
var _gem := 0.0
var _isSpinned := false
var _isSpinning := false
var _spinSoundId := -1
var _onSpinEndCb: Callable = Callable()
var _selectedOptionWidget = null
## {slotId: GiftItem}: the gift whose option flies back (the fake and the real one share the slot id)
var _waitingChangeGiftSlot := {}
## {slotId: itemId}: the chosen gifts, applied once the animation is done
var _selectedGifts := {}
var _hintDelegate: ItemHintDelegate = null
var _wheelShake: Tween = null

var _wheelGift: Event33Wheel.GiftWheel
var _wheelMultiple: Event33Wheel.MultipleWheel
var _grandPrize: Event33Views.GrandPrize
var _nodeMode: Event33Views.NodeMode
var _changeRewardPopup: Event33Views.ChangeRewardPopup
var _layoutWheel: Control
var _nodeReward: Control
var _txtReward: Label
var _imgReward: Control
var _imgFrameToken: Control
var _imgToken: Control
var _imgGold: Control
var _imgDiamond: Control
var _txtToken: Label
var _txtGold: Label
var _txtDiamond: Label
var _imgQuickPlay: Control
var _imgNormalPlay: Control
var _btnExit: BaseButton
var _btnHelp: BaseButton
var _btnAddGold: BaseButton
var _btnAddDiamond: BaseButton
var _btnAddToken: BaseButton
var _btnInventory: BaseButton


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event33Popup)
	_bind()
	_initEvents()
	_hintDelegate = ItemHintDelegate.new(self)


func _bind() -> void:
	_layoutWheel = ui("_layoutWheel")
	_nodeReward = ui("_nodeReward")
	_txtReward = ui("_txtReward")
	_imgReward = ui("_imgReward")
	_imgFrameToken = ui("_imgFrameToken")
	_imgToken = _imgFrameToken.get_node("_imgToken")  # (the grand prize has an _imgToken too)
	_imgGold = ui("_imgGold")
	_imgDiamond = ui("_imgDiamond")
	_txtToken = ui("_txtToken")
	_txtGold = ui("_txtGold")
	_txtDiamond = ui("_txtDiamond")
	_imgQuickPlay = ui("_imgQuickPlay")
	_imgNormalPlay = ui("_imgNormalPlay")
	_btnExit = ui("_btnExit")
	_btnHelp = ui("_btnHelp")
	_btnAddGold = ui("_btnAddGold")
	_btnAddDiamond = ui("_btnAddDiamond")
	_btnAddToken = ui("_btnAddToken")
	_btnInventory = ui("_btnInventory")
	_wheelGift = Event33Wheel.GiftWheel.adoptFrom(_layoutWheel.get_node("_wheelGift"))
	_wheelMultiple = Event33Wheel.MultipleWheel.adoptFrom(_layoutWheel.get_node("_wheelMultiple"))
	_grandPrize = Event33Views.GrandPrize.adoptFrom(ui("_layoutGrandPrize").get_node("_grandPrize"))
	_nodeMode = Event33Views.NodeMode.adoptFrom(_imgNormalPlay.get_node("_nodeMode"))
	_changeRewardPopup = Event33Views.ChangeRewardPopup.adoptFrom(_rootNode.get_node("_changeRewardPopup"))


func _initEvents() -> void:
	_btnExit.pressed.connect(_onBtnCloseClicked)
	_btnHelp.pressed.connect(_onBtnHelpClicked)
	_btnAddGold.pressed.connect(_onBtnAddGoldClicked)
	_btnAddDiamond.pressed.connect(_onBtnAddDiamondClicked)
	_btnAddToken.pressed.connect(_onBtnAddGoldClicked)
	_btnInventory.pressed.connect(_onBtnInventoryClicked)
	GameUtils.initPressableWidget(_imgQuickPlay, _onBtnQuickPlayClicked)
	GameUtils.initPressableWidget(_imgNormalPlay, _onBtnNormalPlayClicked)
	_changeRewardPopup.setOnDoneCallback(_onChangeReward)


## onEnter
func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.EARN_TOKEN_EVENT_LAYER, func(_d = null): _onEarnToken())
	Sound.playMusic(SoundEffects.soundMusic_pools_ingame, true)
	Event33Manager.getInstance().setPopup(self)
	_syncData()
	_checkTutorial()


## onExit
func _exit_tree() -> void:
	if _spinSoundId >= 0:
		Sound.stopEffect(_spinSoundId)
		_spinSoundId = -1
	var mgr := Event33Manager.getInstance()
	if mgr.getPopup() == self:
		mgr.setPopup(null)
	mgr.refreshReddot()
	mgr.getData().resetSessionData()
	Sound.playLastMusic()
	mgr.getNetwork().resetCmd(ProtoCmd.EVENT_33_TURN)


func _syncData() -> void:
	var data := Event33Manager.getInstance().getData()
	var currentMode = data.getCurrentMode()
	_currentX = float(currentMode.get("rewardMultiple", 1)) if currentMode else 1.0
	setToken(data.getToken())
	_setGold(_myInfo("gold"))
	_setGem(_myInfo("ticket"))
	_initGifts(data.getWheelGifts())
	_initMultiples(data.getWheelMultiples())
	if data.getGrandPrizeData():
		_grandPrize.setInfo(data.getGrandPrizeData())
	_initReward()


## the default reward on entering (the best slots of both wheels)
func _initReward() -> void:
	if _gifts.is_empty() or _multiples.is_empty():
		return
	_updateReward()


func _onEarnToken() -> void:
	setToken(Event33Manager.getInstance().getData().getToken())
	_setGold(_myInfo("gold"))
	_setGem(_myInfo("ticket"))


func _checkTutorial() -> void:
	if not UserData.getBoolFromKey(Event33Views.TutorialPopup.CacheKey, false):
		_showTutorial()


func _onBtnQuickPlayClicked() -> void:
	var modeId := _nodeMode.getCurrentModeId() if _nodeMode else 0
	Event33Manager.getInstance().getNetwork().sendTurnRequest(modeId, -1)


func _onBtnNormalPlayClicked() -> void:
	var modeId := _nodeMode.getCurrentModeId() if _nodeMode else 0
	Event33Manager.getInstance().getNetwork().sendTurnRequest(modeId, 1)


func _onBtnHelpClicked() -> void:
	_showTutorial()


func _onBtnAddGoldClicked() -> void:
	PopupManager.showPopupUnavailable()  # TODO(GĐ3): ShopModule.openShop(PAYMENT_SHOP_TYPE.SHOP_GOLD)


func _onBtnAddDiamondClicked() -> void:
	PopupManager.showPopupUnavailable()  # TODO(GĐ3): ShopModule.openShop(PAYMENT_SHOP_TYPE.SHOP_DIAMOND)


func _onBtnInventoryClicked() -> void:
	InventoryLayer.showInventoryUI()


func setToken(token: float) -> void:
	_token = token
	if is_instance_valid(_txtToken):
		_txtToken.text = MeowUtils.formatNumber(token, 7)


func _setGold(gold: float) -> void:
	_gold = gold
	_txtGold.text = MeowUtils.formatNumber(gold, 7)


func _setGem(gem: float) -> void:
	_gem = gem
	if is_instance_valid(_txtDiamond):
		_txtDiamond.text = MeowUtils.formatNumber(gem, 7)


func _showTutorial() -> void:
	var tutorialPopup = get_node_or_null("tutorialPopup")
	if not tutorialPopup:
		tutorialPopup = Event33Views.TutorialPopup.new()
		tutorialPopup.name = "tutorialPopup"
		add_child(tutorialPopup)
		EventUiUtils.setLocalZOrder(tutorialPopup, 11)
	tutorialPopup.show_popup()
	UserData.setBoolFromKey(Event33Views.TutorialPopup.CacheKey, true)


## gifts: ica.proto.event33.WheelGiftInfo[]
func _initGifts(gifts: Array) -> void:
	_gifts = _wheelGift.setItems(gifts)
	_giftId = _wheelGift.getBestSlotID()


func _initMultiples(multiples: Array) -> void:
	_multiples = _wheelMultiple.setItems(multiples)
	_multipleId = _wheelMultiple.getBestSlotID()


func _getGift(giftID: int):
	for gift in _gifts:
		if gift and gift.getID() == giftID:
			return gift
	return null


func _getMultipleItem(id: int):
	for xItem in _multiples:
		if xItem and xItem.getID() == id:
			return xItem
	return null


## the turns one after another (both wheels sped up by speedScale), onAllDone after the last one
## turnResults: ica.proto.event33.TurnResultInfo[]; options: {speedScale}
func onSpin(turnResults: Array, onAllDone: Callable = Callable(), options: Dictionary = {}) -> void:
	if turnResults.is_empty():
		if onAllDone.is_valid():
			onAllDone.call()
		return
	var speedScale: float = options.get("speedScale", 1)
	if not speedScale:
		speedScale = 1
	_playTurn(0, turnResults, onAllDone, speedScale)


func _playTurn(i: int, turnResults: Array, onAllDone: Callable, speedScale: float) -> void:
	_spinSoundId = Sound.playSoundEffect(SoundEffects.event33_spin)
	_wheelGift.setSpeedScale(speedScale)
	_wheelMultiple.setSpeedScale(speedScale)
	var isLast := i == turnResults.size() - 1
	var onDone := func():
		if isLast:
			if onAllDone.is_valid():
				onAllDone.call()
		else:
			_playTurn(i + 1, turnResults, onAllDone, speedScale)
	_spinOne(turnResults[i], onDone)


## quick play: both wheels spin wildly in opposite directions for totalDuration s; at rewardAt the climax punch and
## onRewardTrigger, then the wheels slow down onto where they started.
## opts: {totalDuration 5, rewardAt 4, punchLeadTime 0.15}
func playQuickPlayFrenzy(opts: Dictionary, onRewardTrigger: Callable, onComplete: Callable = Callable()) -> void:
	var totalDuration: float = opts.get("totalDuration", 5.0)
	if totalDuration <= 0:
		totalDuration = 5.0
	var rewardAt: float = opts.get("rewardAt", 4.0)
	if rewardAt <= 0:
		rewardAt = 4.0
	var punchLeadTime: float = opts.get("punchLeadTime", 0.15)
	if punchLeadTime <= 0:
		punchLeadTime = 0.15
	var decelTime: float = max(0.3, totalDuration - rewardAt)
	_isSpinned = true
	_isSpinning = true
	_hideReward()
	# the layout wheel's base position / scale, restored at the end
	_layoutWheel.pivot_offset = _layoutWheel.size * 0.5
	var basePos := _layoutWheel.position
	var baseScale := _layoutWheel.scale
	# 1) wind-up scale punch
	var w := _layoutWheel.create_tween()
	w.tween_property(_layoutWheel, "scale", Vector2(1.06, 1.06), 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	w.tween_property(_layoutWheel, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# 2) both wheels, opposite directions
	_wheelGift.startFrenzySpin({"rotationDuration": 0.12, "direction": 1})
	_wheelMultiple.startFrenzySpin({"rotationDuration": 0.10, "direction": -1})
	# 3) shake until the slow-down
	_playFrenzyShake(rewardAt)
	# 4) climax punch just before the reward
	var t := create_tween()
	t.tween_interval(max(0.0, rewardAt - punchLeadTime))
	t.tween_callback(func():
		if not is_instance_valid(_layoutWheel):
			return
		var p := _layoutWheel.create_tween()
		p.tween_property(_layoutWheel, "scale", Vector2(1.1, 1.1), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		p.tween_property(_layoutWheel, "scale", Vector2.ONE, 0.07))
	# 5) the reward at rewardAt, 6) slow down and stop at totalDuration
	var r := create_tween()
	r.tween_interval(rewardAt)
	r.tween_callback(func():
		if onRewardTrigger.is_valid():
			onRewardTrigger.call()
		_wheelGift.stopFrenzySpin(decelTime)
		_wheelMultiple.stopFrenzySpin(decelTime, func():
			# snap the layout back (float drift)
			if is_instance_valid(_layoutWheel):
				_layoutWheel.position = basePos
				_layoutWheel.scale = baseScale
			_isSpinning = false
			if onComplete.is_valid():
				onComplete.call()))
	_spinSoundId = Sound.playSoundEffect(SoundEffects.event33_spin)


## 3 px random moves every 0.04 s on _layoutWheel, back to the base at the end
func _playFrenzyShake(duration: float) -> void:
	if not is_instance_valid(_layoutWheel):
		return
	var base := _layoutWheel.position
	var amp := 3.0
	var tick := 0.04
	var nTicks := floori(duration / tick)
	if _wheelShake and _wheelShake.is_valid():
		_wheelShake.kill()
	_wheelShake = _layoutWheel.create_tween()
	for i in nTicks:
		var d := Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
		_wheelShake.tween_property(_layoutWheel, "position", base + d, tick)
	_wheelShake.tween_property(_layoutWheel, "position", base, 0.08)


## result: ica.proto.event33.TurnResultInfo; onDone after the spin and the reward flight
func _spinOne(result: Dictionary, onDone: Callable) -> void:
	_onSpinEndCb = onDone
	_spin(int(result.get("wheelItemId", 0)), int(result.get("wheelMultipleId", 0)))
	_isSpinned = true


func _spin(giftID: int, multipleID: int) -> void:
	if giftID < 1 or multipleID < 1:
		return
	_isSpinning = true
	_giftId = giftID
	_multipleId = multipleID
	_wheelMultiple.onSpin(multipleID, _onSpinCompleted)
	_wheelGift.onSpin(giftID, Callable())
	_hideReward()


func _onSpinCompleted() -> void:
	_isSpinning = false
	_showGift()
	for gift in _gifts:
		gift.setBtnChangeGiftVisible(true)
	_playAnimRewardFlyToClaim(func():
		var cb := _onSpinEndCb
		_onSpinEndCb = Callable()
		if cb.is_valid():
			cb.call())


## the reward icons burst at the winning gift and fly to its claim node
func _playAnimRewardFlyToClaim(onComplete: Callable) -> void:
	var gift = _getGift(_giftId)
	var multiple = _getMultipleItem(_multipleId)
	if not gift or not multiple:
		onComplete.call()
		return
	var itemId: int = gift.getItemID()
	var itemAmount: float = gift.getItemAmount() * multiple.getX() * _currentX
	GameUtils.collectItem(itemId, itemAmount, GameUtils.getWorldPosition(gift), getNodeClaimGift(itemId), self, 0,
		onComplete)


func _showGift() -> void:
	_updateReward()
	_showReward()


func _addResourceAmount(itemId: int, amount: float) -> void:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			_setGold(_gold + amount)
		ItemConstants.ITEM_ID.GEM:
			_setGem(_gem + amount)


func _updateResources() -> void:
	_setGold(_myInfo("gold"))
	_setGem(_myInfo("ticket"))


func updateInfo() -> void:
	_updateResources()


func spentToken(amount: float) -> void:
	var pos := GameUtils.toNodeSpace(self, GameUtils.getWorldPosition(_imgFrameToken))
	Event28Widgets.animSpentItem(ItemConstants.ITEM_ID.EVENT_33_TOKEN, amount, self, pos)


## the reward line above the wheel: "amount [icon]", centred on the node
func _setReward(itemID: int, itemAmount: float) -> void:
	if itemID == 0 or itemAmount <= 0:
		return
	_txtReward.text = MeowUtils.formatNumber(itemAmount, 10)
	Utility.reloadImageTexture(_imgReward, ItemUtils.getItemImage(itemID))
	_imgReward.pivot_offset = Vector2(0, _imgReward.size.y * 0.5)  # anchor (0, 0.5)
	EventUiUtils.fitMax(_imgReward, REWARD_WIDTH, REWARD_WIDTH)
	var txtY := EventUiUtils.getPos(_txtReward).y
	var imgY := EventUiUtils.getPos(_imgReward).y
	_txtReward.size = _txtReward.get_minimum_size()
	_txtReward.pivot_offset = Vector2(_txtReward.size.x, _txtReward.size.y * 0.5)  # anchor (1, 0.5)
	var w := _txtReward.size.x
	var x := w - (w + _imgReward.size.x * _imgReward.scale.x) * 0.5
	EventUiUtils.setPos(_txtReward, Vector2(x, txtY))
	EventUiUtils.setPos(_imgReward, Vector2(x, imgY))


func _hideReward() -> void:
	var t := _rewardTween()
	t.tween_property(_nodeReward, "scale", Vector2(1.1, 1.1), 0.1)
	t.tween_property(_nodeReward, "scale", Vector2.ZERO, 0.15)


func _updateReward() -> void:
	var gift = _getGift(_giftId)
	var multiple = _getMultipleItem(_multipleId)
	if not gift or not multiple:
		return
	_setReward(gift.getItemID(), gift.getItemAmount() * multiple.getX() * _currentX)


func _showReward(cb: Callable = Callable()) -> void:
	var t := _rewardTween()
	t.tween_property(_nodeReward, "scale", Vector2(1.2, 1.2), 0.15)
	t.tween_property(_nodeReward, "scale", Vector2.ONE, 0.1)
	if cb.is_valid():
		t.tween_interval(0.2)
		t.tween_callback(cb)


var _nodeRewardTween: Tween = null


func _rewardTween() -> Tween:
	if _nodeRewardTween and _nodeRewardTween.is_valid():
		_nodeRewardTween.kill()
	_nodeRewardTween = _nodeReward.create_tween()
	return _nodeRewardTween


## the change gift popup under the gift's button (worldPos: Cocos)
func _showSelectRewardPopup(originId: int, options: Array, worldPos: Vector2, selectedGiftWidget) -> void:
	if options.size() > 0:
		_waitingChangeGiftSlot[originId] = selectedGiftWidget
		_changeRewardPopup.setGiftOptions(originId, options)
		EventUiUtils.setPos(_changeRewardPopup, GameUtils.toNodeSpace(_changeRewardPopup.get_parent(),
			Vector2(worldPos.x, worldPos.y - 20)))
		_changeRewardPopup.show_popup()


func _onChangeReward(slotId: int, selectedItemId: int, optionWidget) -> void:
	_selectedOptionWidget = optionWidget
	Event33Manager.getInstance().getNetwork().sendChangeGift(slotId, selectedItemId)


func onChangeGift(wheelGiftId: int, itemId: int) -> void:
	_selectedGifts[wheelGiftId] = itemId
	var gift = _waitingChangeGiftSlot.get(wheelGiftId)
	_waitingChangeGiftSlot.erase(wheelGiftId)
	_playAnimChangeGift(_selectedOptionWidget, gift, _doChangeGift)
	_changeRewardPopup.hide_popup()


func _doChangeGift() -> void:
	if _wheelGift:
		_wheelGift.doChangeGift(_selectedGifts)
	_selectedGifts = {}
	_updateReward()


## a copy of the chosen option jumps, then shrinks and flies onto the gift, which takes the new item
func _playAnimChangeGift(optionWidget, gift, callback: Callable) -> void:
	if not is_instance_valid(optionWidget) or not is_instance_valid(gift):
		if callback.is_valid():
			callback.call()
		return
	var tmpWidget: Control = optionWidget.duplicate()
	optionWidget.get_parent().add_child(tmpWidget)
	tmpWidget.global_position = optionWidget.global_position
	optionWidget.visible = false
	tmpWidget.reparent(self, true)  # Utility.changeParent(tmpWidget, this, NOTIFY)
	EventUiUtils.setLocalZOrder(tmpWidget, SCENE_LAYOUT_NOTIFY)
	var itemId: int = optionWidget.getItemId()
	var from := tmpWidget.position
	var to := from + Vector2(0, -10)
	var dest := GameUtils.toLocal(self, GameUtils.getWorldPosition(gift)) - tmpWidget.pivot_offset
	var t := tmpWidget.create_tween()
	# cc.jumpBy(0.3, 0, 10, 40, 1)
	t.tween_method(func(k: float): tmpWidget.position = from.lerp(to, k) + Vector2(0, -40 * 4 * k * (1 - k)), 0.0, 1.0, 0.3)
	t.tween_interval(0.08)
	t.tween_property(tmpWidget, "scale", Vector2(0.6, 0.6), 0.3)
	t.parallel().tween_property(tmpWidget, "position", dest, 0.3)
	t.parallel().tween_property(tmpWidget, "modulate:a", 0.0, 0.1).set_delay(0.2)
	t.tween_callback(func():
		if is_instance_valid(gift):
			gift.changeGift(itemId, _currentX))
	if callback.is_valid():
		t.tween_callback(callback)
	t.tween_callback(tmpWidget.queue_free)


func getNodeClaimGift(itemId: int) -> Control:
	match itemId:
		ItemConstants.ITEM_ID.EVENT_33_SUB_TOKEN:
			return _grandPrize.getNodeClaimToken()
		ItemConstants.ITEM_ID.EVENT_33_TOKEN:
			return _imgToken
		ItemConstants.ITEM_ID.GOLD:
			return _imgGold
		ItemConstants.ITEM_ID.GEM:
			return _imgDiamond
	return _btnInventory


## gifts: EventGiftData[]
func claimGifts(gifts: Array, callback: Callable, _isSpecial: bool = false):
	var items := EventRewardUtils.convertEventGiftDataToRewardItemData(gifts)
	return RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(items), callback)


func earnScore(plusScore: float) -> void:
	_grandPrize.earnScore(plusScore, Callable())


func highLight(_nodes: Array = []) -> void:
	pass


func unHighlight() -> void:
	pass


func changeMode(modeId: int) -> void:
	var info = Event33Manager.getInstance().getData().getModeInfo(modeId)
	if info:
		_currentX = float(info.get("rewardMultiple", 1))
		_wheelGift.setMultiple(_currentX)
		_updateReward()


func updateGrandPrizeProgress() -> void:
	if _grandPrize:
		_grandPrize.updateProgress()


func getModeMultiple() -> float:
	return _currentX


## ItemHintDelegate.showItemHint at a node
func showItemHintAtNode(itemId: int, node: CanvasItem, offsetY: float = 20) -> void:
	_hintDelegate.showItemHintAtNode(itemId, -1, node, offsetY)


## game.userData.getGold() / .ticket
static func _myInfo(key: String) -> float:
	return float(LobbyModule.getInstance().getMyUserInfo().get(key, 0))
