## ProphecyLayer — ported from src/game/prophecy/view/ProphecyLayer.js (+ view/aladdin and view/fortune-cookies
## ProphecyLayer behaviours; PopupBehavior, ProfileRenderer, ItemHintDelegate, InboxRewardLayerDelegate,
## ProphecyPaymentChannelDelegate, ExchangeItemBehavior). The fortune sticks: the roll packs (pay / gem), the
## gifts hint of the pack (the gacha gift, the point per roll, the event tokens a payment gives), the roll (the stick
## box shakes, the result popup), the stick rewards fly to the resources / the inventory, then the tokens fly to the
## milestones and the milestone rewards pop out (InboxRewardLayer), the tutorial on the first open.
## The Xin Xam offer icon (ProphecyOfferIcon, refreshOffer) under the milestones while the manager has an offer.
## The gifts hint ends with the roll currency a payment of the pack gives (addCurrencyIcon, ExchangeItemBehavior): an
## ItemCell + change arrow, the "Chọn quà" board picks the currency (requestChangeCurrency).
class_name ProphecyLayer
extends PopupBehavior

const THEME := ProtoEnum.prophecy.Theme_

var _manager: ProphecyManager = null
var _data: ProphecyData = null
var _rollResult: ProphecyData.RollResultData = null
var _selectedRollPack: Dictionary = {}
var _waitingRewardWidgets: Array = []  # ProphecyWidgets.MilestoneRewardWidget[]
var _waitingClaimMilestoneRewards: Array = []  # RewardItemData[]
var _waitingCurrentAccumulate := -1
var _btnRollEnabled := true
var _isMax := false
var _milestoneRewardPositions: Array = []  # Vector2[] (Cocos, _layoutUI)
var _tokens: Array = []  # ItemCell[]
## ExchangeItemBehavior: the currency icon of the gifts hint, its options (Event33Data.RewardOption), the board
var _currencyIcon: ItemCell = null
var _exchangeOptions: Array = []
var _exchangeSelectedId := 0
var _changeRewardPopup: Event33Views.ChangeRewardPopup = null
var _rollCost := 0
var _gold := 0.0
var _diamond := 0.0
var _shell := 0.0
var _theme := 0
var _scaleSpineBackground := 0.7
var _txtQuestionMarkY := 0.0
var _hintDelegate: ItemHintDelegate = null
var _guideLayer: ProphecyPopups.GuideLayer = null
var _btnRollTween: Tween = null
var _enteredOnce := false
var _offerIcon: ProphecyOfferIcon = null

var _stickBoxWidget: ProphecyWidgets.StickBox
var _milestoneWidget: ProphecyWidgets.MilestoneWidget
var _nodePay: ProphecyWidgets.NodePay
var _gachaStaticHint: ProphecyWidgets.GachaHintWidget
var _gachaBoxHint: ProphecyWidgets.GachaHintWidget
var _resultPopup: ProphecyPopups.ResultPopup
var _glowGachaGift: ProphecyWidgets.RewardGlow
var _glowProphecyPoint: ProphecyWidgets.RewardGlow
var _spineBackground: EventSpine = null

var _layoutUI: Control
var _blackBackground: Control
var _layoutRoll: Control
var _layoutSkipShaking: Control
var _btnSkip: Control
var _layoutElements: Control
var _layoutBtnRoll: Control
var _imgBtnRoll: Control
var _txtRoll: Label
var _layoutCost: Control
var _txtGemCost: Label
var _layoutRollAmount: Control
var _txtRollAmount: Label
var _layoutGiftsHint: Control
var _imgGiftsHintBg: Control
var _layoutGachaGift: Control
var _imgGiftBox: Control
var _txtQuestionMark: Label
var _layoutProphecyPoint: Control
var _imgPoint: Control
var _txtPointPerRoll: Label
var _nodePayment: Control
var _layoutChannel: ProphecyWidgets.PaymentChannel = null
var _layoutHelp: Control
var _layoutBack: Control
var _txtRollTodayCount: Node
var _imgIconShell: Control
var _imgIconGold: Control
var _imgIconDiamond: Control
var _txtAmountShell: Label
var _txtAmountGold: Label
var _txtAmountDiamond: Label
var _imgStick: Control
var _txtResultNumber: Label
var _imgInventory: Control


## ProphecyLayer.create: the layout of the current theme
static func create() -> ProphecyLayer:
	var layer := ProphecyLayer.new()
	layer._build()
	return layer


## the own nodes (nested layouts excluded), the nested widgets adopted
func _own(n: String) -> Node:
	return ProphecyWidgets.findOwn(_rootNode, n)


