## Event37Layer — ported from src/game/event/event37/view/Event37Scene.js (Event37Scene / Event37Layer, layout
## Ccs.Event37Layer) (+ ItemHintDelegate): Event28's "train trip" screen (ScreenMgr EVENT_37). First visit: tutorial,
## then at the start of a journey the intro (gift bubbles pop, the map scrolls) and the grand prize choice (option A by
## default); a tap on the grand stage or its "Đổi quà" button changes the option until G5 is claimed. A turn spends
## tokens, the train visits the reached stages, the dropped gifts fly to the centre, then the result popup. At the end
## of the journey: the reset layer (free). Ranking phase: only the ranking popup.
class_name Event37Layer
extends BaseNode

var _tutorialPopup: Node = null
var _giftSelectPopup: Event37Popups.GiftSelectPopup = null
var _rankingPopup: Event37RankingPopup = null
var _layoutReset: Event37Popups.ResetLayer = null
var _hintDelegate: ItemHintDelegate = null
var _tip: GuiCallOut = null
var _token: float = 0
var _cost: float = 0
var _costQuick: float = 0
var _rewards: Array = []  # RewardItemData[]
var _rewardGroupIndices: Array = []
var _isPlayingTurn := false
var _testGiftSelectPopup := false

var _nodeMap: Event37Map
var _layoutHud: Control
var _layoutControlButton: Control
var _layoutToken: Control
var _txtToken: Label
var _btnGoTo1: Event37Widgets.GoToButton
var _btnGoToN: Event37Widgets.GoToButton
var _btnRanking: Event37Widgets.RankingButton
var _layoutExit: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event37Layer)
	_nodeMap = Event37Map.adoptFrom(ui("_nodeMap"))
	_layoutHud = ui("_layoutHud")
	_layoutControlButton = ui("_layoutControlButton")
	_layoutToken = ui("_layoutToken")
	_txtToken = ui("_txtToken")
	_layoutExit = ui("_layoutExit")
	_btnGoTo1 = Event37Widgets.GoToButton.adoptFrom(ui("_btnGoTo1"))
	_btnGoToN = Event37Widgets.GoToButton.adoptFrom(ui("_btnGoToN"))
	_btnRanking = Event37Widgets.RankingButton.adoptFrom(_layoutHud.get_node("_btnRanking"))  # (the layout also has an inner _btnRanking)
	_hintDelegate = ItemHintDelegate.new(self)
	_btnGoTo1.setPressCallback(_onPressRunButton)
	_btnGoToN.setPressCallback(_onPressRunButton)
	_btnGoTo1.setPlaceCnt(1)
	GameUtils.initPressableWidget(_layoutExit, _onBtnExitClicked)
	GameUtils.initPressableWidget(ui("_btnHelp"), _onBtnHelpClicked)
	_btnRanking.setPressedCallback(_onBtnRankingClicked)
	# the layout instances the reset layer under _nodeReset; the JS creates it in createLayoutReset (the journey's
	# end): hidden till then (it covered the HUD)
	(ui("_nodeReset").get_node("_layoutReset") as Control).visible = false
	_initCallout()


func _ready() -> void:
	playBgm()
	Event37Manager.getInstance().setScene(self)
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_d = null): _onProfileUpdated())
	EventBus.addListenerToNode(self, CustomEvent.EARN_TOKEN_EVENT, func(_d = null): onEarnToken())
	_onEnterTransitionDidFinish.call_deferred()


## onEnterTransitionDidFinish: the map and the stretched layouts are laid out by now
func _onEnterTransitionDidFinish() -> void:
	var data := Event37Manager.getInstance().getData()
	if data.isRanking() and data.hasRanking():
		showRankingPopup(false)
		hideUI()
		return
	_syncData()
	if not checkAndShowTutorial():
		_checkToShowGiftSelectPopup()


func _exit_tree() -> void:
	stopBgm()
	if Event37Manager.getInstance().getScene() == self:
		Event37Manager.getInstance().setScene(null)


func hideUI() -> void:
	_layoutHud.visible = false
	EventUiUtils.setLocalZOrder(_layoutExit, 1)


func playBgm() -> void:
	Sound.playMusic(SoundEffects.soundMusic_bgm_e28, true)  # Sound.setBGMVolume(0.25): TODO, no engine-level BGM volume


func stopBgm() -> void:
	Sound.stopMusic()


func _onProfileUpdated() -> void:
	setToken(Event37Manager.getInstance().getData().getToken())


func onEarnToken() -> void:
	setToken(Event37Manager.getInstance().getData().getToken())


func _onBtnExitClicked() -> void:
	ScreenMgr.goToLobby()


func _onBtnHelpClicked() -> void:
	showTutorial()


