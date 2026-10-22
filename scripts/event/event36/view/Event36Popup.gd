## Event36Popup — ported from src/game/event/event36/view/Event36Popup.js (layout Ccs.Event36Popup)
## (+ PopupBehavior / ItemHintDelegate mixins) — the diving event:
## HUD (gold / diamond / shell / token), bet levels (Event36NodeMode), free dive, continue / surface while diving,
## the tier track (Event36TierMilestones), the current tier chest (Event36CurrentTier) moving with the background,
## the ship spine (open chest / bomb / shield / radar sequences), the resource choice (Event36TierRewardBox),
## the tools (Event36Tool x2), the token-spent grand prize (Event36GrandPrize), ranking, tutorial, milestones.
## The JS cc.eventManager listeners are EventBus listeners; runAction delays are tweens guarded by tokens.
class_name Event36Popup
extends PopupBehavior

const MILESTONE_POPUP_NAME := "milestone_popup"
const RANKING_POPUP_NAME := "ranking_popup"
const TUTORIAL_POPUP_NAME := "tutorial_popup"
const LEAVE_ROOM_CONFIRM_POPUP_NAME := "event36_leave_room_confirm_popup"
const LEAVE_ROOM_CONFIRM_OUTLINE_COLOR := "#000000"
const LEAVE_ROOM_CONFIRM_OUTLINE_SIZE := 2
const LEAVE_ROOM_CONFIRM_NUM_COLOR := "#FCCE00"
const LEAVE_ROOM_CONFIRM_NUM_OUTLINE_COLOR := "#562F1F"
const LEAVE_ROOM_CONFIRM_ICON_SCALE := 0.55
const UI_BLOCKER_Z_ORDER := 9999
const DIVE_BUTTON_ICON_SPACING := 5.0
const DIVE_BUTTON_ICON_OFFSET_Y := -4.0
const CURRENCY_TEXT_DEFAULT_FONT_SIZE := 28
const CURRENCY_TEXT_MAX_WIDTH := 90.0
const BACKGROUND_MOVE_DURATION := 1.5
const BACKGROUND_RESET_MOVE_DURATION_PER_TIER := 0.45
const BACKGROUND_RESET_MAX_MOVE_DURATION := 4.0
const CURRENT_TIER_MOVE_PHASE_1_RATIO := 0.5
const CURRENT_TIER_TARGET_PERCENT_Y := 0.4
const CURRENT_TIER_Z_ORDER := -100
const SHIP_RESET_RISE_OFFSET_PERCENT_Y := 0.18
const COLLECT_ITEMS_ANIM_NAME := "event36_collect_items_"
const COLLECT_ITEMS_DURATION := 0.8
const COLLECT_ITEMS_MAX_GOLD_AMOUNT := 5000000
const COLLECT_ITEMS_MAX_CURRENCY_AMOUNT := 100000
const COLLECT_ITEMS_ITEM_SIZE := Vector2(50, 50)
const COLLECT_ITEMS_TARGET_SIZE := Vector2(50, 50)
const COLLECT_ITEMS_Z_ORDER := UI_BLOCKER_Z_ORDER + 1
const CLAIM_GIFT_LAYER_Z_ORDER := COLLECT_ITEMS_Z_ORDER + 1
const CLAIM_GIFT_DIM_OPACITY := 153  # 60%
const CLAIM_GIFT_DIM_FADE_DURATION := 0.2
const SHIP_ANIM_IDLE := "idle"
const SHIP_ANIM_IDLE_BROKEN := "idle_broken"
const SHIP_ANIM_LIGHT_RADAR := "light_radar"
const SHIP_ANIM_OPEN_CHEST := "open_chest"
const SHIP_ANIM_BOMB := "bomb"
const SHIP_ANIM_SHIELD_ACTIVE := "shield_active"
const SHIP_ANIM_SHIELD_IDLE := "shield_idle"
const SHIP_ANIM_SHIELD_DEACTIVE := "shield_deactive"
const SHIP_ANIM_BOMB_SHIELD := "bomb_shield"
const SHIP_ANIM_FALLBACK_DELAY := 1.0
const EXIT_AFTER_SURFACE_REWARD_DELAY := 1.0
const RevealedNextTier := {NONE = 0, SAFE = 1, TRAP = 2}

var _data: Event36Data = null
var _uiBlocker: Control = null
var _isDiveUiBlocked := false
var _shipAnimationToken := 0
var _shipSequenceStepIndex := 0
var _isShipDiveResponseAnimating := false
var _isShipBroken := false
var _isShipShieldArmed := false
var _lastCollectItemsSerial := 0
var _isExitSurfacePending := false
var _lastBackgroundTier = null  # int or null
var _lastBackgroundTierCount := 0
var _shipOriginalPosition = null  # Vector2 (Godot position) or null
var _pendingCurrentTierDiveResponse = null  # {serial, animationData, diveAnimationState} or null
var _isCurrentTierMoveSyncPending := false
var _pendingCurrentTierSyncData: Event36Data = null
var _previewResourceItemId := 0
var _autoRankingPopupChecked := false
var _milestonesPopup: Node = null
var _hintDelegate: ItemHintDelegate = null
var _layoutClaimGift: Control = null
var _layerClaimGiftDim: ColorRect = null
var _bgrTween: Tween = null
var _currentTierTween: Tween = null
var _shipTween: Tween = null
var _dimTween: Tween = null

var _layoutBgr: Control
var _imgBgr2: Control
var _imgBgr3: Control
var _layoutMain: Control
var _btnExit: BaseButton
var _btnHelp: BaseButton
var _btnInventory: BaseButton
var _imgFrameGold: Control
var _imgGold: Control
var _imgGoldPlus: Control
var _txtGold: Label
var _imgFrameDiamond: Control
var _imgDiamond: Control
var _imgDiamondPlus: Control
var _txtDiamond: Label
var _imgFrameMedal: Control
var _imgMedal: Control
var _imgMedalPlus: Control
var _txtMedal: Label
var _imgFrameToken: Control
var _imgToken: Control
var _imgTokenPlus: Control
var _txtToken: Label
var _imgPlayBoxFree: Control
var _imgPlayFree: Control
var _txtDiveFree: Control
var _txtFree: Control
var _imgFreeIcon: Control
var _imgPlayBoxProcess: Control
var _imgPlayContinue: Control
var _txtPlayContinue: Control
var _imgContinueIcon: Control
var _imgPlayStop: Control
var _txtPlayStop: Control
var _txtPlayStopNote: Node  # HtmlText
var _imgStopIcon: Control
var _imgPlayBoxCost: Control
var _holderShip: Control
var _ship: EventSpine = null
var _txtCurrentTier: Label
var _txtCurrentTier_0: Control
var _imgShield: Control
var _nodeMode: Event36NodeMode
var _grandPrize: Event36GrandPrize
var _tierRewardBox: Event36TierRewardBox
var _currentTier: Event36CurrentTier
var _tierMiletones: Event36TierMilestones
var _btnRanking: Control
var _imgBtnRanking: Control
var _nodeRank: Control
var _txtRankIndex: Label
var _imgRankStatus: Control
var _imgReddotRanking: Control
var _buoyTool: Event36Tool
var _detectorTool: Event36Tool


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event36Popup)
	_hintDelegate = ItemHintDelegate.new(self)
	_data = Event36Manager.getInstance().getData()
	_bind()
	_init_()