func _build() -> void:
	_theme = ProphecyThemeUtils.getTheme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(ProphecyThemeUtils.getCCSFile("ProphecyLayer"))
	_layoutUI = _own("_layoutUI")
	_blackBackground = _own("_blackBackground")
	_layoutRoll = _own("_layoutRoll")
	_layoutSkipShaking = _own("_layoutSkipShaking")
	_btnSkip = _own("_btnSkip")
	_layoutElements = _own("_layoutElements")
	_layoutBtnRoll = _own("_layoutBtnRoll")
	_imgBtnRoll = _own("_imgBtnRoll")
	_txtRoll = _own("_txtRoll")
	_layoutCost = _own("_layoutCost")
	_txtGemCost = _own("_txtGemCost")
	_layoutRollAmount = _own("_layoutRollAmount")
	_txtRollAmount = _own("_txtRollAmount")
	_layoutGiftsHint = _own("_layoutGiftsHint")
	_imgGiftsHintBg = _own("_imgGiftsHintBg")
	_layoutGachaGift = _own("_layoutGachaGift")
	_imgGiftBox = _own("_imgGiftBox")
	_txtQuestionMark = _own("_txtQuestionMark")
	_layoutProphecyPoint = _own("_layoutProphecyPoint")
	_imgPoint = _own("_imgPoint")
	_txtPointPerRoll = _own("_txtPointPerRoll")
	_nodePayment = _own("_nodePayment")
	_layoutHelp = _own("_layoutHelp")
	_layoutBack = _own("_layoutBack")
	_txtRollTodayCount = _own("_txtRollTodayCount")
	_imgIconShell = _own("_imgIconShell")
	_imgIconGold = _own("_imgIconGold")
	_imgIconDiamond = _own("_imgIconDiamond")
	_txtAmountShell = _own("_txtAmountShell")
	_txtAmountGold = _own("_txtAmountGold")
	_txtAmountDiamond = _own("_txtAmountDiamond")
	_imgStick = _own("_imgStick")
	_txtResultNumber = _own("_txtResultNumber")
	_imgInventory = _own("_imgInventory")
	# the nested widgets
	_stickBoxWidget = ProphecyWidgets.StickBox.new()
	EventUiUtils.adopt(_stickBoxWidget, _own("_stickBoxWidget"))
	_stickBoxWidget.bindLayout()
	_milestoneWidget = ProphecyWidgets.MilestoneWidget.new()
	EventUiUtils.adopt(_milestoneWidget, _own("_milestoneWidget"))
	_milestoneWidget.bindLayout()
	_nodePay = ProphecyWidgets.NodePay.new()
	EventUiUtils.adopt(_nodePay, _own("_nodePay"))
	_nodePay.bindLayout()
	_gachaStaticHint = ProphecyWidgets.GachaHintWidget.new()
	EventUiUtils.adopt(_gachaStaticHint, _own("_gachaStaticHint"))
	_gachaStaticHint.bindLayout()
	_gachaBoxHint = ProphecyWidgets.GachaHintWidget.new()
	EventUiUtils.adopt(_gachaBoxHint, _own("_gachaBoxHint"))
	_gachaBoxHint.bindLayout()
	_glowGachaGift = ProphecyWidgets.RewardGlow.new()
	EventUiUtils.adopt(_glowGachaGift, _own("_glowGachaGift"))
	_glowProphecyPoint = ProphecyWidgets.RewardGlow.new()
	EventUiUtils.adopt(_glowProphecyPoint, _own("_glowProphecyPoint"))
	var channelHolder := _own("_layoutChannel") as Control
	if channelHolder:
		_layoutChannel = ProphecyWidgets.PaymentChannel.new()
		_layoutChannel.adoptLayout(channelHolder)
	_resultPopup = ProphecyPopups.ResultPopup.new()
	EventUiUtils.adopt(_resultPopup, _own("_resultPopup"))
	_resultPopup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resultPopup.bindLayout()
	if _theme != THEME.Aladdin and _theme != THEME.FortuneCookies:
		_spineBackground = ProphecyWidgets.attachSpine(_own("_spineBackground"), Res.spine_prophecy_background, "background", true)
	_initPopup(PopupBehavior.BGR_ALPHA)
	_bgr.visible = false  # (a cc.Layer: no black layer of its own)
	_hintDelegate = ItemHintDelegate.new(self)


func ovr_rootNode() -> Control:
	return null


func _ready() -> void:
	super()
	# ctor: _txtQuestionMarkY = _txtQuestionMark.y; read in the tree (out of it the percent-anchored label had no
	# position yet: 60, the variant 2 onChangeBuff put the "?" / "x<points>" at the top, not 10 lower, PIS-2587)
	_txtQuestionMarkY = EventUiUtils.getPos(_txtQuestionMark).y
	initUI()
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_d = null): onProfileUpdated())
	EventBus.addListenerToNode(self, CustomEvent.PROFILE_UPDATED, func(_d = null): onProfileUpdated())
	_onEnterTransitionDidFinish.call_deferred()


func _exit_tree() -> void:
	Sound.playLastMusic()
	if _manager and _manager.getView() == self:
		_manager.setPopup(null)


func initUI() -> void:
	_initProfile()
	_initEvents()
	_initNodePayment()
	_initChangeRewardPopup()
	_milestoneWidget.setHintDelegate(_hintDelegate)
	_resultPopup.setItemHintDelegate(_hintDelegate)
	_resultPopup.visible = false
	_imgStick.visible = false
	_resultPopup.setHideCallback(_onClaimStickRewards)
	_stickBoxWidget.randomNumber(false)
	_initOfferIcon()
	_layoutSkipShaking.visible = false
	_imgInventory.visible = false
	EventUiUtils.setY(_txtRollTodayCount, EventUiUtils.getPos(_milestoneWidget).y - 50)
	_waitingRewardWidgets = []
	_waitingClaimMilestoneRewards = []
	_milestoneRewardPositions = []
	_gachaStaticHint.visible = true
	_gachaStaticHint.setArrowPosition(GameUtils.getWorldPosition(_layoutGachaGift))
	_gachaStaticHint.setCloseOnTouchOutSide(false)
	_gachaStaticHint.setType(ProphecyWidgets.GachaHintWidget.Type.Item)
	_gachaBoxHint.visible = false
	_tokens = []
	_glowGachaGift.playIdle()
	_glowProphecyPoint.playIdle()
	var imgBackground = _own("_imgBackground")
	if imgBackground:
		Utility.scaleBgrToFull(imgBackground)
	if _blackBackground:
		_blackBackground.visible = false
	_scaleSpineBackground = 0.7
	if _spineBackground:
		_spineBackground.scale = Vector2.ONE * _scaleSpineBackground


