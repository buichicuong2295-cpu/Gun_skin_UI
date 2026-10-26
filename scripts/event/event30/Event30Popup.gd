## Event30Popup — ported from src/game/event/event30/view/Event30Popup.js (layout Ccs.Event30Popup)
## (+ Event30NPCBehavior, ItemHintDelegate, PopupBehavior mixins)
## Cooking event: pick a mode (token cost), play once / quick play; the plates open, matching dishes complete
## exchange gifts, sub tokens fill the grand prize bar, rewards are shown on Event30RewardLayer.
## TODO: RewardOpeningQueueManager / CardCollectionManager open-chest queue gates (not ported, no-ops),
## Event30QuickPlayEffect (undefined in client_master), shop / inventory buttons (ShopModule, LobbyModule.showInventoryUI).
class_name Event30Popup
extends PopupBehavior

var _isAnim := false
var _exp: float = 0
var _cookSoundEffectId := 0
var _activeName := "active"
var _ticking := false
var _tickAcc := 0.0
var _hintDelegate: ItemHintDelegate = null
var _tip: GuiCallOut = null

var _map: Event30MapContainer
var _milestoneContainer: Event30MilestoneContainer
var _nodeMode: Event30NodeMode
var _grandPrize: Event30GrandPrize
var _spineNPC: EventSpine
var _holderNPC: Control
var _layout: Control
var _layoutUI: Control
var _layoutFeature: Control
var _highLightLayer: Control
var _imgTokenBg: Control
var _imgToken: Control
var _imgQuickPlay: Control
var _imgNormalPlay: Control
var _btnRanking: Control
var _btnExit: BaseButton
var _btnHelp: BaseButton
var _btnPlusToken: BaseButton
var _btnInventory: BaseButton
var _txtTime: Label
var _txtTokenAmount: Label
var _txtRankIndex: Label
var _imgRankStatus: Control
var _imgReddotRanking: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event30Popup)
	_bind()
	_init_()
	_localize()


func _bind() -> void:
	# the mode picker (_nodeMode) has a _layout too, collected later: ui("_layout") gave the picker's clip panel,
	# made touchable below, so it swallowed the taps on the "Nấu thường" cost (PIS-2590)
	_layout = _rootNode.get_node("_layout")
	_layoutUI = ui("_layoutUI")
	_layoutFeature = ui("_layoutFeature")
	_highLightLayer = ui("_highLightLayer")
	_imgTokenBg = ui("_imgTokenBg")
	_imgToken = ui("_imgToken")
	_imgQuickPlay = ui("_imgQuickPlay")
	_imgNormalPlay = ui("_imgNormalPlay")
	_btnRanking = ui("_btnRanking")
	_btnExit = ui("_btnExit")
	_btnHelp = ui("_btnHelp")
	_btnPlusToken = ui("_btnPlusToken")
	_btnInventory = ui("_btnInventory")
	_txtTime = ui("_txtTime")
	_txtTokenAmount = ui("_txtTokenAmount")
	_txtRankIndex = ui("_txtRankIndex")
	_imgRankStatus = ui("_imgRankStatus")
	_imgReddotRanking = ui("_imgReddotRanking")
	_map = Event30MapContainer.adoptFrom(ui("_map"))
	_milestoneContainer = Event30MilestoneContainer.adoptFrom(ui("_milestoneContainer"))
	_nodeMode = Event30NodeMode.adoptFrom(ui("_nodeMode"))
	_grandPrize = Event30GrandPrize.adoptFrom(ui("_grandPrize"))
	_holderNPC = ui("_spineNPC")
	_spineNPC = EventSpine.attach(_holderNPC, Res.spine_event30_npc, "idle", true)
	# Event30NPCBehavior.ctor
	_spineNPC.setCompleteListener(_onCompleteAnimationCallback)


func _localize() -> void:
	var bgr: Control = ui("_imgBgr")
	var win := GameUtils.getWinSize(self)
	var s: float = max(win.x / bgr.size.x, win.y / bgr.size.y)  # Utility.adjustExpansionBackground
	if s > 1:
		bgr.pivot_offset = bgr.size * 0.5
		bgr.scale = Vector2(s, s)
	TextUtils.fitTextWidth(ui("_txtNormalPlay"), 250)
	TextUtils.fitTextWidth(ui("_txtTitle"), (ui("_imgTitleBar") as Control).size.x * 0.9)


