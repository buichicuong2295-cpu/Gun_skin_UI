## Event22Popup — ported from src/game/event/event22/view/Event22Popup.js (layout Res.ccs_event_event22_Popup)
## (+ ItemHintDelegate): "break the boxes" event. Pick a mode, play once / quick play, boxes blow up, matching
## tokens complete exchange gifts, sub tokens fill the vertical grand prize bar. The ranking slides in from the left
## inside _layoutAnim (2.5 screens wide).
## TODO: Event14LoadingLayer (created hidden and never played in JS), shop / inventory buttons (GĐ3).
class_name Event22Popup
extends PopupBehavior

var _exp: float = 0
var _ticking := false
var _tickAcc := 0.0
var _hintDelegate: ItemHintDelegate = null
var _tip: GuiCallOut = null
var _rankingPopup: Node = null

var _map: Event22Map
var _nodeMode: Event22NodeMode
var _grandPrize: Event22GrandPrize
var _milestoneContainer: Event22MilestoneContainer
var _imgPopup: Control
var _layoutUI: Control
var _layoutAnim: Control
var _layoutFeature: Control
var _layoutRankingPopup: Control
var _imgCellBoard: Control
var _imgRewardBoad: Control
var _imgNormalPlay: Control
var _imgQuickPlay: Control
var _btnNormalPlay: BaseButton
var _btnQuickPlay: BaseButton
var _imgTokenBg: Control
var _imgToken: Control
var _btnPlusToken: BaseButton
var _txtTokenAmount: Label
var _btnRanking: Control
var _imgReddotRanking: Control
var _txtRankIndex: Label
var _imgRankStatus: Control
var _highLightLayer: Control
var _btnHelp: BaseButton
var _btnExit: BaseButton
var _btnInventory: BaseButton
var _txtTime: Label


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.ccs_event_event22_Popup)
	_initCCS()
	_initBgr()
	_localize()
	_hintDelegate = ItemHintDelegate.new(_layoutUI)


func ovr_rootNode() -> Control:
	return _rootNode


func _initCCS() -> void:
	_imgPopup = ui("_imgPopup")
	_layoutUI = ui("_layoutUI")
	_layoutAnim = ui("_layoutAnim")
	_layoutFeature = ui("_layoutFeature")
	_layoutRankingPopup = ui("_layoutRankingPopup")
	_imgCellBoard = ui("_imgCellBoard")
	_imgRewardBoad = ui("_imgRewardBoad")
	_imgNormalPlay = ui("_imgNormalPlay")
	_imgQuickPlay = ui("_imgQuickPlay")
	_btnNormalPlay = ui("_btnNormalPlay")
	_btnQuickPlay = ui("_btnQuickPlay")
	_imgTokenBg = ui("_imgTokenBg")
	_imgToken = ui("_imgToken")
	_btnPlusToken = ui("_btnPlusToken")
	_txtTokenAmount = ui("_txtTokenAmount")
	_btnRanking = ui("_btnRanking")
	_imgReddotRanking = ui("_imgReddotRanking")
	_txtRankIndex = ui("_txtRankIndex")
	_imgRankStatus = ui("_imgRankStatus")
	_highLightLayer = ui("_highLightLayer")
	_btnHelp = ui("_btnHelp")
	_btnExit = ui("_btnExit")
	_btnInventory = ui("_btnInventory")
	_txtTime = ui("_txtTime")
	EventUiUtils.setLocalZOrder(_imgTokenBg, 5)
	EventUiUtils.setLocalZOrder(_imgNormalPlay, 3)
	EventUiUtils.setLocalZOrder(_layoutUI, 2)
	EventUiUtils.setLocalZOrder(_layoutFeature, 1)
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup)
	GameUtils.initPressableWidget(_btnRanking, _onBtnRankingClicked)


func _localize() -> void:
	Utility.reloadImageTexture(ui("_txtQuickPlay"), "txt_event22_quick_play.png")
	Utility.reloadImageTexture(ui("_txtNormalPlay"), "txt_event22_normal_play.png")
	(_imgPopup as TextureRect).texture = ResMgr.getTexture(Res.event22_bgr)  # LOCAL_TEXTURE, scaleBgrToFull: fills
	(ui("_txtTitle") as Label).text = Localization.text("TXT_EVENT22")


