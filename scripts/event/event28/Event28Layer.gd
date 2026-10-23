## Event28Layer — ported from src/game/event/event28/view/Event28Scene.js (Event28Scene / Event28Layer, layout
## Ccs.Event28Layer) (+ ItemHintDelegate): the "train trip" screen (ScreenMgr EVENT_28). First visit: tutorial,
## then the intro (gift bubbles pop, the map scrolls) and the grand prize choice; a turn spends tokens, the train
## visits the rewarded stations, the dropped gifts fly to the centre, then the result popup. All stations claimed:
## the reset layer (pay gems to play the map again). Ranking phase: only the ranking popup.
## TODO(GĐ3): game.userData.addItemsToInventory.
class_name Event28Layer
extends BaseNode

var _tutorialPopup: Node = null
var _giftSelectPopup: Event28Popups.GiftSelectPopup = null
var _rankingPopup: Event28RankingPopup = null
var _layoutReset: Event28Popups.ResetLayer = null
var _hintDelegate: ItemHintDelegate = null
var _tip: GuiCallOut = null
var _token: float = 0
var _cost: float = 0
var _costQuick: float = 0
var _rewards: Array = []  # RewardItemData[]
var _rewardGroupIndices: Array = []

var _nodeMap: Event28Map
var _layoutHud: Control
var _layoutControlButton: Control
var _layoutToken: Control
var _txtToken: Label
var _btnGoTo1: Event28Widgets.GoToButton
var _btnGoToN: Event28Widgets.GoToButton
var _btnRanking: Event28Widgets.RankingButton
var _layoutExit: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event28Layer)
	Event28Textures.apply(self, "Event28Layer")
	_nodeMap = Event28Map.adoptFrom(ui("_nodeMap"))
	_layoutHud = ui("_layoutHud")
	_layoutControlButton = ui("_layoutControlButton")
	_layoutToken = ui("_layoutToken")
	_txtToken = ui("_txtToken")
	_layoutExit = ui("_layoutExit")
	_btnGoTo1 = Event28Widgets.GoToButton.adoptFrom(ui("_btnGoTo1"))
	_btnGoToN = Event28Widgets.GoToButton.adoptFrom(ui("_btnGoToN"))
	_btnRanking = Event28Widgets.RankingButton.adoptFrom(_layoutHud.get_node("_btnRanking"))  # (the layout also has an inner _btnRanking)
	_hintDelegate = ItemHintDelegate.new(self)
	_btnGoTo1.setPressCallback(_onPressRunButton)
	_btnGoToN.setPressCallback(_onPressRunButton)
	_btnGoTo1.setPlaceCnt(1)
	GameUtils.initPressableWidget(_layoutExit, _onBtnExitClicked)
	GameUtils.initPressableWidget(ui("_btnHelp"), _onBtnHelpClicked)
	_btnRanking.setPressedCallback(_onBtnRankingClicked)
	_initCallout()


func _ready() -> void:
	playBgm()
	Event28Manager.getInstance().setScene(self)
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_d = null): _onProfileUpdated())
	EventBus.addListenerToNode(self, CustomEvent.EARN_TOKEN_EVENT, func(_d = null): onEarnToken())
	_onEnterTransitionDidFinish.call_deferred()


## onEnterTransitionDidFinish: the map and the stretched layouts are laid out by now
func _onEnterTransitionDidFinish() -> void:
	var data := Event28Manager.getInstance().getData()
	if data.isRanking() and data.hasRanking():
		showRankingPopup(false)
		hideUI()
		return
	_syncData()
	if not checkAndShowTutorial():
		_checkToShowGiftSelectPopup()


func _exit_tree() -> void:
	stopBgm()
	if Event28Manager.getInstance().getScene() == self:
		Event28Manager.getInstance().setScene(null)


func hideUI() -> void:
	_layoutHud.visible = false
	EventUiUtils.setLocalZOrder(_layoutExit, 1)


func playBgm() -> void:
	Sound.playMusic(SoundEffects.soundMusic_bgm_e28, true)  # Sound.setBGMVolume(0.25): TODO, no engine-level BGM volume


func stopBgm() -> void:
	Sound.stopMusic()


func _onProfileUpdated() -> void:
	setToken(Event28Manager.getInstance().getData().getToken())


func onEarnToken() -> void:
	setToken(Event28Manager.getInstance().getData().getToken())


func _onBtnExitClicked() -> void:
	ScreenMgr.goToLobby()


func _onBtnHelpClicked() -> void:
	showTutorial()


func _onBtnRankingClicked() -> void:
	if Event28Manager.getInstance().getData().hasRanking():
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
	var m := Event28Manager.getInstance()
	if m.hasTutorial():
		m.markTutorial()
		showTutorial()
		return true
	return false


func showTutorial() -> void:
	if not is_instance_valid(_tutorialPopup):
		_tutorialPopup = Event28Popups.TutorialPopup.create()
		add_child(_tutorialPopup)
		_tutorialPopup.setHideCallback(_onHideTutorial)
	_tutorialPopup.show_popup()


func _onHideTutorial() -> void:
	_checkToShowGiftSelectPopup()