func _onEnterTransitionDidFinish() -> void:
	if not is_inside_tree():
		return
	_enteredOnce = true
	_checkToShowTut()
	onSelectChannel(_nodePay.getChannel())
	syncRollBtnState()
	playBgm()


func _initProfile() -> void:
	syncCurrency()


func _initEvents() -> void:
	GameUtils.initPressableWidget(_layoutHelp, _onBtnHelpClicked)
	if _layoutRoll:
		GameUtils.initPressableWidget(_layoutRoll, _requestRoll)
	GameUtils.initPressableWidget(_layoutBtnRoll, _requestRoll)
	GameUtils.initPressableWidget(_btnSkip, _skipAnim)
	GameUtils.initPressableWidget(_layoutProphecyPoint, _onProphecyPointClicked)


func _checkToClose() -> void:
	if canClose():
		_close()


func _onBtnCloseClicked() -> void:
	_checkToClose()


## the pay channels of the SHOP_PROPHECY shop (the layer is their delegate)
func _initNodePayment() -> void:
	if _layoutChannel:
		_layoutChannel.setDelegate(self)
		_layoutChannel.loadChannels()


func _onGachaBoxClicked() -> void:
	_gachaBoxHint.showAtTarget(_layoutGachaGift, ProphecyWidgets.GachaHintWidget.Type.Item)


func _onProphecyPointClicked() -> void:
	_gachaBoxHint.showAtTarget(_layoutProphecyPoint, ProphecyWidgets.GachaHintWidget.Type.ProphecyPoint)


func setManager(manager: ProphecyManager) -> void:
	_manager = manager
	refreshOffer()


func _initOfferIcon() -> void:
	refreshOffer()


## the offer icon again (a new / claimed / gone offer); before the layer is in the tree initUI makes it
func refreshOffer() -> void:
	if is_instance_valid(_offerIcon):
		_offerIcon.queue_free()
	_offerIcon = null
	var offer = _manager.getOffer() if _manager else null
	if offer == null or not is_inside_tree():
		return
	_offerIcon = ProphecyOfferIcon.create(offer)
	_offerIcon.z_index = 100
	add_child(_offerIcon)
	var milestoneY := EventUiUtils.getPos(_milestoneWidget).y
	EventUiUtils.setPos(_offerIcon, Vector2(size.x - 80, milestoneY - 130))


func getOfferIcon() -> ProphecyOfferIcon:
	return _offerIcon if is_instance_valid(_offerIcon) else null


func setData(data: ProphecyData) -> void:
	_data = data
	_rollResult = null
	syncRollBtnState()
	_milestoneWidget.setData(data.getCurrentAccumulate(), data.getMilestones())
	if data.getVariant() == 2:
		onChangeBuff(data.getCurrentBuffSelected())
	# the pay node was built in _ready (add_child) before the data: its tokens / currency selector again, with it
	if _nodePay:
		updateBonusToken()


func resetUI() -> void:
	_stickBoxWidget.reset()
	showUIElements()


func syncRollBtnState() -> void:
	if not _data:
		return
	_setRollState(_data.getTodayCnt(), _data.getLimitPerDay(), _data.getPaidPriceIds())
	_setRollCountToday(_data.getTodayCnt(), _data.getLimitPerDay())


## max today: the roll button grayed; a paid roll waiting: the roll button (+ the count); else the packs
func _setRollState(todayCnt: int, limitCnt: int, paidPriceIds: Array) -> void:
	var themed := _theme == THEME.Aladdin or _theme == THEME.FortuneCookies
	if themed:
		_layoutRoll.visible = true
	_isMax = todayCnt >= limitCnt
	if _isMax:
		_setRollCost(0)
		disableBtnRoll()
		_nodePayment.visible = false
		_layoutBtnRoll.visible = true
		_layoutRollAmount.visible = false
		if themed:
			_layoutRoll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layoutGiftsHint.visible = true
		_gachaStaticHint.visible = true
		return
	var rollCnt := paidPriceIds.size()
	var nodePayVisible := rollCnt == 0
	_nodePayment.visible = nodePayVisible
	if themed:
		_layoutRoll.visible = not nodePayVisible
	_layoutBtnRoll.visible = not nodePayVisible
	_layoutGiftsHint.visible = nodePayVisible
	_gachaStaticHint.visible = nodePayVisible
	_layoutRollAmount.visible = rollCnt > 0
	if rollCnt > 0:
		var pack = _data.getRollPack(paidPriceIds[0])
		if pack:
			onSelectPricePack(pack)
		_setRollCost(0)
		highlightBtnRoll()
		if themed:
			_stickBoxWidget.playAnimCanRoll()
		_txtRollAmount.text = str(rollCnt)
	else:
		onSelectPriceId(_nodePay.getSelectedPriceId(), _nodePay.getPrice())


func _onBtnHelpClicked() -> void:
	if not is_instance_valid(_guideLayer):
		_guideLayer = ProphecyPopups.GuideLayer.create()
		add_child(_guideLayer)
		_guideLayer.z_index = 1001
	_guideLayer.show_popup()


func _setRollCost(cost: int) -> void:
	_rollCost = cost
	if cost == 0:
		_layoutCost.visible = false
		EventUiUtils.setY(_txtRoll, _layoutBtnRoll.size.y * 0.6)
	else:
		if _btnRollTween:
			_btnRollTween.kill()
		EventUiUtils.setY(_txtRoll, _layoutBtnRoll.size.y * 0.75)
		_layoutCost.visible = true
		_txtGemCost.text = str(cost)
		ProphecyWidgets.alignCenterNodes(_layoutCost.get_children(), 10)
		_updateTextCostColor()