func _init_() -> void:
	_initMap()
	_initCallout()
	_initEvents()
	_hintDelegate = ItemHintDelegate.new(_getHintParent())


## z orders of the layout children (siblings re-sorted, see EventUiUtils.setLocalZOrder)
func _initMap() -> void:
	_setZ(_imgTokenBg, 5)
	_setZ(_imgNormalPlay, 5)
	_setZ(_imgQuickPlay, 5)
	_setZ(_layoutUI, 2)
	_setZ(_layoutFeature, 1)
	_setZ(ui("_imgWall"), 3)
	_layout.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_layout, true, true)


static func _setZ(n: Node, z: int) -> void:
	if n:
		EventUiUtils.setLocalZOrder(n, z)


func _initCallout() -> void:
	_tip = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	_tip.setFontSize(20)
	_tip.setFrameOpacity(220)
	_tip.visible = false
	_layout.add_child(_tip)
	_setZ(_tip, 10)


func _input(event: InputEvent) -> void:
	# EventUtils.onTouched(_tip, false, hideTip): any touch hides a shown tip
	if _tip and _tip.visible and event is InputEventMouseButton and event.pressed:
		hideTip()


func _initEvents() -> void:
	GameUtils.initPressableWidget(_imgQuickPlay, _onBtnQuickPlayClicked)
	GameUtils.initPressableWidget(_imgNormalPlay, _onBtnNormalPlayClicked)
	GameUtils.initPressableWidget(_btnRanking, _onBtnRankingClicked)
	_grandPrize.setOnClickGiftCallback(onClickGrandPrize)
	EventBus.addListenerToNode(self, CustomEvent.EARN_TOKEN_EVENT_LAYER, onEarnToken)


func onTouchEndEvent(sender: Control) -> void:
	match sender:
		_btnExit:
			_onBtnCloseClicked()
		_btnHelp:
			_onBtnHelpClicked()
		_btnPlusToken:
			_onBtnBuyTokenClicked()
		_btnInventory:
			_onBtnInventoryClicked()


func onClickGrandPrize(node: Control, itemId: int) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, 20)


func _onBtnCloseClicked() -> void:
	if _grandPrize:
		_grandPrize.visible = false
	super()


func _onBtnInventoryClicked() -> void:
	if LobbyModule.getInstance().has_method("showInventoryUI"):
		LobbyModule.getInstance().call("showInventoryUI")


func _onBtnBuyTokenClicked() -> void:
	ShopModule.getInstance().openShop()


func _onBtnQuickPlayClicked() -> void:
	var modeId := _nodeMode.getCurrentModeId() if _nodeMode else 0
	Event30Manager.getInstance().checkAndSendTurnRequest(modeId, -1)


func _onBtnNormalPlayClicked() -> void:
	var modeId := _nodeMode.getCurrentModeId() if _nodeMode else 0
	Event30Manager.getInstance().checkAndSendTurnRequest(modeId, 1)


func _onBtnHelpClicked() -> void:
	var tutorialPopup = get_node_or_null("tutorialPopup")
	if not tutorialPopup:
		tutorialPopup = Event30TutorialPopup.new()
		tutorialPopup.name = "tutorialPopup"
		add_child(tutorialPopup)
		_setZ(tutorialPopup, 11)
	tutorialPopup.show_popup()


func _onBtnRankingClicked() -> void:
	if Event30Manager.getInstance().getData().hasRanking():
		showRankingPopup()
	else:
		# getPositionByPercent(_btnRanking, 0.3, 0.3) + _btnRanking position (Cocos, parent space)
		var p := EventUiUtils.getPos(_btnRanking) + Vector2(_btnRanking.size.x * 0.3, _btnRanking.size.y * 0.3)
		showTip(GameUtils.toLocal(_layout, GameUtils.toWorld(_btnRanking.get_parent(), p)),
			Localization.text("txt_e30_noti_ranking_none"), 5)