func _bind() -> void:
	_layoutBgr = ui("_layoutBgr")
	_imgBgr2 = _nodes.get("_imgBgr2")
	_imgBgr3 = _nodes.get("_imgBgr3")
	_layoutMain = ui("_layoutMain")
	_btnExit = _nodes.get("_btnExit")
	_btnHelp = _nodes.get("_btnHelp")
	_btnInventory = _nodes.get("_btnInventory")
	_imgFrameGold = _nodes.get("_imgFrameGold")
	_imgGold = _nodes.get("_imgGold")
	_imgGoldPlus = _nodes.get("_imgGoldPlus")
	_txtGold = _nodes.get("_txtGold")
	_imgFrameDiamond = _nodes.get("_imgFrameDiamond")
	_imgDiamond = _nodes.get("_imgDiamond")
	_imgDiamondPlus = _nodes.get("_imgDiamondPlus")
	_txtDiamond = _nodes.get("_txtDiamond")
	_imgFrameMedal = _nodes.get("_imgFrameMedal")
	_imgMedal = _nodes.get("_imgMedal")
	_imgMedalPlus = _nodes.get("_imgMedalPlus")
	_txtMedal = _nodes.get("_txtMedal")
	_imgFrameToken = _nodes.get("_imgFrameToken")
	_imgToken = _nodes.get("_imgToken")
	_imgTokenPlus = _nodes.get("_imgTokenPlus")
	_txtToken = _nodes.get("_txtToken")
	_imgPlayBoxFree = _nodes.get("_imgPlayBoxFree")
	_imgPlayFree = _nodes.get("_imgPlayFree")
	_txtDiveFree = _nodes.get("_txtDiveFree")
	_txtFree = _nodes.get("_txtFree")
	_imgFreeIcon = _nodes.get("_imgFreeIcon")
	_imgPlayBoxProcess = _nodes.get("_imgPlayBoxProcess")
	_imgPlayContinue = _nodes.get("_imgPlayContinue")
	_txtPlayContinue = _nodes.get("_txtPlayContinue")
	_imgContinueIcon = _nodes.get("_imgContinueIcon")
	_imgPlayStop = _nodes.get("_imgPlayStop")
	_txtPlayStop = _nodes.get("_txtPlayStop")
	_txtPlayStopNote = Event36Ui.asHtml(_nodes.get("_txtPlayStopNote")) if _nodes.get("_txtPlayStopNote") else null
	_imgStopIcon = _nodes.get("_imgStopIcon")
	_imgPlayBoxCost = _nodes.get("_imgPlayBoxCost")
	_txtCurrentTier = _nodes.get("_txtCurrentTier")
	_txtCurrentTier_0 = _nodes.get("_txtCurrentTier_0")
	_imgShield = _nodes.get("_imgShield")
	_btnRanking = _nodes.get("_btnRanking")
	_imgBtnRanking = _nodes.get("_imgBtnRanking")
	_nodeRank = _nodes.get("_nodeRank")
	_txtRankIndex = _nodes.get("_txtRankIndex")
	_imgRankStatus = _nodes.get("_imgRankStatus")
	_imgReddotRanking = _nodes.get("_imgReddotRanking")
	# nested custom classes of the _ccs layout
	_nodeMode = Event36NodeMode.adoptFrom(ui("_nodeMode"))
	_grandPrize = Event36GrandPrize.adoptFrom(ui("_grandPrize"))
	_tierRewardBox = Event36TierRewardBox.adoptFrom(ui("_tierRewardBox"))
	_currentTier = Event36CurrentTier.adoptFrom(ui("_currentTier"))
	_tierMiletones = Event36TierMilestones.adoptFrom(ui("_tierMiletones"))
	_buoyTool = Event36Tool.adoptFrom(ui("_buoyTool"))
	_detectorTool = Event36Tool.adoptFrom(ui("_detectorTool"))
	# _ship: the spine in the layout's placeholder, under the tier box / shield images
	_holderShip = _nodes.get("_ship")
	if _holderShip:
		_ship = EventSpine.attach(_holderShip, Res.spine_event36_ship, SHIP_ANIM_IDLE, true)
		_holderShip.move_child(_ship, 0)


func _init_() -> void:
	_initBackground()
	_initEvents()
	_initUiBlocker()
	_initClaimGiftLayer()
	_layoutDiveButtonIcons()
	_setVisible(_imgShield, false)


func _initBackground() -> void:
	_saveShipOriginalPosition()
	_setCurrentTierLowestZOrder()


func _saveShipOriginalPosition() -> void:
	if _holderShip:
		_shipOriginalPosition = _holderShip.position


func _setCurrentTierLowestZOrder() -> void:
	if _currentTier:
		EventUiUtils.setLocalZOrder(_currentTier, CURRENT_TIER_Z_ORDER)


func _initUiBlocker() -> void:
	_uiBlocker = Control.new()
	_uiBlocker.name = "_uiBlocker"
	_uiBlocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_uiBlocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_uiBlocker.visible = false
	add_child(_uiBlocker)
	EventUiUtils.setLocalZOrder(_uiBlocker, UI_BLOCKER_Z_ORDER)


func _initEvents() -> void:
	if _btnExit:
		_btnExit.pressed.connect(_onBtnCloseClicked)
	if _btnHelp:
		_btnHelp.pressed.connect(_onBtnHelpClicked)
	if _btnInventory:
		_btnInventory.pressed.connect(_onBtnInventoryClicked)
	_initPressableWidget(_imgFrameGold, _onBtnBuyGoldClicked)
	_initPressableWidget(_imgGoldPlus, _onBtnBuyGoldClicked)
	_initPressableWidget(_imgFrameDiamond, _onBtnBuyDiamondClicked)
	_initPressableWidget(_imgDiamondPlus, _onBtnBuyDiamondClicked)
	_initPressableWidget(_imgFrameMedal, _onBtnQuestClicked)
	_initPressableWidget(_imgMedalPlus, _onBtnBuyMedalClicked)
	_initPressableWidget(_imgFrameToken, _onBtnBuyTokenClicked)
	_initPressableWidget(_imgTokenPlus, _onBtnBuyTokenClicked)
	_initPressableWidget(_imgPlayFree, _onBtnPlayFreeClicked)
	_initPressableWidget(_imgPlayContinue, _onBtnPlayContinueClicked)
	_initPressableWidget(_imgPlayStop, _onBtnPlayStopClicked)
	_initRankingButtonEvents()


static func _initPressableWidget(widget: Control, callback: Callable) -> void:
	if is_instance_valid(widget):
		GameUtils.initPressableWidget(widget, callback)


func _initRankingButtonEvents() -> void:
	_initPressableWidget(_btnRanking, _onBtnRankingClicked)


func _onBtnRankingClicked() -> void:
	var data := _getData()
	if not data.isRanking() and not data.hasRanking():
		return
	showRankingPopup()


func _onBtnHelpClicked() -> void:
	showTutorialPopup()


func _onBtnInventoryClicked() -> void:
	InventoryLayer.showInventoryUI()


func _onBtnQuestClicked() -> void:
	QuestModule.getInstance().showQuestLayer()


func _onBtnBuyGoldClicked() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func _onBtnBuyDiamondClicked() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)


func _onBtnBuyMedalClicked() -> void:
	MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_LOBBY)
	MedalShopModule.getInstance().showMedalShop()


func _onBtnBuyTokenClicked() -> void:
	if _hasOnlyGoogleIapShopChannel():
		ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)
		return
	Event36Manager.getInstance().openPiggyBankForMinBetLevelTokenCost()


func _hasOnlyGoogleIapShopChannel() -> bool:
	var shopData = ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var channels: Array = shopData.getListChannelsData() if shopData else []
	return channels.size() == 1 and channels[0] != null and channels[0].channel == ShopConstant.CHANNEL.IAP_GOOGLE


func _onBtnPlayFreeClicked() -> void:
	var manager := Event36Manager.getInstance()
	var data := manager.getData()
	var freeBetLevel := data.getFreeDiveBetLevelInfo()
	if not freeBetLevel or data.getFreeDiveRemaining() <= 0:
		return
	if not manager.getNetwork().canSendCmd(ProtoCmd.EVENT_36_DIVE):
		return
	data.setPendingDiveBetLevelId(freeBetLevel.getID())
	manager.requestDive()


func _onBtnPlayContinueClicked() -> void:
	var manager := Event36Manager.getInstance()
	if not _canDiveAfterMineDetector(manager.getData()):
		return
	if not manager.getNetwork().canSendCmd(ProtoCmd.EVENT_36_DIVE):
		return
	manager.requestDive()


func _onBtnPlayStopClicked() -> void:
	var manager := Event36Manager.getInstance()
	if not _canSurfaceAfterMineDetector(manager.getData()):
		return
	if not manager.getNetwork().canSendCmd(ProtoCmd.EVENT_36_SURFACE):
		return
	manager.requestSurface()


func _onBtnCloseClicked() -> void:
	if _isShowing or _isHiding or _isExitSurfacePending:
		return
	if _shouldSurfaceBeforeExit():
		_showConfirmSurfaceBeforeExit()
		return
	super()


func _shouldSurfaceBeforeExit() -> bool:
	var manager := Event36Manager.getInstance()
	var currentDive := manager.getData().getCurrentDive()
	if not currentDive or currentDive.getCurrentTier() <= 0:
		return false
	return manager.getNetwork().canSendCmd(ProtoCmd.EVENT_36_SURFACE)


func _showConfirmSurfaceBeforeExit() -> void:
	var message := _getSurfaceBeforeExitMessage()
	var popup := PopupManager.showPopupConfirm(LEAVE_ROOM_CONFIRM_POPUP_NAME, message,
		Emoticon.random(Emoticon.GROUP_POSITIVE), func():
			if is_instance_valid(self):
				_requestSurfaceBeforeExit())
	_replaceConfirmMessageByHtmlText(popup, message)