func _onBtnRankingClicked() -> void:
	if Event37Manager.getInstance().getData().hasRanking():
		showRankingPopup()
	else:
		var root: Control = _btnRanking.getContainer()
		var p := EventUiUtils.getPos(_btnRanking) + Vector2(root.size.x * 0.3, root.size.y * 0.3)
		var tip := Localization.text("txt_noti_ranking_none").replace("{token}", Localization.text("txt_event28_token_name"))
		showTip(GameUtils.toLocal(self, GameUtils.toWorld(_btnRanking.get_parent(), p)), tip, 5)


func _initCallout() -> void:
	_tip = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	_tip.setFontSize(20)
	_tip.setFrameOpacity(220)
	_tip.visible = false
	add_child(_tip)
	EventUiUtils.setLocalZOrder(_tip, 10)


func _input(event: InputEvent) -> void:
	if _tip and _tip.visible and event is InputEventMouseButton and event.pressed:
		hideTip()


## position: Godot coords in this layer
func showTip(p: Vector2, tip: String = "", autoHideTime: float = -1) -> void:
	_tip.setString(tip)
	_tip.position = p
	_tip.setType(GuiCallOut.TYPE_TOP_RIGHT)
	_tip.show_callout(autoHideTime)


func hideTip() -> void:
	_tip.hide_callout()


func showShop() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)


# ──────────────────────── tutorial / grand prize choice ────────────────────────

func checkAndShowTutorial() -> bool:
	var m := Event37Manager.getInstance()
	if m.hasTutorial():
		m.markTutorial()
		showTutorial()
		return true
	return false


func showTutorial() -> void:
	if not is_instance_valid(_tutorialPopup):
		_tutorialPopup = Event37Popups.TutorialPopup.create()
		add_child(_tutorialPopup)
		_tutorialPopup.setHideCallback(_onHideTutorial)
	_tutorialPopup.show_popup()


func _onHideTutorial() -> void:
	_checkToShowGiftSelectPopup()


## the grand prize is option A by default: the choice opens by itself only at the start of a journey (no turn yet);
## later the grand stage changes it until G5 is claimed
func _checkToShowGiftSelectPopup() -> void:
	var data := Event37Manager.getInstance().getData()
	var shouldShow := not data.isJourneyStarted() and data.canChangeGrandPrize()
	if _testGiftSelectPopup:
		shouldShow = true
	if not shouldShow or data.isJourneyEnded():
		return
	_showIntroAndGiftSelectPopup()


func _showIntroAndGiftSelectPopup() -> void:
	setLayoutControlVisible(false)
	_nodeMap.runIntro(_showGiftSelectPopup)


func setLayoutControlVisible(v: bool, hasAnim: bool = false) -> void:
	var targetNodes: Array = [_layoutControlButton, _btnRanking]
	# the grand stage's "Đổi quà" button shows / hides with the controls until G5 is claimed
	var grandBuilding := _nodeMap.getGrandBuilding()
	var btnChangeGrand := grandBuilding.getBtnChangeGrand() if grandBuilding else null
	if btnChangeGrand:
		if Event37Manager.getInstance().getData().canChangeGrandPrize():
			targetNodes.append(btnChangeGrand)
		else:
			btnChangeGrand.visible = false
	for node in targetNodes:
		if hasAnim:
			if v:
				Event37Widgets.visibleThenFadeIn(node)
			else:
				Event37Widgets.fadeOutThenHide(node)
		else:
			node.visible = v


## isChangeMode: opened again to change the grand prize: it can close without a change
func _showGiftSelectPopup(isChangeMode: bool = false) -> void:
	if is_instance_valid(_giftSelectPopup):
		_giftSelectPopup.queue_free()
	_giftSelectPopup = Event37Popups.GiftSelectPopup.create()
	_giftSelectPopup.setOnSelectCallback(_onSelectCallback)
	_layoutHud.add_child(_giftSelectPopup)
	_giftSelectPopup.setSelectedGiftId(Event37Manager.getInstance().getData().getGrandOption())
	_giftSelectPopup.setCloseable(isChangeMode)
	_giftSelectPopup.setCloseCallback(_onGiftSelectPopupClosed)
	setLayoutControlVisible(false)
	_giftSelectPopup.show_popup()


func _onGiftSelectPopupClosed() -> void:
	_giftSelectPopup = null
	setLayoutControlVisible(true, true)


## a tap on the grand stage -> the popup to change the option (Event37Building._onTouch passes the building)
func _onGrandBuildingPressed(_building: Event37Building = null) -> void:
	# the controls are hidden while the train runs / the intro / a popup
	if _isPlayingTurn or is_instance_valid(_giftSelectPopup) or not _layoutControlButton.visible:
		return
	if not Event37Manager.getInstance().getData().canChangeGrandPrize():
		return
	_showGiftSelectPopup(true)