func onProfileUpdated() -> void:
	syncGem()


func _updateTextCostColor() -> void:
	var isEnough := _myInfo("ticket") >= _rollCost
	LabelStyle.setTextColor(_txtGemCost, Color("#ffffff") if isEnough else Color("#ff7777"))


func highlightBtnRoll() -> void:
	_layoutBtnRoll.mouse_filter = Control.MOUSE_FILTER_STOP
	GameUtils.setGrayScaleEnabled(_imgBtnRoll, false)
	if _btnRollTween:
		_btnRollTween.kill()
	_btnRollTween = ProphecyWidgets.touchMe(_layoutBtnRoll)


func disableBtnRoll() -> void:
	GameUtils.setGrayScaleEnabled(_imgBtnRoll, true)
	if _btnRollTween:
		_btnRollTween.kill()
		_btnRollTween = null
	_layoutBtnRoll.scale = Vector2.ONE


## "rolls today: N/limit" (the theme's text)
func _setRollCountToday(todayCnt: int, limitPerDay: int) -> void:
	var num := "<font color=#ffff00 size=24> " + str(todayCnt) + "/" + str(limitPerDay) + "</font>"
	var s := ""
	match _theme:
		THEME.Aladdin:
			s = Localization.text("txt_aladdin_roll_count_today").replace("{number}", num)
		THEME.FortuneCookies:
			s = "<font outline=#0000000,2 size=24 color=#FFFFFF > " + Localization.text("txt_fortune_cookies_roll_count_today") + "</font>"
			s = s.replace("{number}", num)
		_:
			s = Localization.text("txt_prophecy_roll_count_today").replace("{number}", num)
	if _txtRollTodayCount.has_method("setString"):
		_txtRollTodayCount.setString(s)
	else:
		_txtRollTodayCount.text = s


func _requestRoll() -> void:
	if _isMax:
		PopupManager.showPopupInform("txt_prophecy_comback_tomorrow", "emo_2.png", true)
		return
	if _rollCost > 0 and _rollCost > _myInfo("ticket"):
		PopupManager.showPopupOutOfGem()
		return
	if not _btnRollEnabled:
		return
	if not _selectedRollPack.is_empty():
		_manager.requestRoll(int(_selectedRollPack["_roll_id"]))


func _skipAnim() -> void:
	_stickBoxWidget.skipAnim()
	_layoutSkipShaking.visible = false
	ProphecyManager.clientLog("ProphecySkipAnim")


func hideUIElements() -> void:
	ProphecyWidgets.fadeOutThenHide(_layoutElements)


func showUIElements() -> void:
	ProphecyWidgets.visibleThenFadeIn(_layoutElements)


func onRollResult(result: ProphecyData.RollResultData) -> void:
	_rollResult = result
	_waitingCurrentAccumulate = result.currentAccumulate
	_waitingClaimMilestoneRewards = result.milestoneRewards
	playRollAnim(result.number)
	_btnRollEnabled = false


func playRollAnim(resultNumber: int) -> void:
	_txtResultNumber.text = str(resultNumber)
	_stickBoxWidget.playAnimRoll(resultNumber, _onShakeDone, _onRollDone)
	if _spineBackground:
		var t := _spineBackground.create_tween()
		t.tween_interval(0.7)
		t.tween_property(_spineBackground, "scale", Vector2.ONE * 0.9 * _scaleSpineBackground, 0.3)
	ProphecyWidgets.visibleThenFadeIn(_layoutSkipShaking)
	hideUIElements()
	if _theme == THEME.Aladdin or _theme == THEME.FortuneCookies:
		_layoutRoll.visible = false


func _onShakeDone() -> void:
	ProphecyWidgets.fadeOutThenHide(_layoutSkipShaking)
	if _spineBackground:
		var t := _spineBackground.create_tween()
		t.tween_interval(0.2)
		t.tween_property(_spineBackground, "scale", Vector2.ONE * _scaleSpineBackground, 0.3)


func _onRollDone() -> void:
	ProphecyWidgets.fadeOutThenHide(_layoutSkipShaking)
	if _blackBackground:
		ProphecyWidgets.fadeOut(_blackBackground)
	syncRollBtnState()
	showUIElements()
	showResultPopup()
	onSelectChannel(_nodePay.getChannel())


## the stick rewards fly to gold / gem / shell or the inventory, then the milestones
func _onClaimStickRewards() -> void:
	var rewardWidgets := _resultPopup.getRewardWidgets()
	var inventoryShouldVisible := false
	for w in rewardWidgets:
		if getNodeClaimGift(w.getData().getID()) == _imgInventory:
			inventoryShouldVisible = true
	for i in rewardWidgets.size():
		var widget: Control = rewardWidgets[i]
		var itemData: RewardItemData = widget.getData()
		var itemID := itemData.getID()
		var itemAmount := itemData.getAmount()
		var isLast := i == rewardWidgets.size() - 1
		GameUtils.collectItem(itemID, itemAmount, GameUtils.getWorldPosition(widget), getNodeClaimGift(itemID), self, 0,
			func():
				_addReward(itemID, itemAmount)
				if inventoryShouldVisible and isLast:
					ProphecyWidgets.fadeOutThenHide(_imgInventory))
	if inventoryShouldVisible:
		_imgInventory.modulate.a = 0
		ProphecyWidgets.visibleThenFadeIn(_imgInventory)
	_resultPopup.hide_popup()
	get_tree().create_timer(0.7).timeout.connect(func():
		if is_inside_tree():
			_checkClaimMilestoneRewards())
	if _waitingClaimMilestoneRewards.size() <= 0:
		_btnRollEnabled = true
	showUIElements()
	syncRollBtnState()