func _getSurfaceBeforeExitMessage() -> String:
	var data := _getData()
	var itemId := _getPreviewResourceItemId(data)
	var amount := _getCurrentDiveRewardAmount(data, itemId)
	var numberText := Event36Ui.htmlFont(_formatNumber(amount, 7), LEAVE_ROOM_CONFIRM_NUM_COLOR,
		LEAVE_ROOM_CONFIRM_NUM_OUTLINE_COLOR, LEAVE_ROOM_CONFIRM_OUTLINE_SIZE)
	var message := Localization.text("txt_event36_leave_room_note").replace("{num}", numberText) \
		.replace("{icon}", _getItemImgTag(itemId, LEAVE_ROOM_CONFIRM_ICON_SCALE))
	return Event36Ui.htmlFont(message, "", LEAVE_ROOM_CONFIRM_OUTLINE_COLOR, LEAVE_ROOM_CONFIRM_OUTLINE_SIZE)


## the confirm popup's plain message label becomes an HtmlText showing the markup
func _replaceConfirmMessageByHtmlText(popup, message: String) -> void:
	if not popup or not popup.labelMessage or popup.has_meta(&"_e36Html"):
		return
	var html := HtmlText.createFromText(popup.labelMessage, true)
	html.setString(message)
	popup.set_meta(&"_e36Html", true)


func _requestSurfaceBeforeExit() -> void:
	_isExitSurfacePending = true
	_setDiveUiBlocked(true)
	Event36Manager.getInstance().requestSurface(_onSurfaceBeforeExitResponse)


func _onSurfaceBeforeExitResponse(response, _successPopup = null) -> void:
	_isExitSurfacePending = false
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if not Event36Manager.getInstance()._isSuccessResponse(response):
		_setDiveUiBlocked(false)
		_closeWithoutConfirm()
		return
	var t := create_tween()
	t.tween_interval(EXIT_AFTER_SURFACE_REWARD_DELAY)
	t.tween_callback(_fallbackExitAfterSurface)


func _fallbackExitAfterSurface() -> void:
	if is_instance_valid(self):
		_closeWithoutConfirm()


## PopupBehavior.prototype._onBtnCloseClicked.call(this): close without the surface confirm
func _closeWithoutConfirm() -> void:
	super._onBtnCloseClicked()


func _getData() -> Event36Data:
	return _data if _data else Event36Manager.getInstance().getData()


# ──────────────────────── sync ────────────────────────

func _syncData(eventData: Event36Data = null) -> void:
	var data := eventData if eventData else Event36Manager.getInstance().getData()
	if not data:
		return
	_data = data
	_syncPreviewResourceItemId(data)
	_syncHUD(data)
	_syncNodeMode(data)
	_syncGrandPrize(data)
	var isCurrentTierSyncDeferred := false
	if _isCurrentTierMoveSyncPending:
		_pendingCurrentTierSyncData = data
	else:
		isCurrentTierSyncDeferred = _syncBackground(data, func(): _syncCurrentTier(data))
	_syncTierRewards(data)
	_syncTierMilestones(data)
	_syncShip(data)
	_syncShield(data)
	if not _isCurrentTierMoveSyncPending and not isCurrentTierSyncDeferred:
		_syncCurrentTier(data)
	_syncDiveButtons(data)
	_syncTools(data)
	_syncRanking(data)


func _syncHUD(data: Event36Data) -> void:
	_syncCurrencyHUD()
	_setTextNumber(_txtToken, data.getToken(), 7)


func _syncRanking(data: Event36Data) -> void:
	_setVisible(_btnRanking, data.getUsersRanking().size() > 0 or data.isRanking())
	var myRank := data.getMyRankIndex()
	var hasRank := myRank > 0
	_setVisible(_nodeRank, hasRank)
	Event36Ui.setText(_txtRankIndex, str(myRank) if hasRank else "")
	_setVisible(_imgRankStatus, hasRank)
	_setVisible(_imgReddotRanking, data.hasRankingReward())
	_checkAndShowPopupRanking(data)


func _syncNodeMode(_d: Event36Data) -> void:
	if _nodeMode:
		_nodeMode._syncData()


func _syncGrandPrize(data: Event36Data) -> void:
	if _grandPrize and data.getGrandPrize():
		_grandPrize.setInfo(data.getGrandPrize())


func _syncTierRewards(data: Event36Data) -> void:
	if _tierRewardBox:
		_tierRewardBox.syncData(_getDisplayTierRewards(data), data)


func _syncTierMilestones(data: Event36Data) -> void:
	if _tierMiletones:
		_tierMiletones.syncData(_getDisplayTierRewards(data), data)


func _syncShip(data: Event36Data) -> void:
	var currentDive := data.getCurrentDive()
	var currentTier := currentDive.getCurrentTier() if currentDive else 0
	var betLevel := _getDisplayBetLevel(data)
	var tiers: Array = betLevel.getTiers() if betLevel else data.getTiers()
	_setVisible(_holderShip, true)
	Event36Ui.setText(_txtCurrentTier, "%d/%d" % [currentTier + 1, tiers.size()])
	_setVisible(_txtCurrentTier_0, false)


func _syncShield(data: Event36Data) -> void:
	var tools := data.getTools()
	var isArmed := tools != null and tools.isBuoyArmed()
	_setVisible(_imgShield, false)
	if isArmed == _isShipShieldArmed:
		return
	_isShipShieldArmed = isArmed
	if _isDiveUiBlocked or _isShipBroken:
		return
	if isArmed:
		_playShipSequence([{"animation": SHIP_ANIM_SHIELD_ACTIVE, "loop": false},
			{"animation": SHIP_ANIM_SHIELD_IDLE, "loop": true}])
	else:
		_playShipSequence([{"animation": SHIP_ANIM_SHIELD_DEACTIVE, "loop": false},
			{"animation": SHIP_ANIM_IDLE, "loop": true}])


func _syncCurrentTier(data: Event36Data) -> void:
	var currentDive := data.getCurrentDive()
	var tier: Event36TierData = data.getTierRewardInfoForDive(currentDive, currentDive.getCurrentTier()) if currentDive \
		else _getFirstDisplayTier(data)
	if not _currentTier:
		return
	_currentTier.visible = tier != null
	if tier:
		_syncCurrentTierWidget(_currentTier, tier, data)


func _syncCurrentTierWidget(widget: Event36CurrentTier, tier: Event36TierData, data: Event36Data) -> void:
	widget.setData(tier, _getDisplayNormalTierRewards(data), data)


func _syncDiveButtons(data: Event36Data) -> void:
	var currentDive := data.getCurrentDive()
	var isDiving := data.isDiving()
	var hasFreeDive := not isDiving and data.getFreeDiveRemaining() > 0 and data.getFreeDiveBetLevelInfo() != null
	_setVisible(_imgPlayBoxFree, hasFreeDive)
	_setVisible(_imgPlayBoxProcess, isDiving)
	_setVisible(_imgPlayBoxCost, not isDiving and not hasFreeDive)
	Event36Ui.setText(_txtFree, Localization.text("FREE"))
	Event36Ui.setText(_txtPlayStopNote, _formatSurfaceRewardText(data, currentDive))
	_syncMineDetectorDecisionButtons(data)
	_layoutDiveButtonIcons()


func syncSurfaceRewardPreview(itemId: int) -> void:
	var data := _getData()
	_previewResourceItemId = itemId
	Event36Ui.setText(_txtPlayStopNote, _formatSurfaceRewardText(data, data.getCurrentDive(), itemId))


func _syncPreviewResourceItemId(data: Event36Data) -> void:
	_previewResourceItemId = data.getSelectedResourceItemId() if data else 0


func _getPreviewResourceItemId(data: Event36Data) -> int:
	if _previewResourceItemId > 0:
		return _previewResourceItemId
	return data.getSelectedResourceItemId() if data else 0


func _syncMineDetectorDecisionButtons(data: Event36Data) -> void:
	_setDiveActionButtonEnabled(_imgPlayContinue, _canDiveAfterMineDetector(data))
	_setDiveActionButtonEnabled(_imgPlayStop, _canSurfaceAfterMineDetector(data))


static func _setDiveActionButtonEnabled(button: Control, enabled: bool) -> void:
	if not is_instance_valid(button):
		return
	Event36Ui.setTouchEnabled(button, enabled)
	Event36Ui.setAllChildGray(button, not enabled)


func _canDiveAfterMineDetector(data: Event36Data) -> bool:
	return _getRevealedNextTier(data) != RevealedNextTier.TRAP


func _canSurfaceAfterMineDetector(data: Event36Data) -> bool:
	return _getRevealedNextTier(data) != RevealedNextTier.SAFE