func _onSelectCallback(option: int) -> void:
	var data := Event37Manager.getInstance().getData()
	if option == data.getGrandOption() and not _testGiftSelectPopup:
		# the option already in use: nothing to send
		_giftSelectPopup.hide_popup()
		_onGiftSelectPopupClosed()
		return
	if _testGiftSelectPopup:
		onChooseGift(option)
	else:
		Event37Manager.getInstance().requestChooseGift(option)


func onChooseGiftFailed() -> void:
	if is_instance_valid(_giftSelectPopup):
		_giftSelectPopup.hide_popup()
	_onGiftSelectPopupClosed()


func onChooseGift(giftId: int) -> void:
	if not is_instance_valid(_giftSelectPopup):
		onAnimChooseGiftDone()
		return
	var optionWidget = _giftSelectPopup.getOptionWidget(giftId)
	if optionWidget:
		optionWidget.reparent(_layoutHud, true)
	_giftSelectPopup.hide_popup()
	_giftSelectPopup = null
	var grandBuilding := _nodeMap.getGrandBuilding()
	if not optionWidget or not grandBuilding:
		onAnimChooseGiftDone()
		return
	var target := GameUtils.toLocal(_layoutHud, GameUtils.getWorldPosition(grandBuilding))
	var duration := 0.8
	var t: Tween = optionWidget.create_tween()
	t.tween_property(optionWidget, "position", target, duration)
	t.parallel().tween_property(optionWidget, "scale", Vector2(1.2, 1.2), duration * 0.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(optionWidget, "modulate:a", 0.0, duration)
	t.parallel().tween_property(optionWidget, "scale", Vector2(0.5, 0.5), duration * 0.6).set_delay(duration * 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		var grandPrize := Event37Manager.getInstance().getData().getGrandPrize()
		if grandPrize:
			grandBuilding.setItems(grandPrize.getItems())
		grandBuilding.randomPopupReward(0, onAnimChooseGiftDone)
		optionWidget.queue_free())


func onAnimChooseGiftDone() -> void:
	setLayoutControlVisible(true, true)


# ──────────────────────── sync ────────────────────────

func _syncData() -> void:
	_nodeMap.setGrandBuildingPressedCallback(_onGrandBuildingPressed)
	_nodeMap.syncData()
	_btnRanking.syncData()
	# after the map built its buildings, so the controls (the "Đổi quà" button) find the grand stage
	_refreshUI()


func _refreshUI() -> void:
	var data := Event37Manager.getInstance().getData()
	if data.isJourneyEnded():
		_showResetLayer()
	else:
		setToken(data.getToken())
		refreshGoToButtons()
		setBtnGoToEnabled(true)
		setLayoutControlVisible(true, true)


func refreshGoToButtons() -> void:
	var data := Event37Manager.getInstance().getData()
	var quickPlay := data.getQuickPlayInfo()
	setCost(data.getTokenPerTurn())
	setCostQuick(quickPlay["cost"], quickPlay["count"])


func createLayoutReset() -> void:
	if not is_instance_valid(_layoutReset):
		var nodeReset: Control = ui("_nodeReset")
		_layoutReset = Event37Popups.ResetLayer.adoptFrom(nodeReset.get_node("_layoutReset"))  # (inner _layoutReset too)
		# a full screen cc.Layer added at _nodeReset (0, 0): it takes the whole screen here, drawn where _nodeReset is
		# (above the HUD, under _layoutExit): a sibling right after _nodeReset in the layout root
		var parent := nodeReset.get_parent()
		_layoutReset.reparent(parent, false)
		_layoutReset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_layoutReset._rootNode.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		EventUiUtils.setLocalZOrder(_layoutReset, 0)
		parent.move_child(_layoutReset, nodeReset.get_index() + 1)
	_layoutReset.visible = true


func _showResetLayer() -> void:
	_layoutHud.visible = false
	createLayoutReset()
	_layoutReset.syncData()


func setCost(cost: float) -> void:
	_cost = cost
	_btnGoTo1.setCost(cost)


func setCostQuick(cost: float, quickPlayCount: int) -> void:
	_costQuick = cost
	var visibleN := quickPlayCount > 1
	_btnGoToN.visible = visibleN
	if visibleN:
		_btnGoToN.setCost(cost)
		_btnGoToN.setPlaceCnt(quickPlayCount)
	EventUiUtils.setY(_btnRanking, 303 if visibleN else 173)
	Event37Widgets.alignCenterNodes([_btnGoTo1, _btnGoToN], 50)


func spendToken(token: float) -> void:
	Event37Widgets.animSpentItem(ItemConstants.ITEM_ID.EVENT_37_TOKEN, token, _layoutHud, EventUiUtils.getPos(_layoutToken))
	setToken(_token - token)


func setToken(token: float) -> void:
	_token = maxf(token, 0)
	_txtToken.text = MeowUtils.formatNumber(_token, 13, true)
	Event37Widgets.alignCenterChildren(_layoutToken)


func _onPressRunButton(btnGoTo) -> void:
	var cost: float = btnGoTo.getCost()
	if cost <= _token:
		var turnType: int = Event37Data.TURN_TYPE.ONCE if btnGoTo.getPlaceCnt() == 1 else Event37Data.TURN_TYPE.ALL
		Event37Manager.getInstance().requestTurn(turnType, cost)
	else:
		var message := Localization.text("txt_not_enough_token") \
			.replace("{token}", Localization.text("txt_event28_token_name")) \
			.replace("{amount}", MeowUtils.formatNumber(cost - _token, 13, true))
		# PopupManager.popupOutOfTokenFromQuest(message, () => PopupRuleManager.popupPayForToken())
		var popup := PopupManager.showPopupConfirm("POPUP_ATW_OUT_OF_TOKEN", message, Emoticon.random(-1),
			func(): PopupRuleManager.popupPayForToken(),
			func(): QuestModule.getInstance().showQuestLayer())
		if popup:
			popup.setStringYes(Localization.text("txt_event_payment"))
			popup.setStringNo(Localization.text("TXT_FIND_MORE"))


func setBtnGoToEnabled(enabled: bool) -> void:
	_btnGoTo1.setBtnEnabled(enabled)
	_btnGoToN.setBtnEnabled(enabled)
	setLayoutControlVisible(enabled, true)


func canFly() -> bool:
	return Event37Manager.getInstance().getData().getToken() >= _cost


# ──────────────────────── turn ────────────────────────

## stages: the stages reached, in turn order; rewards: RewardItemData[] (the refunded tokens too); spentToken
func onTurnResponse(stages: Array, rewards: Array, spentToken: float) -> void:
	spendToken(spentToken)
	_rewards = rewards
	_isPlayingTurn = true
	setBtnGoToEnabled(false)
	var data := Event37Manager.getInstance().getData()
	_rewardGroupIndices = stages.map(func(stage): return data.getStageIndex(stage)).filter(func(i): return i >= 0)
	if _rewardGroupIndices.is_empty():
		showRewardPopup()
		return
	_nodeMap.runTrainAnim(_rewardGroupIndices, onResultTrainAnimDone)


func onResultTrainAnimDone() -> void:
	var droppedWidgets := _nodeMap.popDroppedWidgets()
	if droppedWidgets.is_empty():
		showRewardPopup()
		return
	var center := _layoutHud.size * 0.5
	for i in droppedWidgets.size():
		var w: Control = droppedWidgets[i]
		w.reparent(_layoutHud, true)
		var t := w.create_tween()
		t.tween_property(w, "position", center, 0.3)
		t.parallel().tween_property(w, "modulate:a", 0.0, 0.1).set_delay(0.2)
		t.tween_callback(w.queue_free)
		if i == droppedWidgets.size() - 1:
			t.tween_callback(showRewardPopup)


func showRewardPopup() -> void:
	if _rewards.is_empty():
		onClaimDone()
	else:
		Event37Popups.ResultPopup.showLayer(_rewards, _rewardGroupIndices, onClaimDone, self)


func onTurnFailed() -> void:
	_refreshUI()


func onClaimDone() -> void:
	# the event tokens (refunds too) are in journey.token already, not in the inventory
	LobbyModule.getInstance().addItemsToInventory(_rewards.filter(func(item): return item.getID() != ItemConstants.ITEM_ID.EVENT_37_TOKEN))
	_rewards = []
	_isPlayingTurn = false
	if is_instance_valid(self):
		_refreshUI()


## InboxRewardLayerDelegate
func getNodeClaimGift(itemId: int) -> Control:
	if itemId == ItemConstants.ITEM_ID.EVENT_37_TOKEN:
		return _layoutToken
	return null


func showRankingPopup(hasCloseBtn: bool = true) -> void:
	if not is_instance_valid(_rankingPopup):
		_rankingPopup = Event37RankingPopup.new()
		add_child(_rankingPopup)
	_rankingPopup.show_popup()
	if not hasCloseBtn:
		_rankingPopup.setBtnCloseVisible(false)
	Event37Manager.getInstance().requestRankingInfo()


func onRankingInfoResponse() -> void:
	if is_instance_valid(_rankingPopup):
		_rankingPopup.syncData()