## the code-built parts are placed against layout sizes, only known in the tree
func _ready() -> void:
	super()
	_initMap()
	_initNodeMode()
	_initGrandPrize()
	_initMilestoneContainer()
	_initCallout()
	_syncData()
	Event22Module.getInstance().setPopup(self)
	Sound.playMusic(SoundEffects.soundMusic_event22, true)
	_checkAndShowPopupRanking.call_deferred()


func _exit_tree() -> void:
	if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
		LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
	var module := Event22Module.getInstance()
	if module.getPopup() == self:
		module.setPopup(null)
	module.refreshReddot()
	Event22NetworkHandler.getInstance().sendEvent22ChangeModeRequest(
		_nodeMode.getCurrentModeId() if _nodeMode else Event22Data.getInstance().getCurrentMode())
	Sound.playLastMusic()  # LobbyScene.instance.playMusic()


func _initGrandPrize() -> void:
	_grandPrize = Event22GrandPrize.create()
	_grandPrize.setOnClickGiftCallback(onClickGrandPrize)
	_layoutFeature.add_child(_grandPrize)
	EventUiUtils.setPos(_grandPrize, Vector2(_imgPopup.size.x * 0.13, size.y * 0.38))


func onClickGrandPrize(node: Control, itemId: int) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, 20)


func _initMilestoneContainer() -> void:
	_milestoneContainer = Event22MilestoneContainer.create()
	_imgRewardBoad.add_child(_milestoneContainer)
	EventUiUtils.setPos(_milestoneContainer, _imgRewardBoad.size * 0.5)


func _initMap() -> void:
	_map = Event22Map.create()
	_imgCellBoard.add_child(_map)
	EventUiUtils.setPos(_map, _imgCellBoard.size * 0.5)


func _initNodeMode() -> void:
	_nodeMode = Event22NodeMode.create()
	_imgNormalPlay.add_child(_nodeMode)
	EventUiUtils.setPos(_nodeMode, Vector2(_imgNormalPlay.size.x * 0.5, _imgNormalPlay.size.y * 0.2))


func _initCallout() -> void:
	_tip = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	_tip.setFontSize(20)
	_tip.setFrameOpacity(220)
	_tip.visible = false
	_imgPopup.add_child(_tip)
	EventUiUtils.setLocalZOrder(_tip, 10)


func _input(event: InputEvent) -> void:
	if _tip and _tip.visible and event is InputEventMouseButton and event.pressed:
		hideTip()


func onTouchEndEvent(sender: Control) -> void:
	match sender:
		_btnExit:
			_onBtnCloseClicked()
		_btnHelp:
			_onBtnHelpClicked()
		_btnPlusToken:
			PopupManager.showPopupUnavailable()  # TODO(GĐ3): ShopModule.openShop()
		_btnQuickPlay:
			_onBtnQuickPlayClicked()
		_btnNormalPlay:
			_onBtnNormalPlayClicked()
		_btnInventory:
			if LobbyModule.getInstance().has_method("showInventoryUI"):
				LobbyModule.getInstance().call("showInventoryUI")


func _onBtnCloseClicked() -> void:
	if _grandPrize:
		_grandPrize.visible = false
	super()


func _onBtnQuickPlayClicked() -> void:
	Event22Module.getInstance().checkAndSendTurnRequest(_nodeMode.getCurrentModeId() if _nodeMode else 0, -1)


func _onBtnNormalPlayClicked() -> void:
	Event22Module.getInstance().checkAndSendTurnRequest(_nodeMode.getCurrentModeId() if _nodeMode else 0, 1)


func _onBtnHelpClicked() -> void:
	var tutorialPopup = get_node_or_null("tutorialPopup")
	if not tutorialPopup:
		tutorialPopup = Event22TutorialPopup.new()
		tutorialPopup.name = "tutorialPopup"
		add_child(tutorialPopup)
		EventUiUtils.setLocalZOrder(tutorialPopup, 11)
	tutorialPopup.show_popup()


func _onBtnRankingClicked() -> void:
	if Event22Data.getInstance().hasRanking():
		showRankingPopup()
	else:
		var p := EventUiUtils.getPos(_btnRanking) + Vector2(_btnRanking.size.x * 0.3, _btnRanking.size.y * 0.3)
		showTip(GameUtils.toLocal(_imgPopup, GameUtils.toWorld(_btnRanking.get_parent(), p)),
			Localization.text("txt_e22_noti_ranking_none"), 5)