static func _getRevealedNextTier(data: Event36Data) -> int:
	var tools := data.getTools() if data else null
	return tools.getRevealedNextTier() if tools else RevealedNextTier.NONE


func _layoutDiveButtonIcons() -> void:
	Event36Ui.layoutIconAfterText(_txtDiveFree, _imgFreeIcon, DIVE_BUTTON_ICON_SPACING, DIVE_BUTTON_ICON_OFFSET_Y)
	Event36Ui.layoutIconAfterText(_txtPlayContinue, _imgContinueIcon, DIVE_BUTTON_ICON_SPACING, DIVE_BUTTON_ICON_OFFSET_Y)
	Event36Ui.layoutIconAfterText(_txtPlayStop, _imgStopIcon, DIVE_BUTTON_ICON_SPACING, DIVE_BUTTON_ICON_OFFSET_Y)


func _getPreviewBetLevelId(data: Event36Data) -> int:
	var nodeModeBetLevelId := _nodeMode.getCurrentBetLevelId() if _nodeMode else 0
	return nodeModeBetLevelId if nodeModeBetLevelId else data.getSelectedBetLevelId()


func _isPreviewingCurrentDive(data: Event36Data, previewBetLevelId: int) -> bool:
	var currentDive := data.getCurrentDive()
	var currentDiveBetLevelId := currentDive.getBetLevelId() if currentDive else data.getSelectedBetLevelId()
	return previewBetLevelId == currentDiveBetLevelId


func _syncTools(data: Event36Data) -> void:
	var tools := data.getTools()
	var betLevel := _getDisplayBetLevel(data)
	var currentDive := data.getCurrentDive()
	var currentTierIndex := currentDive.getCurrentTier() if currentDive else 0
	var currentTier: Event36TierData = data.getTierRewardInfoForDive(currentDive, currentTierIndex) if currentDive \
		else _getFirstDisplayTier(data)
	var normalTierList := _getDisplayNormalTierRewards(data)
	var isFreeDive := betLevel != null and betLevel.isFreeDive()
	if _detectorTool:
		_detectorTool.setData({
			"type": Event36Tool.Type.MINE_DETECTOR,
			"name": Localization.text("txt_event36_detector"),
			"icon": "event36_icon_detector.png",
			"price": betLevel.getMineDetectorPrice() if betLevel else 0,
			"amount": tools.getMineDetectorRemaining() if tools else 0,
			"freeAmount": tools.getMineDetectorFreeRemaining() if tools else 0,
			"usedCount": currentDive.getMineDetectorUsedCountThisTurn() if currentDive else 0,
			"limitCount": tools.getMineDetectorLimitPerTurn() if tools else 0,
			"costType": Event36Tool.CostType.TOKEN,
			"eventData": data,
			"tierData": currentTier,
			"normalTierList": normalTierList,
			"isFreeDive": isFreeDive,
			"active": tools != null and tools.getRevealedNextTier() > 0,
		})
	if _buoyTool:
		_buoyTool.setData({
			"type": Event36Tool.Type.BUOY,
			"name": Localization.text("txt_event36_bouy"),
			"icon": "event36_icon_buoy.png",
			"price": currentTier.getBuoyPriceDiamond() if currentTier else 0,
			"amount": tools.getBuoyRemaining() if tools else 0,
			"freeAmount": 0,
			"usedCount": currentDive.getBuoyUsedCountThisTurn() if currentDive else 0,
			"limitCount": tools.getBuoyLimitPerTurn() if tools else 0,
			"costType": Event36Tool.CostType.DIAMOND,
			"eventData": data,
			"tierData": currentTier,
			"normalTierList": normalTierList,
			"isFreeDive": isFreeDive,
			"active": tools != null and tools.isBuoyArmed(),
		})


static func _getDisplayBetLevel(data: Event36Data) -> Event36BetLevelData:
	var b := data.getCurrentDiveBetLevelInfo()
	return b if b else data.getSelectedBetLevelInfo()


static func _getDisplayTierRewards(data: Event36Data) -> Array:
	var betLevel := _getDisplayBetLevel(data)
	return betLevel.getTierRewards() if betLevel else []


static func _getDisplayNormalTierRewards(data: Event36Data) -> Array:
	var tiers := _getDisplayTierRewards(data)
	return tiers.slice(0, tiers.size() - 1) if tiers.size() > 1 else []


# ──────────────────────── background / current tier movement ────────────────────────

## returns true when the current tier sync is deferred (the chest goes out at the top first)
func _syncBackground(data: Event36Data, onCurrentTierOutsideTop: Callable = Callable()) -> bool:
	if not _layoutBgr:
		return false
	var currentTier := _getCurrentBackgroundTier(data)
	var tierCount := _getBackgroundTierCount(data)
	var shouldAnimate := _shouldAnimateBackground(currentTier, tierCount)
	var fromTier = _lastBackgroundTier
	var duration := _getBackgroundMoveDuration(currentTier) if shouldAnimate else 0.0
	_moveBackgroundToTier(currentTier, tierCount, duration)
	_moveCurrentTierWithBackground(duration, onCurrentTierOutsideTop if shouldAnimate else Callable(), data,
		fromTier, currentTier)
	_lastBackgroundTier = currentTier
	_lastBackgroundTierCount = tierCount
	return shouldAnimate


func _getCurrentBackgroundTier(data: Event36Data) -> int:
	var currentDive := data.getCurrentDive() if data else null
	var currentTier := currentDive.getCurrentTier() if currentDive else 0
	var tierCount := _getBackgroundTierCount(data)
	return maxi(0, mini(currentTier, maxi(0, tierCount - 1)))


static func _getBackgroundTierCount(data: Event36Data) -> int:
	return _getDisplayTierRewards(data).size()


func _shouldAnimateBackground(currentTier: int, tierCount: int) -> bool:
	return _lastBackgroundTier != null and _lastBackgroundTierCount == tierCount and currentTier != _lastBackgroundTier


func _getBackgroundMoveDuration(currentTier: int) -> float:
	var last := int(_lastBackgroundTier)
	var tierDelta := absi(last - currentTier)
	if last > currentTier and tierDelta > 1:
		return minf(BACKGROUND_RESET_MAX_MOVE_DURATION,
			maxf(BACKGROUND_MOVE_DURATION, tierDelta * BACKGROUND_RESET_MOVE_DURATION_PER_TIER))
	return BACKGROUND_MOVE_DURATION


## Godot position of `node` whose anchor point is the Cocos point p of its parent
static func _godotPos(node: Control, p: Vector2) -> Vector2:
	return UIUtils.cocosToLocal(node.get_parent(), p) - node.pivot_offset