func _syncData() -> void:
	var data := Event30Manager.getInstance().getData()
	_syncMap(data.getMap())
	_syncEXP(data.getEXP())
	_syncToken(data.getToken())
	_syncCost(data.getCurrentCost())
	_syncGrandPrize(data.getGrandPrize())
	_syncExchangeGifts(data.getCurrentModeData())
	updateReddots()
	updateRankStatus()


func _syncExchangeGifts(modeData) -> void:
	if _milestoneContainer:
		_milestoneContainer.setInfo(modeData)


func _syncGrandPrize(grandPrize: EventGrandPrizeData) -> void:
	if _grandPrize and grandPrize:
		_grandPrize.setInfo(grandPrize)


func _syncMap(mapData) -> void:
	if _map:
		_map.setInfo(mapData)


func _syncCost(cost: float) -> void:
	setCost(cost)


func _syncToken(token: float) -> void:
	setToken(token)


func _syncEXP(exp: float) -> void:
	var data := Event30Manager.getInstance().getData()
	if data.isRanking():
		_txtTime.visible = false
		return
	_exp = exp
	if exp >= 0:
		updateRemainTime(0)
		_ticking = true


func _process(dt: float) -> void:
	if not _ticking:
		return
	_tickAcc += dt
	if _tickAcc >= 0.5:
		_tickAcc = 0
		updateRemainTime(0.5)


func updateRemainTime(_dt: float) -> void:
	if _exp < 0:
		_ticking = false
		return
	var remainTime := _exp - TimeUtil.now()
	if remainTime <= 0:
		_ticking = false
		hide_popup()
	else:
		_setRemainTime(remainTime)


func _setRemainTime(seconds: float) -> void:
	_txtTime.text = TimeUtil.formatCountdownTime(seconds)
	TextUtils.fitTextWidth(_txtTime, 111)


func setToken(token: float) -> void:
	_txtTokenAmount.text = MeowUtils.formatNumber(token, 9, true)
	TextUtils.fitTextWidth(_txtTokenAmount, 80)


func spentToken(amount: float) -> void:
	if amount <= 0:
		return
	var pos := GameUtils.toNodeSpace(self, GameUtils.getWorldPosition(_imgTokenBg))
	var text: TextWithIcon = InteractAni.createEffectReceivedGold(self, -amount, pos, 0, Callable(), 1)
	if text:
		text.setIconScale(0.5)
		text.setColor(Color.RED)  # setTextColor
		text.enableOutline(Color.BLACK, 1)
		# setIcon("event30_token.png")
		text._icon.texture = ResMgr.getTexture("event30_token.png")
		if text._icon.texture:
			text._icon.size = text._icon.texture.get_size()
			text._icon.pivot_offset = text._icon.size * 0.5
		text._alignCenterText()


func setCost(_cost: float) -> void:
	pass


func changeMode(modeId: int) -> void:
	var mode := Event30Manager.getInstance().getData().getMode(modeId)
	if mode:
		_syncCost(mode.getCost())
		_syncExchangeGifts(mode)


## rewards: ItemGiftData[], listTokens: ListTokenResult[], exchangeResults: ExchangeGiftResult[]
func onTurnResult(rewards: Array, listTokens: Array, exchangeResults: Array, subTokenAmount: float, isQuickPlay: bool) -> void:
	_isAnim = true
	var callback := func():
		var finish := func():
			resetMap()
			_releaseRewardOpeningQueueGate()
		if _canEarnGrandPrize(subTokenAmount):
			_grandPrize.earnScore(subTokenAmount, finish)
		else:
			finish.call()
	var callbackQuickPlay := func():
		var data := Event30Manager.getInstance().getData()
		var milestoneGift := data.getMilestoneEarnGift(subTokenAmount)
		var gifts := rewards + milestoneGift
		gifts = EventRewardUtils.convertEventGiftDataToRewardItemData(gifts)
		var popup = Event30RewardLayer.showLayer(EventRewardUtils.collapseGifts(gifts), self, func():
			resetMap()
			updateGrandPrizeProgress()
			_releaseRewardOpeningQueueGate(), false)
		if not popup:
			_releaseRewardOpeningQueueGate()
		data.addMilestoneScore(subTokenAmount)
	var waitingTime := 2 + listTokens.size() * Event30MapContainer.TIME_ACTION
	openAndHighLightTokens(listTokens, exchangeResults)
	var t := create_tween()
	t.tween_interval(waitingTime)
	t.tween_callback(func():
		if rewards.size() > 0:
			var popup = claimGifts(rewards, callbackQuickPlay if isQuickPlay else callback, true)
			if popup and popup.has_method("setHistory"):
				popup.setHistory(exchangeResults)
			if not popup:
				_releaseRewardOpeningQueueGate()
		else:
			resetMap()
			Event30Manager.getInstance().showPopupDontHaveAnyGifts())
	if isQuickPlay:
		quickPlayAnimation()
	else:
		normalPlayAnimation()