func _addReward(itemId: int, amount: float) -> void:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			setGold(_gold + amount)
		ItemConstants.ITEM_ID.GEM:
			setGem(_diamond + amount)
		ItemConstants.ITEM_ID.MEDAL:
			setMedal(_shell + amount)


## the tokens fly to the milestone bar, which fills to each milestone reached (its reward pops out)
func _checkClaimMilestoneRewards() -> void:
	if _waitingCurrentAccumulate <= 0:
		return
	if _milestoneWidget.isMax():
		_btnRollEnabled = true
		_waitingClaimMilestoneRewards = []
		return
	var addingCnt := _waitingCurrentAccumulate - _milestoneWidget.getCurrent()
	animCollectToken(addingCnt, func():
		_playAnimMilestoneToNextReward()
		if _waitingClaimMilestoneRewards.size() > 0:
			_initMilestoneRewardPositions(_waitingClaimMilestoneRewards.size()))


func animCollectToken(amount: int, callback: Callable) -> void:
	amount = mini(amount, 50)
	if amount <= 0:
		callback.call()
		return
	var fromPos := GameUtils.toWorld(_layoutUI, _layoutUI.size * 0.5)
	var toPos := GameUtils.getWorldPosition(_milestoneWidget.getTokenNode())
	ActionUtils.collectItems(self, "", [ProphecyThemeUtils.getToken()], amount, GameUtils.toNodeSpace(self, fromPos),
		GameUtils.toNodeSpace(self, toPos), Callable(), 1, null, Vector2(50, 50), callback)


func _playAnimMilestoneToNextReward() -> void:
	var milestoneRewards := _waitingClaimMilestoneRewards
	var currentAccumulate := _waitingCurrentAccumulate
	var nearestGift = _milestoneWidget.getNearestGift()
	if not nearestGift:
		_claimWaitingMilestoneWidget(milestoneRewards)
		return
	var nearestRequired: int = nearestGift.getRequiredToken()
	if nearestRequired > currentAccumulate:
		_milestoneWidget.playAnimAddAccumulate(currentAccumulate, func():
			_milestoneWidget.setData(currentAccumulate, _data.getMilestones())
			_claimWaitingMilestoneWidget(milestoneRewards))
	else:
		_milestoneWidget.playAnimAddAccumulate(nearestRequired, func():
			_popOutMilestoneReward(nearestGift)
			_milestoneWidget.setData(nearestRequired, _data.getMilestones())
			_playAnimMilestoneToNextReward())


## the spots of the popped rewards: rows of 5 under the milestone bar (Cocos points of _layoutUI)
func _initMilestoneRewardPositions(rewardCount: int) -> void:
	var positions := []
	var nCol := mini(rewardCount, 5)
	var nRow := ceili(rewardCount / float(nCol))
	var dx := 70.0
	var dy := 70.0
	var startX := _layoutUI.size.x / 2 - (nCol - 1) * dx / 2
	var startY := EventUiUtils.getPos(_milestoneWidget).y - 80
	for r in nRow:
		for c in nCol:
			positions.append(Vector2(startX + c * dx, startY - r * dy))
	positions.reverse()
	_milestoneRewardPositions = positions


## the popped rewards jump to the centre, then the reward popup
func _claimWaitingMilestoneWidget(milestoneRewards: Array) -> void:
	_waitingClaimMilestoneRewards = []
	_waitingCurrentAccumulate = -1
	if _waitingRewardWidgets.size() <= 0:
		_btnRollEnabled = true
		return
	milestoneRewards = _mergeItems(milestoneRewards)
	var center := _layoutUI.size * 0.5
	var rewardCnt := _waitingRewardWidgets.size()
	for i in rewardCnt:
		var reward: Control = _waitingRewardWidgets[i]
		var isLast := i == rewardCnt - 1
		var t := reward.create_tween()
		t.tween_interval(1)
		_tweenJump(t, reward, center, 50, 0.5)
		if isLast:
			t.tween_callback(func(): showRewardPopup(milestoneRewards))
		t.tween_callback(reward.queue_free)
	_waitingRewardWidgets = []
	_btnRollEnabled = true


## cc.jumpTo(duration, p (Cocos, parent space), height, 1)
func _tweenJump(t: Tween, node: Control, p: Vector2, height: float, duration: float) -> void:
	var from := EventUiUtils.getPos(node)
	t.tween_method(func(k: float):
		EventUiUtils.setPos(node, from.lerp(p, k) + Vector2(0, height * 4 * k * (1 - k))), 0.0, 1.0, duration)


static func _mergeItems(items: Array) -> Array:
	var order := []
	var sums := {}
	for it in items:
		if not sums.has(it.getID()):
			order.append(it.getID())
			sums[it.getID()] = 0.0
		sums[it.getID()] += it.getAmount()
	return order.map(func(id): return RewardItemData.createWithData(id, sums[id]))


## a copy of the milestone reward jumps (easeOut 2) to its spot
func _popOutMilestoneReward(reward: ProphecyWidgets.MilestoneRewardWidget) -> void:
	var position := GameUtils.toNodeSpace(_layoutUI, GameUtils.getWorldPosition(reward))
	var widget := ProphecyWidgets.MilestoneRewardWidget.create()
	widget.setData(reward.getItemId(), reward.getAmount())
	widget.setIsHighlight(true)
	_layoutUI.add_child(widget)
	EventUiUtils.setPos(widget, position)
	var desPos: Vector2 = _milestoneRewardPositions.pop_back() if _milestoneRewardPositions.size() > 0 else _layoutUI.size * 0.5
	var t := widget.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tweenJump(t, widget, desPos, 50, 0.5)
	_waitingRewardWidgets.append(widget)