func _checkToShowGiftSelectPopup() -> void:
	if Event28Manager.getInstance().getData().isChosenGiftParis():
		return
	_showIntroAndGiftSelectPopup()


func _showIntroAndGiftSelectPopup() -> void:
	setLayoutControlVisible(false)
	_nodeMap.runIntro(_showGiftSelectPopup)


func setLayoutControlVisible(v: bool, hasAnim: bool = false) -> void:
	for node in [_layoutControlButton, _btnRanking]:
		if hasAnim:
			if v:
				Event28Widgets.visibleThenFadeIn(node)
			else:
				Event28Widgets.fadeOutThenHide(node)
		else:
			node.visible = v


func _showGiftSelectPopup() -> void:
	if is_instance_valid(_giftSelectPopup):
		_giftSelectPopup.queue_free()
	_giftSelectPopup = Event28Popups.GiftSelectPopup.create()
	_giftSelectPopup.setOnSelectCallback(_onSelectCallback)
	_layoutHud.add_child(_giftSelectPopup)
	setLayoutControlVisible(false)
	_giftSelectPopup.show_popup()


func _onSelectCallback(giftId: int) -> void:
	Event28Manager.getInstance().requestChooseGift(giftId)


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
		var grandPrize := Event28Manager.getInstance().getData().getGrandPrize()
		if grandPrize:
			grandBuilding.setItems(grandPrize.getItems())
		grandBuilding.randomPopupReward(0, onAnimChooseGiftDone)
		optionWidget.queue_free())


func onAnimChooseGiftDone() -> void:
	setLayoutControlVisible(true, true)


# ──────────────────────── sync ────────────────────────

func _syncData() -> void:
	_refreshUI()
	_nodeMap.syncData()
	_btnRanking.syncData()


func _refreshUI() -> void:
	var data := Event28Manager.getInstance().getData()
	if data.isClaimedAll():
		_showResetLayer()
	else:
		setToken(data.getToken())
		refreshGoToButtons()
		setBtnGoToEnabled(true)
		setLayoutControlVisible(true, true)


func refreshGoToButtons() -> void:
	var data := Event28Manager.getInstance().getData()
	setCost(data.getTokenPerTurn())
	setCostQuick(data.getTokenQuickPlay(), data.getQuickPlayCount())


func createLayoutReset() -> void:
	if not is_instance_valid(_layoutReset):
		var nodeReset: Control = ui("_nodeReset")
		_layoutReset = Event28Popups.ResetLayer.adoptFrom(nodeReset.get_node("_layoutReset"))  # (inner _layoutReset too)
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
	Event28Widgets.alignCenterNodes([_btnGoTo1, _btnGoToN], 50)


func spendToken(token: float) -> void:
	Event28Widgets.animSpentItem(ItemConstants.ITEM_ID.EVENT_28_TOKEN, token, _layoutHud, EventUiUtils.getPos(_layoutToken))
	setToken(_token - token)


func setToken(token: float) -> void:
	_token = maxf(token, 0)
	_txtToken.text = MeowUtils.formatNumber(_token, 13, true)
	Event28Widgets.alignCenterChildren(_layoutToken)


func _onPressRunButton(btnGoTo) -> void:
	var cost: float = btnGoTo.getCost()
	if cost <= _token:
		var turnType: int = Event28Data.TURN_TYPE.ONCE if btnGoTo.getPlaceCnt() == 1 else Event28Data.TURN_TYPE.ALL
		Event28Manager.getInstance().requestTurn(turnType, cost)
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
	return Event28Manager.getInstance().getData().getToken() >= _cost


# ──────────────────────── turn ────────────────────────

## rewardGroupIds: the claimed groups, rewards: RewardItemData[], spentToken: the turn cost
func onTurnResponse(rewardGroupIds: Array, rewards: Array, spentToken: float) -> void:
	spendToken(spentToken)
	_rewards = rewards
	setBtnGoToEnabled(false)
	var giftIds := Event28Manager.getInstance().getData().getGifts().map(func(g): return g.getId())
	_rewardGroupIndices = rewardGroupIds.map(func(id): return giftIds.find(id))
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
		Event28Popups.ResultPopup.showLayer(_rewards, _rewardGroupIndices, onClaimDone, self)


func onClaimDone() -> void:
	_rewards = []  # game.userData.addItemsToInventory(rewards): the server refreshes the inventory
	if is_instance_valid(self):
		_refreshUI()


## InboxRewardLayerDelegate
func getNodeClaimGift(itemId: int) -> Control:
	if itemId == ItemConstants.ITEM_ID.EVENT_28_TOKEN:
		return _layoutToken
	return null


func showRankingPopup(hasCloseBtn: bool = true) -> void:
	if not is_instance_valid(_rankingPopup):
		_rankingPopup = Event28RankingPopup.new()
		add_child(_rankingPopup)
	_rankingPopup.show_popup()
	if not hasCloseBtn:
		_rankingPopup.setBtnCloseVisible(false)
	Event28Manager.getInstance().requestRankingInfo()


func onRankingInfoResponse() -> void:
	if is_instance_valid(_rankingPopup):
		_rankingPopup.syncData()