func _canEarnGrandPrize(subTokenAmount: float) -> bool:
	return _grandPrize != null and subTokenAmount > 0 and _grandPrize._grandPrizeData != null \
		and _grandPrize._grandPrizeData.getNextMilestone() != null


## RewardOpeningQueueManager / CardCollectionManager are not ported: the gate is a no-op
func _releaseRewardOpeningQueueGate() -> void:
	pass


func resetMap() -> void:
	unlockUIs()
	unHighlight()
	if _map:
		_map.reset()


func updateGrandPrizeProgress() -> void:
	if _grandPrize:
		_grandPrize.updateProgress()


func openAndHighLightTokens(listTokens: Array, exchangeResults: Array) -> void:
	var delayTime := (listTokens.size() - 0.5) * Event30MapContainer.TIME_ACTION + 0.2
	if _map:
		_map.open(listTokens)
	if _milestoneContainer:
		_milestoneContainer.highLight(exchangeResults, delayTime)
	var t := create_tween()
	t.tween_interval(0.2)
	t.tween_callback(func(): highLight([_map, _holderNPC]))
	t.tween_interval(delayTime)
	t.tween_callback(func():
		_isAnim = false
		highLight([_milestoneContainer]))
	t.tween_interval(3)
	t.tween_callback(unHighlight)


func getNodeClaimGift(itemId: int) -> Control:
	match itemId:
		ItemConstants.ITEM_ID.EVENT_30_SUB_TOKEN:
			return _grandPrize.getNodeClaimToken()
		ItemConstants.ITEM_ID.EVENT_30_TOKEN:
			return _imgToken
	return _btnInventory


## gifts: EventGiftData[] / ItemGiftData[]
func claimGifts(gifts: Array, callback: Callable, isSpecial: bool = false):
	var items := EventRewardUtils.convertEventGiftDataToRewardItemData(gifts)
	return Event30RewardLayer.showLayer(EventRewardUtils.collapseGifts(items), self, callback, isSpecial)


## z order 2 for the highlighted nodes, the dark layer at 1, the others 0
func highLight(nodes: Array) -> void:
	for node in [_grandPrize, _map, _milestoneContainer, _holderNPC]:
		_setZ(node, 0)
	for node in nodes:
		_setZ(node, 2)
	_highLightLayer.visible = true
	_setZ(_highLightLayer, 1)
	_highLightLayer.modulate.a = 0
	_highLightLayer.create_tween().tween_property(_highLightLayer, "modulate:a", 1.0, 0.2)


func unHighlight() -> void:
	_highLightLayer.visible = false
	for node in [_grandPrize, _map, _milestoneContainer, _holderNPC]:
		_setZ(node, 0)
	_highLightLayer.modulate.a = 1
	_highLightLayer.create_tween().tween_property(_highLightLayer, "modulate:a", 0.0, 0.2)


func lockUIs() -> void:
	_nodeMode.enableChangeMode(false)
	_imgQuickPlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgNormalPlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func unlockUIs() -> void:
	_nodeMode.enableChangeMode(true)
	_imgQuickPlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgNormalPlay.mouse_filter = Control.MOUSE_FILTER_STOP


func updateReddots() -> void:
	_imgReddotRanking.visible = Event30Manager.getInstance().getData().hasRankingReward()