func _moveBackgroundToTier(currentTier: int, tierCount: int, duration: float) -> void:
	var targetY := _getBackgroundStartY() + _getBackgroundStepY(tierCount) * currentTier
	var target := _godotPos(_layoutBgr, Vector2(EventUiUtils.getPos(_layoutBgr).x, targetY))
	if _bgrTween:
		_bgrTween.kill()
		_bgrTween = null
	if duration > 0 and is_inside_tree():
		_bgrTween = create_tween()
		_bgrTween.tween_property(_layoutBgr, "position", target, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	_layoutBgr.position = target


func _moveCurrentTierWithBackground(duration: float, onOutsideTop: Callable, data: Event36Data, fromTier,
		toTier: int) -> void:
	if not _currentTier:
		return
	var targetY := _getCurrentTierTargetY()
	var x := EventUiUtils.getPos(_currentTier).x
	var currentTierOriginalPosition := Vector2(x, targetY)
	_stopCurrentTierTween()
	if duration <= 0 or not is_inside_tree():
		_resetShipPosition()
		EventUiUtils.setPos(_currentTier, Vector2(x, targetY))
		if onOutsideTop.is_valid():
			onOutsideTop.call()
		return
	if fromTier != null and int(fromTier) > toTier:
		_moveCurrentTierDownThroughTiers(duration, onOutsideTop, data, int(fromTier), toTier, x, targetY)
		return
	var phase1Duration := duration * CURRENT_TIER_MOVE_PHASE_1_RATIO
	var phase2Duration := duration - phase1Duration
	_moveShipWithCurrentTier(phase1Duration, phase2Duration, currentTierOriginalPosition)
	_currentTierTween = create_tween()
	_currentTierTween.tween_property(_currentTier, "position", _godotPos(_currentTier, Vector2(x, _getCurrentTierOutsideTopY())),
		phase1Duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_currentTierTween.tween_callback(func():
		if onOutsideTop.is_valid():
			onOutsideTop.call()
		EventUiUtils.setPos(_currentTier, Vector2(x, _getCurrentTierOutsideBottomY())))
	_currentTierTween.tween_property(_currentTier, "position", _godotPos(_currentTier, Vector2(x, targetY)),
		phase2Duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _stopCurrentTierTween() -> void:
	if _currentTierTween:
		_currentTierTween.kill()
		_currentTierTween = null


## the dive restarted: the chest climbs back up tier by tier (each tier enters at the top, leaves at the bottom)
func _moveCurrentTierDownThroughTiers(duration: float, onDone: Callable, data: Event36Data, fromTier: int,
		toTier: int, x: float, targetY: float) -> void:
	var outsideTopY := _getCurrentTierOutsideTopY()
	var outsideBottomY := _getCurrentTierOutsideBottomY()
	var tierCount := maxi(1, fromTier - toTier + 1)
	var stepDuration := duration / tierCount
	_moveShipUpForTierReset(duration)
	_currentTierTween = create_tween()
	_currentTierTween.tween_property(_currentTier, "position", _godotPos(_currentTier, Vector2(x, outsideBottomY)),
		stepDuration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for tier in range(fromTier - 1, toTier - 1, -1):
		var tierIndex: int = tier
		_currentTierTween.tween_callback(func():
			_syncCurrentTierByIndex(data, tierIndex)
			EventUiUtils.setPos(_currentTier, Vector2(x, outsideTopY)))
		var last := tierIndex == toTier
		_currentTierTween.tween_property(_currentTier, "position",
			_godotPos(_currentTier, Vector2(x, targetY if last else outsideBottomY)), stepDuration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if last else Tween.EASE_IN_OUT)
	_currentTierTween.tween_callback(func():
		if onDone.is_valid():
			onDone.call())


func _resetShipPosition() -> void:
	if not _holderShip or _shipOriginalPosition == null:
		return
	_stopShipTween()
	_holderShip.position = _shipOriginalPosition


func _stopShipTween() -> void:
	if _shipTween:
		_shipTween.kill()
		_shipTween = null


func _moveShipUpForTierReset(duration: float) -> void:
	if not _holderShip or _shipOriginalPosition == null:
		return
	var offsetY := _getShipResetRiseOffsetY()
	_stopShipTween()
	_holderShip.position = _shipOriginalPosition + Vector2(0, offsetY)  # Cocos y - offset = Godot y + offset
	_shipTween = create_tween()
	_shipTween.tween_property(_holderShip, "position", _shipOriginalPosition, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _getShipResetRiseOffsetY() -> float:
	var parent := _holderShip.get_parent() as Control
	var parentHeight := _getNodeContentHeight(parent if parent else self)
	return maxf(_getCurrentTierVisualHeight(), parentHeight * SHIP_RESET_RISE_OFFSET_PERCENT_Y)


## the ship goes down with the chest, then back to its place
func _moveShipWithCurrentTier(phase1Duration: float, phase2Duration: float, currentTierPosition: Vector2) -> void:
	if not _holderShip or not _currentTier or _shipOriginalPosition == null:
		return
	# both are children of _layoutMain: the chest's Cocos point is the ship's target anchor point
	var target := _godotPos(_holderShip, currentTierPosition)
	_stopShipTween()
	_shipTween = create_tween()
	_shipTween.tween_property(_holderShip, "position", target, phase1Duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_shipTween.tween_property(_holderShip, "position", _shipOriginalPosition, phase2Duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _syncCurrentTierByIndex(data: Event36Data, tierIndex: int) -> void:
	if not _currentTier or not data:
		return
	var tiers := _getDisplayTierRewards(data)
	tierIndex = maxi(0, mini(tierIndex, maxi(0, tiers.size() - 1)))
	var tier: Event36TierData = tiers[tierIndex] if tiers.size() > tierIndex else null
	_currentTier.visible = tier != null
	if tier:
		_syncCurrentTierWidget(_currentTier, tier, data)


func _getCurrentTierTargetY() -> float:
	return _getNodeContentHeight(_currentTier.get_parent() as Control) * CURRENT_TIER_TARGET_PERCENT_Y


func _getCurrentTierOutsideTopY() -> float:
	return _getNodeContentHeight(_currentTier.get_parent() as Control) + _getCurrentTierVisualHeight() * 0.5


func _getCurrentTierOutsideBottomY() -> float:
	return -_getCurrentTierVisualHeight() * 0.5


func _getCurrentTierVisualHeight() -> float:
	var h := _currentTier.size.y if _currentTier else 0.0
	if h > 0 and h != GameUtils.getWinSize(self).y:
		return h
	return _getNodeContentHeight(_currentTier._imgBase if _currentTier else null)


func _getBackgroundStartY() -> float:
	return _getNodeContentHeight(_layoutBgr.get_parent() as Control) * 0.5


func _getBackgroundStepY(tierCount: int) -> float:
	tierCount = maxi(1, tierCount)
	return (_getNodeContentHeight(_imgBgr2) + _getNodeContentHeight(_imgBgr3)) / tierCount


func _getNodeContentHeight(node: Control) -> float:
	if not is_instance_valid(node) or node.size.y <= 0:
		return GameUtils.getWinSize(self).y
	return node.size.y


func _getFirstDisplayTier(data: Event36Data) -> Event36TierData:
	var tiers := _getDisplayTierRewards(data)
	return tiers[0] if tiers.size() > 0 else null


# ──────────────────────── lifecycle ────────────────────────

## onEnter
func _ready() -> void:
	super()
	Event36Manager.getInstance().setPopup(self)
	var E := Event36Constants.Event
	EventBus.addListenerToNode(self, E.UpdateInfo, _onUpdateInfo)
	EventBus.addListenerToNode(self, E.UpdateToken, _onUpdateToken)
	EventBus.addListenerToNode(self, E.PreviewBetLevelChanged, func(_d = null): _onPreviewBetLevelChanged())
	EventBus.addListenerToNode(self, E.SearchCleared, func(_d = null): _onSearchCleared())
	EventBus.addListenerToNode(self, E.ChestOpenStarted, _onChestOpenStarted)
	EventBus.addListenerToNode(self, E.ChestOpenEarnScoreReady, _onChestOpenEarnScoreReady)
	EventBus.addListenerToNode(self, E.ChestOpenFinished, _onChestOpenFinished)
	EventBus.addListenerToNode(self, E.MineDetectorUsed, _onMineDetectorUsed)
	EventBus.addListenerToNode(self, CustomEvent.PROFILE_UPDATED, func(_d = null): _onCurrencyChanged())
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_d = null): _onCurrencyChanged())
	# the stretched layout is laid out in the tree: the saved positions are read again here
	_saveShipOriginalPosition()
	# the percent-sized background grew with the screen: its anchor point (0.5, 0.5) follows the new size (the
	# scene's pivot is the 640x1136 design's; _godotPos places it by its pivot)
	if _layoutBgr:
		_layoutBgr.pivot_offset = _layoutBgr.size * 0.5
	_syncData()
	_checkAndShowPopupRanking(_getData())


func _checkAndShowPopupRanking(data: Event36Data) -> void:
	if _autoRankingPopupChecked:
		return
	if not data or not data.isRanking():
		return
	_autoRankingPopupChecked = true
	showRankingPopup.call_deferred()


func _onUpdateInfo(data = null) -> void:
	var isDiveResponseAnimating := _pendingCurrentTierDiveResponse != null or _isShipDiveResponseAnimating
	_syncData(data if data is Event36Data else null)
	if not isDiveResponseAnimating:
		_recoverShipBrokenOnUpdateInfo()
	if _isExitSurfacePending:
		return
	if _isDiveUiBlocked and not isDiveResponseAnimating:
		_setDiveUiBlocked(false)


func _onUpdateToken(token = null) -> void:
	var t: float = token if (token is float or token is int) else Event36Manager.getInstance().getData().getToken()
	_setTextNumber(_txtToken, t, 7)


func _syncCurrencyHUD() -> void:
	_setTextNumber(_txtGold, _getUserGold(), 7)
	_setTextNumber(_txtDiamond, _getUserDiamond(), 7)
	_setTextNumber(_txtMedal, _getUserMedal(), 7)


func _onCurrencyChanged() -> void:
	_syncCurrencyHUD()
	if _data:
		_syncTools(_data)


func _onPreviewBetLevelChanged() -> void:
	_syncDiveButtons(Event36Manager.getInstance().getData())


func _onSearchCleared() -> void:
	if _currentTier:
		_currentTier.hideSearchImmediately()


func _onMineDetectorUsed(payload = null) -> void:
	var spentToken := Event36Constants.toNumber(payload.get("spentToken", 0)) if payload is Dictionary else 0.0
	if spentToken > 0 and _detectorTool:
		earnGrandPrizeScore(spentToken, Callable(), _detectorTool.getIconNode())
	if _isDiveUiBlocked:
		return
	_playShipAnimationThenIdle(SHIP_ANIM_LIGHT_RADAR)


func _onChestOpenEarnScoreReady(payload = null) -> void:
	var serial := int(payload.get("serial", 0)) if payload is Dictionary else 0
	if serial > 0 and serial == _lastCollectItemsSerial:
		return
	var data := _getData()
	if not _canPlayChestCollectItems(data):
		return
	_lastCollectItemsSerial = serial
	_playChestCollectItems(data)


func _onChestOpenStarted(payload = null) -> void:
	var p: Dictionary = payload if payload is Dictionary else {}
	var data: Event36Data = p.get("eventData") if p.get("eventData") else Event36Manager.getInstance().getData()
	var diveAnimationState: Event36DiveStateData = p.get("diveAnimationState")
	var animationData := _createDiveAnimationData(data, diveAnimationState)
	print("[Event36Dive] Popup ChestOpenStarted serial=", p.get("serial", 0), " payloadBomb=", p.get("isBomb"),
		" outcome=", data.getLastDiveOutcome(), " hasShip=", _ship != null)
	_setDiveUiBlocked(true)
	_pendingCurrentTierDiveResponse = {"serial": int(p.get("serial", 0)), "animationData": animationData,
		"diveAnimationState": diveAnimationState}
	_playCurrentTierDiveResponseOpen(p, animationData, null)
	_playShipDiveResponse(p, animationData)


func _onChestOpenFinished(payload = null) -> void:
	var pending = _pendingCurrentTierDiveResponse
	if pending == null:
		return
	var serial := int(payload.get("serial", 0)) if payload is Dictionary else -1
	if int(pending["serial"]) > 0 and serial != int(pending["serial"]):
		return
	_pendingCurrentTierDiveResponse = null
	var animationData: Event36Data = pending["animationData"]
	if _shouldDeferCurrentTierMoveUntilResultPopup(animationData):
		return
	_isCurrentTierMoveSyncPending = true
	_pendingCurrentTierSyncData = null
	var isCurrentTierSyncDeferred := _syncBackground(animationData, func(): _finishCurrentTierMoveSync(animationData))
	if not isCurrentTierSyncDeferred:
		_finishCurrentTierMoveSync(animationData)


func _shouldDeferCurrentTierMoveUntilResultPopup(data: Event36Data) -> bool:
	var rewards: Array = data.getLastActionRewards() if data else []
	var outcome := data.getLastDiveOutcome() if data else Event36Constants.DiveOutcome.CONTINUE
	return rewards.size() > 0 and outcome != Event36Constants.DiveOutcome.CONTINUE


func _finishCurrentTierMoveSync(animationData: Event36Data) -> void:
	var syncData := _pendingCurrentTierSyncData if _pendingCurrentTierSyncData else animationData
	_isCurrentTierMoveSyncPending = false
	_pendingCurrentTierSyncData = null
	if syncData:
		_syncCurrentTier(syncData)


func _playCurrentTierDiveResponseOpen(payload: Dictionary, animationData: Event36Data, diveAnimationState) -> void:
	if _currentTier:
		_currentTier.playDiveResponseOpen(int(payload.get("serial", 0)), animationData,
			_getDiveAnimationTier(animationData, diveAnimationState),
			_getDiveAnimationNormalTierRewards(animationData, diveAnimationState))


## JS Object.create(data) with getCurrentDive / isDiving overridden
static func _createDiveAnimationData(data: Event36Data, diveState: Event36DiveStateData) -> Event36Data:
	if not data or not diveState:
		return data
	return data.cloneWithDive(diveState)


static func _getDiveAnimationTier(data: Event36Data, diveState) -> Event36TierData:
	if not data or not diveState:
		return null
	return data.getTierRewardInfoForDive(diveState, diveState.getCurrentTier())


static func _getDiveAnimationNormalTierRewards(data: Event36Data, diveState) -> Array:
	if not data:
		return []
	if not diveState or not diveState.hasBetLevelId():
		return _getDisplayNormalTierRewards(data)
	var tiers := data.getTierRewardsByBetLevelId(diveState.getBetLevelId())
	return tiers.slice(0, tiers.size() - 1) if tiers.size() > 1 else []


static func _canPlayChestCollectItems(data: Event36Data) -> bool:
	return data != null and data.getLastDiveOutcome() == Event36Constants.DiveOutcome.CONTINUE


## the pouch flies from the chest to the resource box (or the HUD)
func _playChestCollectItems(data: Event36Data) -> void:
	var itemId := data.getSelectedResourceItemId()
	var amount := _getCurrentDiveRewardAmount(data, itemId)
	var fromPos = _getChestCollectLocalPosition()
	var toPos = _getChestCollectTargetLocalPosition(itemId)
	if not itemId or amount <= 0 or fromPos == null or toPos == null:
		return
	var frames := GameUtils.getAnimFrames(itemId)
	if frames.is_empty():
		frames = [ItemUtils.getItemImage(itemId)]
	var collectAmount := 20
	ActionUtils.collectItems(self, COLLECT_ITEMS_ANIM_NAME + str(itemId), frames, collectAmount, fromPos, toPos,
		Callable(), COLLECT_ITEMS_DURATION, COLLECT_ITEMS_ITEM_SIZE, COLLECT_ITEMS_TARGET_SIZE, Callable(), Callable(),
		0, 100, itemId)  # JS z COLLECT_ITEMS_Z_ORDER (10000): a Godot z_index is at most 4096


func _getChestCollectItemsSpawnAmount(itemId: int, amount: float) -> int:
	if ItemsManager.getInstance().checkItemUseTime(itemId):
		return 1
	if amount <= 0:
		return 0
	if amount < 10:
		return ceili(amount)
	var maxAmount := COLLECT_ITEMS_MAX_GOLD_AMOUNT if itemId == ItemConstants.ITEM_ID.GOLD else COLLECT_ITEMS_MAX_CURRENCY_AMOUNT
	return 10 + floori(sqrt(sqrt(minf(amount, maxAmount))))


func _getCurrentDiveRewardAmount(data: Event36Data, itemId: int) -> float:
	var currentDive := data.getCurrentDive() if data else null
	var pouchItemRewards: Array = currentDive.getPouchItemRewards() if currentDive else []
	var gift := EventGiftData.findGift(pouchItemRewards, itemId)
	if gift:
		return gift.getAmount()
	return _getConvertedCurrentDivePouchValue(data, currentDive, itemId)


func _getChestCollectLocalPosition():
	if not _currentTier:
		return null
	return _worldToCollectLocalPosition(_currentTier.getChestCollectWorldPosition())


func _getChestCollectTargetLocalPosition(itemId: int):
	if _isChestCollectCurrencyItem(itemId):
		var tierRewardPos = _getTierRewardCollectLocalPosition(itemId)
		if tierRewardPos != null:
			return tierRewardPos
	var claimGiftPos = _getClaimGiftCollectLocalPosition(itemId)
	if claimGiftPos != null:
		return claimGiftPos
	if _currentTier:
		var worldPos = _currentTier.getChestCollectTargetWorldPosition(itemId)
		if worldPos != null:
			return _worldToCollectLocalPosition(worldPos)
	return _getTierRewardCollectLocalPosition(itemId)


static func _isChestCollectCurrencyItem(itemId: int) -> bool:
	return itemId in [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEDAL]


func _getClaimGiftCollectLocalPosition(itemId: int):
	var target := getNodeClaimGift(itemId)
	return _worldToCollectLocalPosition(GameUtils.getWorldPosition(target)) if is_instance_valid(target) else null


func _getTierRewardCollectLocalPosition(itemId: int):
	if not _tierRewardBox:
		return null
	return _worldToCollectLocalPosition(_tierRewardBox.getCollectTargetWorldPosition(itemId))


## Cocos world point -> Cocos point in this popup (convertToNodeSpace)
func _worldToCollectLocalPosition(worldPos):
	if worldPos == null:
		return null
	return GameUtils.toNodeSpace(self, worldPos)


# ──────────────────────── ship ────────────────────────

func _playShipDiveResponse(payload: Dictionary, data: Event36Data) -> void:
	var serial := int(payload.get("serial", 0))
	var isBombShield := _isShipBombShieldDiveResponse(payload, data)
	var isBomb := _isShipBombDiveResponse(payload, data)
	var sequence := [{"animation": SHIP_ANIM_OPEN_CHEST, "loop": false}]
	if isBombShield:
		sequence.append({"animation": SHIP_ANIM_BOMB_SHIELD, "loop": false})
		sequence.append({"animation": SHIP_ANIM_SHIELD_DEACTIVE, "loop": false})
		sequence.append({"animation": SHIP_ANIM_IDLE, "loop": true})
	elif isBomb:
		_isShipBroken = true
		sequence.append({"animation": SHIP_ANIM_BOMB, "loop": false})
		sequence.append({"animation": SHIP_ANIM_IDLE_BROKEN, "loop": true})
	else:
		sequence.append({"animation": SHIP_ANIM_IDLE, "loop": true})
	print("[Event36Dive] Ship response serial=", serial, " isBomb=", isBomb, " isBombShield=", isBombShield,
		" sequence=", _formatShipSequenceForLog(sequence))
	_isShipShieldArmed = false
	_isShipDiveResponseAnimating = true
	_playShipSequence(sequence, func():
		_isShipDiveResponseAnimating = false
		_dispatchShipDiveResponseFinished(serial))


func _isShipBombDiveResponse(payload: Dictionary, data: Event36Data = null) -> bool:
	if data == null:
		data = _getData()
	return bool(payload.get("isBomb", false)) or Event36Constants.isBombDiveOutcome(data.getLastDiveOutcome())


func _isShipBombShieldDiveResponse(payload: Dictionary, data: Event36Data = null) -> bool:
	if payload.has("wasBuoyArmed"):
		return bool(payload["wasBuoyArmed"]) and _isShipBombDiveResponse(payload, data)
	return _isShipShieldArmed and _isShipBombDiveResponse(payload, data)


func _recoverShipBrokenOnUpdateInfo() -> void:
	if not _isShipBroken:
		return
	_isShipBroken = false
	_playShipSequence([{"animation": _getShipIdleAnimation(), "loop": true}])


func _dispatchShipDiveResponseFinished(serial: int) -> void:
	EventBus.dispatchCustomEvent(Event36Constants.Event.ShipDiveResponseFinished, {"serial": serial})


func _playShipAnimationThenIdle(anim: String) -> void:
	_playShipSequence([{"animation": anim, "loop": false}, {"animation": _getShipIdleAnimation(), "loop": true}])


func _getShipIdleAnimation() -> String:
	return SHIP_ANIM_SHIELD_IDLE if _isShipShieldArmed else SHIP_ANIM_IDLE


## sequence: [{animation, loop}]: each one-shot step waits for its complete event (or SHIP_ANIM_FALLBACK_DELAY),
## the callback runs once the looping step starts (or the sequence ends)
func _playShipSequence(sequence: Array, callback: Callable = Callable()) -> void:
	if not _ship or sequence.is_empty():
		print("[Event36Dive] Ship sequence skipped hasShip=", _ship != null, " length=", sequence.size())
		if callback.is_valid():
			callback.call()
		return
	var first: Dictionary = sequence[0]
	_shipAnimationToken += 1
	_shipSequenceStepIndex = 0
	_ship.setCompleteListener(Callable())
	if not first["loop"] and sequence.size() > 1:
		_playShipSequenceByComplete(sequence, 0, _shipAnimationToken, callback)
		_setShipAnimation(first["animation"], first["loop"])
		return
	_setShipAnimation(first["animation"], first["loop"])
	_playShipSequenceFallback(sequence, 1, _shipAnimationToken, callback)


func _playShipSequenceByComplete(sequence: Array, index: int, token: int, callback: Callable) -> void:
	_ship.setCompleteListener(func(animName: String):
		if token != _shipAnimationToken or index != _shipSequenceStepIndex:
			return
		if animName != "" and animName != sequence[index]["animation"]:
			return
		_advanceShipSequenceByComplete(sequence, index, token, callback))
	_scheduleShipSequenceCompleteFallback(sequence, index, token, callback)


func _scheduleShipSequenceCompleteFallback(sequence: Array, index: int, token: int, callback: Callable) -> void:
	if not is_inside_tree():
		return
	var t := create_tween()
	t.tween_interval(SHIP_ANIM_FALLBACK_DELAY)
	t.tween_callback(func():
		if token != _shipAnimationToken or index != _shipSequenceStepIndex:
			return
		_advanceShipSequenceByComplete(sequence, index, token, callback))


func _advanceShipSequenceByComplete(sequence: Array, index: int, token: int, callback: Callable) -> void:
	if token != _shipAnimationToken:
		return
	var nextIndex := index + 1
	if nextIndex >= sequence.size():
		if _ship:
			_ship.setCompleteListener(Callable())
		if callback.is_valid():
			callback.call()
		return
	var next: Dictionary = sequence[nextIndex]
	_shipSequenceStepIndex = nextIndex
	if next["loop"]:
		_setShipAnimation(next["animation"], next["loop"])
		if _ship:
			_ship.setCompleteListener(Callable())
		if callback.is_valid():
			callback.call()
		return
	_playShipSequenceByComplete(sequence, nextIndex, token, callback)
	_setShipAnimation(next["animation"], next["loop"])


func _playShipSequenceFallback(sequence: Array, index: int, token: int, callback: Callable) -> void:
	if not _ship or index >= sequence.size() or not is_inside_tree():
		if callback.is_valid():
			callback.call()
		return
	var t := create_tween()
	t.tween_interval(SHIP_ANIM_FALLBACK_DELAY)
	t.tween_callback(func():
		if token != _shipAnimationToken:
			return
		var next: Dictionary = sequence[index]
		_setShipAnimation(next["animation"], next["loop"])
		if next["loop"]:
			if callback.is_valid():
				callback.call()
			return
		_playShipSequenceFallback(sequence, index + 1, token, callback))


func _setShipAnimation(anim: String, loop: bool) -> void:
	if not _ship or anim == "":
		print("[Event36Dive] Ship setAnimation skipped animation=", anim, " hasShip=", _ship != null)
		return
	_resetShipPoseBeforeAnimation(anim)
	_ship.setAnimation(0, anim, loop)
	_setShipTimeScale(anim)


static func _formatShipSequenceForLog(sequence: Array) -> String:
	var parts := []
	for item in sequence:
		parts.append(str(item["animation"]) + ("(loop)" if item["loop"] else ""))
	return ">".join(parts)


func _resetShipPoseBeforeAnimation(anim: String) -> void:
	if not _ship or not _ship.getSprite() or not _shouldResetShipPoseBeforeAnimation(anim):
		return
	_ship.getSprite().get_skeleton().set_to_setup_pose()
	_ship.update(0)


static func _shouldResetShipPoseBeforeAnimation(anim: String) -> bool:
	return anim in [SHIP_ANIM_OPEN_CHEST, SHIP_ANIM_IDLE, SHIP_ANIM_IDLE_BROKEN, SHIP_ANIM_BOMB, SHIP_ANIM_LIGHT_RADAR]


func _setShipTimeScale(anim: String) -> void:
	if _ship:
		_ship.setTimeScale(_getShipAnimationTimeScale(anim))


static func _getShipAnimationTimeScale(anim: String) -> float:
	return 2.0 if anim == SHIP_ANIM_OPEN_CHEST else 1.0


func _setDiveUiBlocked(blocked: bool) -> void:
	_isDiveUiBlocked = blocked
	if _uiBlocker:
		_uiBlocker.visible = _isDiveUiBlocked


## onExit
func _exit_tree() -> void:
	_shipAnimationToken += 1
	_isShipDiveResponseAnimating = false
	_isExitSurfacePending = false
	_pendingCurrentTierDiveResponse = null
	_isCurrentTierMoveSyncPending = false
	_pendingCurrentTierSyncData = null
	_setDiveUiBlocked(false)
	EventBus.removeListenerForNode(self)
	if Event36Manager.getInstance().getPopup() == self:
		Event36Manager.getInstance().setPopup(null)


# ──────────────────────── sub popups ────────────────────────

## a child kept above the layout like addChild(node, z) (siblings re-ordered by z)
func addTopChild(node: Node, z: int) -> void:
	if node.get_parent() != self:
		add_child(node)
	EventUiUtils.setLocalZOrder(node, z)


func showMilestonesPopup() -> void:
	if has_node(MILESTONE_POPUP_NAME):
		return
	var layer := Event36MilestonePopup.new()
	layer.name = MILESTONE_POPUP_NAME
	addTopChild(layer, 100)
	layer.show_popup()


func showRankingPopup() -> void:
	if has_node(RANKING_POPUP_NAME):
		return
	var data := _getData()
	if data.isRanking():
		_autoRankingPopupChecked = true
	var layer := Event36RankingPopup.new()
	if data.isRanking():
		layer.setCloseCallback(func():
			# Ranking can finish opening before the parent fade-in completes.
			_isShowing = false
			_closeWithoutConfirm())
	layer.name = RANKING_POPUP_NAME
	addTopChild(layer, 100)
	layer.show_popup()


func showTutorialPopup() -> void:
	var popup := get_node_or_null(TUTORIAL_POPUP_NAME) as Event36TutorialPopup
	if not popup:
		popup = Event36TutorialPopup.new()
		popup.name = TUTORIAL_POPUP_NAME
		addTopChild(popup, 100)
	popup.show_popup()


func getRankingPopup() -> Node:
	return get_node_or_null(RANKING_POPUP_NAME)


func getMilestonesPopup() -> Node:
	return get_node_or_null(MILESTONE_POPUP_NAME)


func setMilestonesPopup(popup: Node) -> void:
	_milestonesPopup = popup


func getNodeClaimGift(itemId: int) -> Control:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return _imgGold
		ItemConstants.ITEM_ID.GEM:
			return _imgDiamond
		ItemConstants.ITEM_ID.MEDAL:
			return _imgMedal
		ItemConstants.ITEM_ID.EVENT_36_TOKEN:
			return _imgToken
	return _btnInventory


func getInventoryClaimGiftNode() -> Control:
	return _btnInventory


func showItemHintAtNode(itemId: int, autoHide, node: CanvasItem, offsetY: float = 0) -> void:
	_hintDelegate.showItemHintAtNode(itemId, float(autoHide) if autoHide != null else -1.0, node, offsetY)


## the spent tokens as a red "-N" over the token frame
func spentItem(amount: float) -> void:
	if amount <= 0 or not _imgFrameToken:
		return
	var pos := GameUtils.toNodeSpace(self, GameUtils.getWorldPosition(_imgFrameToken))
	var text: TextWithIcon = InteractAni.createEffectReceivedGold(self, -amount, pos, 0, Callable(), 1)
	if text:
		text.setIconScale(0.5)
		text.setColor(Color.RED)
		text.enableOutline(Color.BLACK, 1)
		text.setIcon("event36_token.png")


## fromNode: where the tokens fly from (default the token frame)
func earnGrandPrizeScore(score: float, callback: Callable = Callable(), fromNode: CanvasItem = null) -> void:
	if score <= 0:
		if callback.is_valid():
			callback.call()
		return
	if _grandPrize:
		_grandPrize.collectSpentToken(fromNode if fromNode else _imgFrameToken, score,
			func(): _earnGrandPrizeScoreAfterCollect(score, callback))
		return
	_earnGrandPrizeScoreAfterCollect(score, callback)


func _earnGrandPrizeScoreAfterCollect(score: float, callback: Callable) -> void:
	var grandPrizeData := _grandPrize._grandPrizeData if _grandPrize else null
	if not _grandPrize or not grandPrizeData or not grandPrizeData.getNextMilestone():
		if callback.is_valid():
			callback.call()
		return
	_grandPrize.earnScore(score, callback)


## the top layer the grand prize gifts drop on: dimmed black, takes the touches
func _initClaimGiftLayer() -> void:
	_layoutClaimGift = Control.new()
	_layoutClaimGift.name = "_layoutClaimGift"
	_layoutClaimGift.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layoutClaimGift.mouse_filter = Control.MOUSE_FILTER_STOP
	_layoutClaimGift.visible = false
	add_child(_layoutClaimGift)
	EventUiUtils.setLocalZOrder(_layoutClaimGift, CLAIM_GIFT_LAYER_Z_ORDER)
	# the dim apart: its fade does not fade the gifts
	_layerClaimGiftDim = ColorRect.new()
	_layerClaimGiftDim.color = Color.BLACK
	_layerClaimGiftDim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layerClaimGiftDim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layerClaimGiftDim.modulate.a = 0
	_layoutClaimGift.add_child(_layerClaimGiftDim)


func getClaimGiftLayer() -> Control:
	return _layoutClaimGift


func highLight(_highlighted = null) -> void:
	if not is_instance_valid(_layoutClaimGift):
		return
	_layoutClaimGift.visible = true
	if _dimTween:
		_dimTween.kill()
	_dimTween = _layerClaimGiftDim.create_tween()
	_dimTween.tween_property(_layerClaimGiftDim, "modulate:a", CLAIM_GIFT_DIM_OPACITY / 255.0, CLAIM_GIFT_DIM_FADE_DURATION)


func unHighlight() -> void:
	if not is_instance_valid(_layoutClaimGift):
		return
	var layout := _layoutClaimGift
	if _dimTween:
		_dimTween.kill()
	_dimTween = _layerClaimGiftDim.create_tween()
	_dimTween.tween_property(_layerClaimGiftDim, "modulate:a", 0.0, CLAIM_GIFT_DIM_FADE_DURATION)
	_dimTween.tween_callback(func(): layout.visible = false)


func claimGifts(gifts: Array, callback: Callable = Callable()) -> void:
	var rewards := EventRewardUtils.convertEventGiftDataToRewardItemData(gifts)
	if rewards.size() <= 0:
		if callback.is_valid():
			callback.call()
		return
	RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(rewards), callback)


# ──────────────────────── helpers ────────────────────────

static func _setVisible(node: CanvasItem, v: bool) -> void:
	if is_instance_valid(node):
		node.visible = v


func _setTextNumber(text: Label, value: float, maxChar: int) -> void:
	if not text:
		return
	text.text = _formatNumber(value, maxChar)
	_fitCurrencyText(text)


func _fitCurrencyText(text: Label) -> void:
	if not (text in [_txtDiamond, _txtMedal, _txtGold, _txtToken]):
		return
	LabelStyle.setFontSize(text, CURRENCY_TEXT_DEFAULT_FONT_SIZE)
	text.remove_meta(&"_defaultFontSize")
	TextUtils.fitTextWidth(text, CURRENCY_TEXT_MAX_WIDTH)


static func _formatNumber(value: float, maxChar: int = 7) -> String:
	return MeowUtils.formatNumber(Event36Constants.toNumber(value), maxChar, true)


func _formatSurfaceRewardText(data: Event36Data, currentDive: Event36DiveStateData, itemId: int = 0) -> String:
	if not data or not currentDive:
		return ""
	if not itemId:
		itemId = data.getSelectedResourceItemId()
	var amount := _getSurfaceResourceAmount(data, currentDive, itemId)
	return Localization.text("txt_surface_reward").replace("{amount}", _formatNumber(ceilf(amount), 7)) \
		.replace("{icon}", _getItemImgTag(itemId))


func _getSurfaceResourceAmount(data: Event36Data, currentDive: Event36DiveStateData, itemId: int) -> float:
	var gift := EventGiftData.findGift(currentDive.getPouchItemRewards() if currentDive else [], itemId)
	if gift:
		return gift.getAmount()
	return _getConvertedCurrentDivePouchValue(data, currentDive, itemId)


func _getConvertedCurrentDivePouchValue(data: Event36Data, currentDive: Event36DiveStateData, itemId: int) -> float:
	var pouchValueGold := _getCurrentDivePouchValueGold(data, currentDive)
	if pouchValueGold > 0 and data:
		return data.getDisplayAmountByPouchGold(pouchValueGold, itemId)
	return currentDive.getPouchValue() if currentDive else 0.0


func _getCurrentDivePouchValueGold(data: Event36Data, currentDive: Event36DiveStateData) -> float:
	if not data or not currentDive:
		return 0
	var currentTier := currentDive.getCurrentTier()
	var total := 0.0
	for tier in _getDiveAnimationNormalTierRewards(data, currentDive):
		if tier and tier.getTierIndex() <= currentTier:
			total += tier.getPouchValueGoldOnReach()
	return total


static func _getItemImgTag(itemId: int, s: float = 0.45) -> String:
	return Event36Ui.htmlImage(ItemUtils.getItemImageSmall(itemId), s)


static func _getUserGold() -> float:
	return Event36Constants.toNumber(LobbyModule.getInstance().getMyUserInfo().get("gold", 0))


static func _getUserDiamond() -> float:
	return Event36Constants.toNumber(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0))


static func _getUserMedal() -> float:
	return Event36Constants.toNumber(LobbyModule.getInstance().getMyUserInfo().get("medal", 0))


## fade in 0.5 s
func playShowAnimation(callback: Callable) -> void:
	modulate.a = 0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.5)
	t.tween_callback(callback)


## playAnimHide: fade out 0.5 s, then the profile / inventory refresh
func playHideAnimation(callback: Callable) -> void:
	modulate.a = 1
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.5)
	t.tween_callback(func():
		callback.call()
		sendUpdateProfile())


func sendUpdateProfile() -> void:
	LobbyModule.getInstance().sendUpdateInventory()
	if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
		LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