func _syncData() -> void:
	var data := Event22Data.getInstance()
	if _map:
		_map.setInfo(data.getMap())
	_syncEXP(data.getEXP())
	setToken(data.getToken())
	if _grandPrize and data.getGrandPrize():
		_grandPrize.setInfo(data.getGrandPrize())
	if _milestoneContainer:
		_milestoneContainer.setInfo(data.getCurrentModeData())
	updateReddots()
	updateRankStatus()


func _syncEXP(exp: float) -> void:
	if Event22Data.getInstance().isRanking():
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
		_txtTime.text = TimeUtil.formatCountdownTime(remainTime)
		TextUtils.fitTextWidth(_txtTime, 111)


func setToken(token: float) -> void:
	_txtTokenAmount.text = MeowUtils.formatNumber(token, 9, true)
	TextUtils.fitTextWidth(_txtTokenAmount, 150)


func spentToken(amount: float) -> void:
	if amount <= 0:
		return
	var pos := GameUtils.toNodeSpace(self, GameUtils.getWorldPosition(_imgTokenBg))
	var text: TextWithIcon = InteractAni.createEffectReceivedGold(self, -amount, pos, 0, Callable(), 1)
	if text:
		text.setIconScale(0.5)
		text.setColor(Color.RED)
		text.enableOutline(Color.BLACK, 1)
		text._icon.texture = ResMgr.getTexture("e22_token.png")  # setIcon
		if text._icon.texture:
			text._icon.size = text._icon.texture.get_size()
			text._icon.pivot_offset = text._icon.size * 0.5
		text._alignCenterText()


func setCost(_cost: float) -> void:
	pass


func changeMode(modeId: int) -> void:
	var mode := Event22Data.getInstance().getMode(modeId)
	if mode and _milestoneContainer:
		_milestoneContainer.setInfo(mode)


## rewards: EventGiftData[], listTokens: int[][], exchangeResults: ExchangeResult[]
func onTurnResult(rewards: Array, listTokens: Array, exchangeResults: Array, subTokenAmount: float) -> void:
	var hasRewards := exchangeResults.size() > 0
	var callback := func():
		if _grandPrize and subTokenAmount > 0:
			_grandPrize.earnScore(subTokenAmount, resetMap)
		else:
			resetMap()
	var waitingTime := (5.0 if hasRewards else 2.0) + (listTokens.size() - 1) * Event22Map.TIME_ACTION
	openAndHighLightTokens(listTokens, exchangeResults)
	var t := create_tween()
	t.tween_interval(waitingTime)
	t.tween_callback(func():
		if rewards.size() > 0:
			var popup = claimGifts(rewards, callback, true)
			if popup and popup.has_method("setHistory"):
				popup.setHistory(exchangeResults)
		else:
			resetMap()
			Event22Module.getInstance().showPopupDontHaveAnyGifts())


func resetMap() -> void:
	unlockUIs()
	unHighlight()
	if _map:
		_map.reset()


func updateGrandPrizeProgress() -> void:
	if _grandPrize:
		_grandPrize.updateProgress()


func openAndHighLightTokens(listTokens: Array, exchangeResults: Array) -> void:
	var delayTime := (listTokens.size() - 1) * Event22Map.TIME_ACTION + 1.5
	if _map:
		_map.open(listTokens)
	if _milestoneContainer:
		_milestoneContainer.highLight(exchangeResults, delayTime)
	highLight([_imgCellBoard])
	var t := create_tween()
	t.tween_interval(delayTime)
	t.tween_callback(func(): highLight([_imgRewardBoad, _imgCellBoard]))
	t.tween_interval(3)
	t.tween_callback(unHighlight)


func getNodeClaimGift(itemId: int) -> Control:
	match itemId:
		ItemConstants.ITEM_ID.EVENT_22_SUB_TOKEN:
			return _grandPrize.getNodeClaimToken()
		ItemConstants.ITEM_ID.EVENT_22_TOKEN:
			return _imgToken
	return _btnInventory


func claimGifts(gifts: Array, callback: Callable, isSpecial: bool = false):
	var items := EventRewardUtils.convertEventGiftDataToRewardItemData(gifts)
	return Event22RewardLayer.showLayer(EventRewardUtils.collapseGifts(items), self, callback, isSpecial)