func updateRankStatus() -> void:
	var data := Event30Manager.getInstance().getData()
	var myRankIndex := data.getMyRankIndex()
	var icon := data.getIconRankStatus()
	_txtRankIndex.text = str(myRankIndex)
	_txtRankIndex.visible = myRankIndex > 0
	_imgRankStatus.visible = icon != ""
	if icon != "":
		Utility.reloadImageTexture(_imgRankStatus, icon)


## onEnter
func _ready() -> void:
	super()
	_syncData()
	Event30Manager.getInstance().setPopup(self)
	Sound.playMusic(SoundEffects.soundMusic_event30, true)
	_checkAndShowPopupRanking.call_deferred()  # onEnterTransitionDidFinish


## onExit
func _exit_tree() -> void:
	_releaseRewardOpeningQueueGate()
	if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
		LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
	var mgr := Event30Manager.getInstance()
	if mgr.getPopup() == self:
		mgr.setPopup(null)
	mgr.refreshReddot()
	mgr.getNetwork().sendChangeModeRequest(_nodeMode.getCurrentModeId() if _nodeMode else mgr.getData().getCurrentMode())
	Sound.playLastMusic()
	if _cookSoundEffectId > 0:
		Sound.stopEffect(_cookSoundEffectId)
		_cookSoundEffectId = 0


func _checkAndShowPopupRanking() -> void:
	var data := Event30Manager.getInstance().getData()
	if data.isRanking() and data.hasRanking():
		showRankingPopup()


func showRankingPopup() -> void:
	Event30Manager.getInstance().showRankingPopup()
	Event30Manager.getInstance().getNetwork().sendRankingInfoRequest()


## position: Godot coords in _layout
func showTip(p: Vector2, tip: String = "", autoHideTime: float = -1) -> void:
	_tip.setString(tip)
	_tip.position = p
	_tip.setType(GuiCallOut.TYPE_TOP_RIGHT)
	_tip.show_callout(autoHideTime)


func _getHintParent() -> Node:
	return _layoutUI


func hideTip() -> void:
	_tip.hide_callout()


func showMilestonesPopup() -> void:
	if has_node("milestone_popup"):
		return
	var layer := Event30MilestonePopup.new()
	layer.name = "milestone_popup"
	add_child(layer)
	_setZ(layer, 100)
	layer.show_popup()


func getMilestonesPopup() -> Node:
	return get_node_or_null("milestone_popup")


func setBarrelVisible(b: bool) -> void:
	_imgNormalPlay.visible = b
	_imgQuickPlay.visible = b
	_btnExit.visible = b
	_btnRanking.visible = b
	_imgTokenBg.visible = b


func onEarnToken(_d = null) -> void:
	setToken(Event30Manager.getInstance().getData().getToken())


func getMilestoneByGiftId(milestoneId: int) -> Event30Milestone:
	return _milestoneContainer.getMilestone(milestoneId)


# ──────────────────────── Event30NPCBehavior ────────────────────────

func _onCompleteAnimationCallback(animationName: String) -> void:
	match animationName:
		"idle":
			_spineNPC.setAnimation(0, "idle2" if randi_range(0, 6) == 1 else "idle", false)
		"idle2":
			_spineNPC.setAnimation(0, "idle", false)
		"active":  # normal play
			_spineNPC.setAnimation(0, "active" if _isAnim else "active_to_idle", false)
		"active2":  # quick play
			_spineNPC.setAnimation(0, "active2" if _isAnim else "active_to_idle", false)
		"idle_to_active":
			_spineNPC.setAnimation(0, _activeName, false)
		"active_to_idle":
			_spineNPC.setAnimation(0, "idle", false)
			if _cookSoundEffectId > 0:
				Sound.stopEffect(_cookSoundEffectId)
				_cookSoundEffectId = 0


func quickPlayAnimation() -> void:
	_activeName = "active2"
	_spineNPC.setAnimation(0, "idle_to_active", false)
	_cookSoundEffectId = Sound.playSoundEffect(SoundEffects.event30_cooking, true)


func normalPlayAnimation() -> void:
	_activeName = "active"
	_spineNPC.setAnimation(0, "idle_to_active", false)
	_cookSoundEffectId = Sound.playSoundEffect(SoundEffects.event30_cooking, true)