func showRewardPopup(rewards: Array) -> void:
	var popup := InboxRewardLayer.showLayer(rewards)
	if popup:
		popup.setCallback(syncCurrency)


func getNodeClaimGift(itemId: int) -> Control:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return _imgIconGold
		ItemConstants.ITEM_ID.GEM:
			return _imgIconDiamond
		ItemConstants.ITEM_ID.MEDAL:
			return _imgIconShell
	return _imgInventory


func onPaySuccess() -> void:
	syncRollBtnState()
	syncGold()
	syncGem()


func showResultPopup() -> void:
	if not _rollResult:
		return
	_resultPopup.visible = true
	_resultPopup.setData(_rollResult)
	_resultPopup.setPriceId(int(_selectedRollPack.get("_roll_id", 0)))
	_resultPopup.show_popup()
	if _theme == THEME.Aladdin or _theme == THEME.FortuneCookies:
		hideUIElements()
	else:
		Sound.playSoundEffect(SoundEffects.prophecy_reward)


func canClose() -> bool:
	return _waitingClaimMilestoneRewards.size() <= 0


func onSelectChannel(channel: int) -> void:
	_nodePay.setChannel(channel)


## the channels panel shows with 2+ channels
func updateChannelPanelVisible() -> void:
	if _layoutChannel and _layoutChannel.getChannelCnt() > 1:
		EventUiUtils.playTimeline(self, "ShowChannels")
	else:
		EventUiUtils.playTimeline(self, "HideChannels")


func onSelectPriceId(_priceId: int, _realPrice: float = 0) -> void:
	pass


## the pack shown: its points per roll, the gift box size (variant 2: the amount range), the stick box skin,
## the event tokens of its price, the hint ranges
func onSelectPricePack(pack: Dictionary) -> void:
	_selectedRollPack = pack
	_txtPointPerRoll.text = "x" + str(int(pack.get("pointPerRoll", 0)))
	TextUtils.fitTextWidth(_txtPointPerRoll, _imgPoint.size.x)
	var dScale := 0.0
	var strAmount := ""
	if _data and _data.getVariant() == 2:
		dScale = 0.05
		var item := _data.getReward1()
		if item:
			var bonusFactor := float(pack.get("bonusFactor2", 0))
			strAmount = "x" + str(int(maxf(roundf(item.getMinAmount() * bonusFactor), 1))) + "~" \
				+ str(int(roundf(item.getMaxAmount() * bonusFactor)))
	var priceId := int(pack.get("_roll_id", 0))
	_imgGiftBox.scale = Vector2.ONE * minf(0.35 + priceId / 40.0 + dScale, 1)
	_stickBoxWidget.onSelectPack(pack)
	if strAmount != "":
		_txtQuestionMark.text = strAmount
		TextUtils.fitTextWidth(_txtQuestionMark, _imgGiftBox.size.x * _imgGiftBox.scale.x * 1.2)
		LabelStyle.setFontSize(_txtPointPerRoll, Utility._settings(_txtQuestionMark).font_size)
	updateBonusToken()
	if float(pack.get("price", 0)):
		updateChannelPanelVisible()
	elif _layoutChannel:
		_layoutChannel.visible = false
	_gachaStaticHint.updatePriceID(priceId)
	_gachaStaticHint.setArrowPosition(GameUtils.getWorldPosition(_layoutGachaGift))
	if int(pack.get("gemPrice", 0)):
		ProphecyManager.clientLog("XXViewGem")


func onMilestoneClaimResponse(rewards: Array, currentAccumulate: int) -> void:
	_waitingCurrentAccumulate = currentAccumulate
	_waitingClaimMilestoneRewards = rewards


## variant 2: the chosen buff on the gift box
func onChangeBuff(curBuffId: int) -> void:
	if _gachaStaticHint:
		_gachaStaticHint.selectedBuff(curBuffId)
	Utility.reloadImageTexture(_imgGiftBox, ItemUtils.getItemImage(curBuffId))
	EventUiUtils.setY(_txtQuestionMark, _txtQuestionMarkY - 10)
	EventUiUtils.setY(_txtPointPerRoll, EventUiUtils.getPos(_txtQuestionMark).y)
	LabelStyle.setFontSize(_txtPointPerRoll, Utility._settings(_txtQuestionMark).font_size)


## the guide on the first open of the user
func _checkToShowTut() -> bool:
	var key := "Prophecy_Tut_" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	if not UserData.getBoolFromKey(key, false):
		UserData.setBoolFromKey(key, true)
		_onBtnHelpClicked()
		return true
	return false