func highLight(nodes: Array) -> void:
	for node in [_grandPrize, _imgCellBoard, _imgRewardBoad]:
		if node:
			EventUiUtils.setLocalZOrder(node, 0)
	for node in nodes:
		if node:
			EventUiUtils.setLocalZOrder(node, 2)
	_highLightLayer.visible = true
	EventUiUtils.setLocalZOrder(_highLightLayer, 1)


func unHighlight() -> void:
	_highLightLayer.visible = false
	for node in [_imgCellBoard, _imgRewardBoad, _grandPrize]:
		if node:
			EventUiUtils.setLocalZOrder(node, 0)
	if _grandPrize:
		EventUiUtils.setLocalZOrder(_grandPrize, 1)
	EventUiUtils.setLocalZOrder(_imgTokenBg, 1)


func lockUIs() -> void:
	_btnExit.disabled = true
	_btnQuickPlay.disabled = true
	_btnNormalPlay.disabled = true
	_nodeMode.enableChangeMode(false)


func unlockUIs() -> void:
	_btnExit.disabled = false
	_btnQuickPlay.disabled = false
	_btnNormalPlay.disabled = false
	_nodeMode.enableChangeMode(true)


func updateReddots() -> void:
	_imgReddotRanking.visible = Event22Data.getInstance().hasReward()


func updateRankStatus() -> void:
	var data := Event22Data.getInstance()
	var myRankIndex := data.getMyRankIndex()
	var icon := data.getIconRankStatus()
	_txtRankIndex.text = str(myRankIndex)
	_txtRankIndex.visible = myRankIndex > 0
	_imgRankStatus.visible = icon != ""
	if icon != "":
		Utility.reloadImageTexture(_imgRankStatus, icon)


func _checkAndShowPopupRanking() -> void:
	var data := Event22Data.getInstance()
	if data.isRanking() and data.hasRanking():
		_initRankingPopup()
		_rankingPopup.visible = true
		_setLayoutAnimX(GameUtils.getWinSize(self).x * 2.5)


func _initRankingPopup() -> void:
	if not _rankingPopup:
		_rankingPopup = Event22Module.getInstance().showRankingPopup()
		_rankingPopup.visible = false


## _layoutAnim.x (Cocos, anchor = pivot)
func _layoutAnimPosFor(cocosX: float) -> float:
	return cocosX - _layoutAnim.pivot_offset.x


func _setLayoutAnimX(cocosX: float) -> void:
	_layoutAnim.position.x = _layoutAnimPosFor(cocosX)


func _slideLayoutAnim(cocosX: float, done: Callable) -> void:
	var t := _layoutAnim.create_tween()
	t.tween_property(_layoutAnim, "position:x", _layoutAnimPosFor(cocosX), 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(done)


func showRankingPopup() -> void:
	_initRankingPopup()
	_rankingPopup.hideHint()
	_rankingPopup.visible = true
	_slideLayoutAnim(GameUtils.getWinSize(self).x * 2.5, func(): _layoutFeature.visible = false)
	Event22NetworkHandler.getInstance().sendEvent22RankingInfoRequest()
	if not Event22Data.getInstance().isRanking():
		RewardActions.fadeTo(_btnExit, 0.5, 0)


func showFeature() -> void:
	_rankingPopup.hideHint()
	_layoutFeature.visible = true
	_slideLayoutAnim(GameUtils.getWinSize(self).x, func(): _rankingPopup.visible = false)
	if not Event22Data.getInstance().isRanking():
		RewardActions.fadeTo(_btnExit, 0.5, 1)


## position: Godot coords in _imgPopup
func showTip(p: Vector2, tip: String = "", autoHideTime: float = -1) -> void:
	_tip.setString(tip)
	_tip.position = p
	_tip.setType(GuiCallOut.TYPE_TOP_RIGHT)
	_tip.show_callout(autoHideTime)


func hideTip() -> void:
	_tip.hide_callout()


func showMilestonesPopup() -> void:
	if has_node("milestone_popup"):
		return
	var layer := Event22MilestonePopup.new()
	layer.name = "milestone_popup"
	add_child(layer)
	EventUiUtils.setLocalZOrder(layer, 100)
	layer.show_popup()


func getMilestonesPopup() -> Node:
	return get_node_or_null("milestone_popup")


func setBarrelVisible(b: bool) -> void:
	_imgNormalPlay.visible = b
	_imgQuickPlay.visible = b
	_btnExit.visible = b
	_btnRanking.visible = b
	_imgTokenBg.visible = b