## the tokens of the running events a payment of the pack's price gives (gem packs: none)
func updateBonusToken() -> void:
	var price := _nodePay.getPrice()
	for t in _tokens:
		if is_instance_valid(t):
			t.queue_free()
	_tokens = []
	if not price:
		_relayoutBonusItem([_layoutGachaGift, _layoutProphecyPoint])
		return
	var rate := ShopModuleData.getInstance().getTokenRate(_nodePay.getChannel())
	var tokens := getListTokenEvent(price, _nodePay.getChannel())
	var ignoreNerfToken := getIgnoreNerfTokenIds()
	if tokens.is_empty():
		_relayoutBonusItem([_layoutGachaGift, _layoutProphecyPoint])
		return
	for token in tokens:
		var item := ItemCell.create()
		var itemId: int = token["id"] if int(token["id"]) > 0 else int(token.get("extraId", 0))
		var amount: float = token["amount"] if ignoreNerfToken.has(itemId) else floorf(token["amount"] * rate)
		# the scale given to setIcon is the inner one of _imgItem, times the item's own (0.82 below): a real item
		# has an inner scale 1, so a bundle has GIFT_BUNDLE_ICON_INNER_SCALE (1) to come out the same size
		var iconScale := giftBundleIconInnerScale() if isGiftBundleMarker(itemId) else 0.6
		if token.has("icon"):
			item.setIcon(token["icon"], iconScale, itemId)
		else:
			item.setID(itemId)
		attachBundleOverlayIcon(item, token)
		item.setAmount(floorf(amount))
		item.scale = Vector2(0.82, 0.82)
		item.setAlignVerticalCenter()
		item.setItemTouchCallback(true, func(sender: Control, _type: int):
			_hintDelegate.showItemHintAtNode(itemId, 0, sender, 20))
		_tokens.append(item)
		_layoutGiftsHint.add_child(item)
	addCurrencyIcon()
	_relayoutBonusItem([_layoutGachaGift, _layoutProphecyPoint] + _tokens)



## the roll currency the pack's gold / gems are worth (min pack of the channel for the price), as the selector icon
func addCurrencyIcon() -> void:
	if _data == null:  # _ready (initUI -> pay node) runs before setData
		return
	var realPrice := _nodePay.getPrice()
	var shopInfo := _manager.getShopData()
	var shopChannel := shopInfo.getChannelInfo(_nodePay.getChannel()) if shopInfo else null
	if shopChannel == null:
		return
	var paymentPackInfo := shopChannel.getMinPackForPrice(realPrice)
	var reward = paymentPackInfo.getValue() if paymentPackInfo else null
	if reward == null:
		return
	var currencyIds := _data.getCurrencyIds()
	if currencyIds.is_empty():
		return
	var selectedCurrencyId := _data.getCurrencyId()
	var chosenCurrencyId := int(currencyIds[0])
	for c in currencyIds:
		if int(c) == selectedCurrencyId:
			chosenCurrencyId = int(c)
	var currencies := []
	for id in currencyIds:
		currencies.append(Event33Data.RewardOption.create3(int(id), _data.getCurrencyAmountWithAmount(float(reward["amount"]), int(id)), false))
	_currencyIcon = _createBtnItemExchange(currencies, selectedCurrencyId)
	_currencyIcon.setID(chosenCurrencyId)
	_currencyIcon.setAmount(floorf(_data.getCurrencyAmountWithAmount(float(reward["amount"]), chosenCurrencyId)))
	_currencyIcon.scale = Vector2(0.82, 0.82)
	_currencyIcon.setAlignVerticalCenter()
	_tokens.append(_currencyIcon)
	_layoutGiftsHint.add_child(_currencyIcon)


# ──────────────────────── ExchangeItemBehavior ────────────────────────

func getExchangeIcon() -> ItemCell:
	return _currencyIcon if is_instance_valid(_currencyIcon) else null


## the "Chọn quà" board (CCChangeRewardPopup) on the layer, above it (z 100)
func _initChangeRewardPopup() -> void:
	var placeholder: Control = load(Ccs.CCChangeRewardPopup).instantiate()
	placeholder.name = "_changeRewardPopup"
	add_child(placeholder)
	_changeRewardPopup = Event33Views.ChangeRewardPopup.adoptFrom(placeholder)
	_changeRewardPopup.setOnDoneCallback(_onChangeReward)
	_changeRewardPopup.visible = false
	_changeRewardPopup.z_index = 100


## ItemCellExchange: the item + the change arrow (its options, the selected one)
func _createBtnItemExchange(options: Array, selectedId: int) -> ItemCell:
	var icon := ItemCell.create()
	icon.z_index = 1
	_exchangeOptions = []
	for o in options:
		_exchangeOptions.append(Event33Data.RewardOption.create3(o.getID(), o.getAmount(), o.getID() == selectedId))
	_exchangeSelectedId = selectedId
	var btn := TextureButton.new()
	btn.name = "_exchangeBtn"
	btn.texture_normal = ResMgr.getTexture("change_arrow.png")
	if btn.texture_normal:
		btn.size = btn.texture_normal.get_size()
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2(0.625, 0.625)
	icon._pnlBackground.add_child(btn)
	EventUiUtils.setPos(btn, icon._pnlBackground.size * 0.7)
	btn.visible = not _exchangeOptions.is_empty()
	btn.pressed.connect(func(): showPopupExchangeCurrency(icon))
	return icon


## the board under the icon (kept inside the screen)
func showPopupExchangeCurrency(icon: ItemCell = null) -> void:
	if icon == null:
		icon = getExchangeIcon()
	if icon == null or _changeRewardPopup == null:
		return
	for o in _exchangeOptions:
		o.setIsSelected(o.getID() == _exchangeSelectedId)
	var worldPos := GameUtils.getWorldPosition(icon)
	var popupSize := _changeRewardPopup.getPopupSize()
	var win := GameUtils.getWinSize(self)
	if worldPos.x - popupSize.x * 0.5 <= 0:
		worldPos.x = popupSize.x * 0.5
	elif worldPos.x + popupSize.x * 0.5 >= win.x:
		worldPos.x = win.x - popupSize.x * 0.5
	_changeRewardPopup.setGiftOptions(0, _exchangeOptions)
	EventUiUtils.setPos(_changeRewardPopup, GameUtils.toNodeSpace(_changeRewardPopup.get_parent(), worldPos))
	_changeRewardPopup.show_popup()


## ExchangeItemBehavior._onChangeReward (+ the layer's override): the icon shows the picked currency, the data keeps
## it, the server is told (the JS base and its override both send requestChangeCurrency: sent once here)
func _onChangeReward(_slotId: int, selectedItemId: int, optionWidget) -> void:
	var icon := getExchangeIcon()
	if icon:
		icon.setID(optionWidget.getItemId())
		icon.setAmount(ceilf(optionWidget.getItemAmount()))
		icon.setAlignVerticalCenter()
		_exchangeSelectedId = selectedItemId
	_changeRewardPopup.hide_popup()
	_data.setCurrencyId(optionWidget.getItemId())
	_manager.requestChangeCurrency(optionWidget.getItemId())

# ──────────────────────── Event15Utils (the payment tokens; guarded until ported) ────────────────────────

## Event15Utils.getListTokenEvent(price, channel) (the channel gives the "Offer 1st" / "Nap Lien Tuc" tokens):
## Event15Utils when ported, else Event15Popup.getListTokenEvent (price only)
static func getListTokenEvent(price: float, channel: int) -> Array:
	var utils = NotifyUtil.globalClass("Event15Utils")
	if utils:
		for m in utils.get_script_method_list():
			if m["name"] == "getListTokenEvent":
				return utils.call(&"getListTokenEvent", price, channel) if m["args"].size() >= 2 \
					else utils.call(&"getListTokenEvent", price)
	return Event15Popup.getListTokenEvent(price)


static func _event15UtilsConst(constName: String):
	var utils = NotifyUtil.globalClass("Event15Utils")
	return utils.get_script_constant_map().get(constName) if utils else null


## GOLD / GEM / MEMBER_SHIP_TOKEN / -1 and the gift bundle markers (OFFER_1ST / EVENT25_MILESTONE): no token rate
static func getIgnoreNerfTokenIds() -> Array:
	var ids := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN, -1]
	var markers = _event15UtilsConst("GIFT_BUNDLE_MARKER_ID")
	if markers is Dictionary:
		for k in ["OFFER_1ST", "EVENT25_MILESTONE"]:
			if markers.has(k):
				ids.append(int(markers[k]))
	return ids


static func isGiftBundleMarker(itemId: int) -> bool:
	var utils = NotifyUtil.globalClass("Event15Utils")
	if utils and utils.get_script_method_list().any(func(m): return m["name"] == "isGiftBundleMarker"):
		return bool(utils.call(&"isGiftBundleMarker", itemId))
	return false


static func giftBundleIconInnerScale() -> float:
	var v = _event15UtilsConst("GIFT_BUNDLE_ICON_INNER_SCALE")
	return float(v) if v != null else 1.0


static func attachBundleOverlayIcon(item: Node, token) -> void:
	var utils = NotifyUtil.globalClass("Event15Utils")
	if utils and utils.get_script_method_list().any(func(m): return m["name"] == "attachBundleOverlayIcon"):
		utils.call(&"attachBundleOverlayIcon", item, token)


## the gifts hint frame fits the items (dx 100 for 2 items, else 65)
func _relayoutBonusItem(items: Array) -> void:
	var tokenCnt := items.size()
	var dx := 100.0 if tokenCnt <= 2 else 65.0
	var width := dx * tokenCnt + 50
	var cx := EventUiUtils.getPos(_layoutGiftsHint).x
	var oldPivotRatio := _layoutGiftsHint.pivot_offset.x / _layoutGiftsHint.size.x if _layoutGiftsHint.size.x else 0.5
	ProphecyWidgets.setWidth(_layoutGiftsHint, width)
	_layoutGiftsHint.pivot_offset.x = width * oldPivotRatio
	EventUiUtils.setX(_layoutGiftsHint, cx)
	ProphecyWidgets.setWidth(_imgGiftsHintBg, width)
	# anchor 0.5 (JS): the bg stretched with _layoutGiftsHint above and kept the layout's pivot (128), setWidth then
	# kept that pivot ratio, so x = width / 2 put the panel off the centre of the items (PIS-2587)
	_imgGiftsHintBg.pivot_offset.x = width * 0.5
	_imgGiftsHintBg.set_meta(&"_anchorRatioX", 0.5)
	EventUiUtils.setX(_imgGiftsHintBg, width / 2)
	EventUiUtils.layoutHorizontal(items, Vector2(width * 0.5, _layoutGiftsHint.size.y * 0.65), dx)


func playBgm() -> void:
	Sound.playMusic(ProphecyThemeUtils.getBgmFile(), true)


# ──────────────────────── ProfileRenderer ────────────────────────

func _myInfo(key: String) -> float:
	return float(LobbyModule.getInstance().getMyUserInfo().get(key, 0))


func syncCurrency() -> void:
	syncGold()
	syncGem()
	setMedal(_myInfo("medal"))


func syncGold() -> void:
	setGold(_myInfo("gold"))


func syncGem() -> void:
	setGem(_myInfo("ticket"))


func setGold(v: float) -> void:
	_gold = v
	_txtAmountGold.text = MeowUtils.formatNumber(v, 9, true)
	TextUtils.fitTextWidth(_txtAmountGold, 110)


func setGem(v: float) -> void:
	_diamond = v
	_txtAmountDiamond.text = MeowUtils.formatNumber(v, 9, true)


func setMedal(v: float) -> void:
	_shell = v
	_txtAmountShell.text = MeowUtils.formatNumber(v, 9, true)
