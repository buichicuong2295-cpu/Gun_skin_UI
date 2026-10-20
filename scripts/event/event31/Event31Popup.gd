## Event31Popup — ported from src/game/event/event31/view/Event31Popup.js (layout Ccs.Event31Popup) (+ ItemHintDelegate)
## "build the bridge" event: each turn hammers bridge tiles on the island grid, every built tile throws its gift,
## the gifts fly to the token bar / grand prize / inventory; a bridge from the bottom to the top row finishes the
## map: the character jumps along the shortest path, then the final chest rewards.
## TODO(GĐ3): shop (btnPlusToken), inventory UI.
class_name Event31Popup
extends PopupBehavior

var _cells: Array = []  # Event31Data.CellBuiltData[] of the current turn
var _mapFinishRewards: Array = []  # EventGiftData[]
var _itemsEffect: Array = []  # EffectCollectItemsBuilder[]
var _numItemsCellSpawn := 0
var _numSubToken: float = 0
var _hasClaimBlindBox := false
var _exp: float = -1
var _ticking := false
var _tickAcc := 0.0
var _hintDelegate: ItemHintDelegate = null
var _tip: GuiCallOut = null

var _imgPopup: Control
var _imgBgr: TextureRect
var _panelMap: Control
var _panelTop: Control
var _panelBottom: Control
var _imgBgMap: TextureRect
var _map: Event31Map
var _grandPrize: Event31Views.GrandPrize
var _finalRewards: Event31Parts.Chest
var _mapCost: Event31Parts.MapCost
var _giftDetails: Event31Popups.CellGifts
var _btnHelp: BaseButton
var _btnPlusToken: BaseButton
var _btnExchangeMap: BaseButton
var _btnPlayX1: BaseButton
var _btnPlayAllIn: BaseButton
var _btnInventory: BaseButton
var _btnRanking: Control
var _imgReddotRanking: Control
var _txtRankIndex: Label
var _imgRankStatus: Control
var _imgToken: Control
var _imgTokenBg: Control
var _txtTokenAmount: Label
var _txtRemainTime: Label
var _imgTimer: Control
var _nodeBtnPlay: Control
var _highLightLayer: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event31Popup)
	_initCCS()
	_initBgr(180)
	_localize()
	_hintDelegate = ItemHintDelegate.new(self)


func _initCCS() -> void:
	_imgPopup = ui("_imgPopup")
	_imgBgr = ui("_imgBgr")
	_panelMap = ui("_panelMap")
	_panelTop = ui("_panelTop")
	_panelBottom = ui("_panelBottom")
	_imgBgMap = ui("_imgBgMap")
	_btnHelp = ui("_btnHelp")
	_btnClose = ui("_btnClose")
	_btnPlusToken = ui("_btnPlusToken")
	_btnExchangeMap = ui("_btnExchangeMap")
	_btnPlayX1 = ui("_btnPlayX1")
	_btnPlayAllIn = ui("_btnPlayAllIn")
	_btnInventory = ui("_btnInventory")
	_btnRanking = ui("_btnRanking")
	_imgReddotRanking = ui("_imgReddotRanking")
	_txtRankIndex = ui("_txtRankIndex")
	_imgRankStatus = ui("_imgRankStatus")
	_imgToken = ui("_imgToken")
	_imgTokenBg = ui("_imgTokenBg")
	_txtTokenAmount = ui("_txtTokenAmount")
	_txtRemainTime = ui("_txtRemainTime")
	_imgTimer = ui("_imgTimer")
	_nodeBtnPlay = ui("_nodeBtnPlay")
	_highLightLayer = ui("_highLightLayer")
	_map = Event31Map.adoptFrom(ui("_map"))
	_map.visible = true
	_grandPrize = Event31Views.GrandPrize.adoptFrom(ui("_grandPrize"))
	_grandPrize.setOnClickGiftCallback(onClickGrandPrize)
	_finalRewards = Event31Parts.Chest.new()
	EventUiUtils.adopt(_finalRewards, ui("_finalRewards"))
	_finalRewards._bind()
	_mapCost = Event31Parts.MapCost.new()
	EventUiUtils.adopt(_mapCost, ui("_mapCost"))
	_mapCost.setPressedCallback(_onBtnExchangeMapClicked)
	_giftDetails = Event31Popups.CellGifts.adoptFrom(ui("_giftDetails"))
	_giftDetails.visible = false
	# Cocos: _mapCost / _btnExchangeMap at z -1 under _panelChangeMap, which swallows touches while a turn plays
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgBgr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # Utility.adjustExpansionBackground
	GameUtils.initPressableWidget(_btnRanking, _onBtnRankingClicked)
	_initTip()


func _localize() -> void:
	(ui("_txtChange") as Label).text = Localization.text("txt_exchange")
	(ui("_txtX1") as Label).text = Localization.text("txt_e31_build_1")
	(ui("_txtAllIn") as Label).text = Localization.text("txt_e31_quick_build")
	TextUtils.fitTextWidth(ui("_txtX1"), _btnPlayX1.size.x * 0.95)
	TextUtils.fitTextWidth(ui("_txtAllIn"), _btnPlayAllIn.size.x * 0.95)
	TextUtils.fitTextWidth(ui("_txtChange"), _btnExchangeMap.size.x * 0.95)


func _initTip() -> void:
	_tip = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	_tip.setFontSize(20)
	_tip.setFrameOpacity(255)
	_tip.visible = false
	_imgPopup.add_child(_tip)
	EventUiUtils.setLocalZOrder(_tip, 10)


func _input(event: InputEvent) -> void:
	# EventUtils.onTouched(_tip, false, hideTip): any touch hides a shown tip
	if _tip and _tip.visible and event is InputEventMouseButton and event.pressed:
		hideTip()


## position: Godot coords in _imgPopup
func showTip(p: Vector2, tip: String = "", autoHideTime: float = -1) -> void:
	_tip.setString(tip)
	_tip.position = p
	_tip.setType(GuiCallOut.TYPE_TOP_RIGHT if p.x <= _imgPopup.size.x * 0.5 else GuiCallOut.TYPE_TOP_LEFT)
	_tip.show_callout(autoHideTime)


func hideTip() -> void:
	_tip.hide_callout()


## the map is sized against the stretched panels, only known in the tree
func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.EARN_TOKEN_EVENT, func(_d = null): syncToken())
	EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_OPENING, func(_d = null): _hasClaimBlindBox = true)
	EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_OPENED, func(_d = null): checkFinishMap())
	_syncData()
	Event31Module.getInstance().setPopup(self)
	checkShowChooseMap()
	_checkAndShowPopupRanking.call_deferred()


func _exit_tree() -> void:
	if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
		LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
	var module := Event31Module.getInstance()
	if module.getPopup() == self:
		module.setPopup(null)
	module.refreshReddot()


func onTouchEndEvent(sender: Control) -> void:
	match sender:
		_btnClose:
			_onBtnCloseClicked()
		_btnHelp:
			_onBtnHelpClicked()
		_btnPlusToken:
			PopupManager.showPopupUnavailable()  # TODO(GĐ3): ShopModule.openShop()
		_btnExchangeMap:
			_onBtnExchangeMapClicked()
		_btnPlayX1:
			_onBtnTurnClicked(1)
		_btnPlayAllIn:
			_onBtnTurnClicked(-1)
		_btnInventory:
			if LobbyModule.getInstance().has_method("showInventoryUI"):
				LobbyModule.getInstance().call("showInventoryUI")


func _onBtnExchangeMapClicked() -> void:
	Event31Popups.ChooseMapPopup.showPopup(self)


func _onBtnTurnClicked(x: int) -> void:
	if Event31Module.getInstance().checkAndSendTurnRequest(x):
		lockTurnBtns()


func _onBtnHelpClicked(callback: Callable = Callable()) -> void:
	var tutorialPopup = get_node_or_null("tutorialPopup")
	if not tutorialPopup:
		tutorialPopup = Event31Popups.Tutorial.new()
		tutorialPopup.setHideCallback(callback)
		tutorialPopup.name = "tutorialPopup"
		add_child(tutorialPopup)
		EventUiUtils.setLocalZOrder(tutorialPopup, 11)
	tutorialPopup.show_popup()


func _onBtnRankingClicked() -> void:
	if Event31Data.getInstance().hasRanking():
		showRankingPopup()
	else:
		var p := EventUiUtils.getPos(_btnRanking) + Vector2(_btnRanking.size.x * 0.3, _btnRanking.size.y * 0.3)
		showTip(GameUtils.toLocal(_imgPopup, GameUtils.toWorld(_btnRanking.get_parent(), p)),
			Localization.text("txt_e31_noti_ranking_none"), 5)


# ──────────────────────── sync ────────────────────────

func _syncData() -> void:
	var data := Event31Data.getInstance()
	_syncEXP(data.getEXP())
	syncToken()
	_mapCost.setInfo(data.getCurrentMapConfig())
	_syncMap()
	if data.getGrandPrize():
		_grandPrize.setInfo(data.getGrandPrize())
	_syncCurrentMap()
	updateReddot()
	updateRankStatus()
	unlockTurnBtns()


func syncToken() -> void:
	setToken(Event31Data.getInstance().getToken())


func loadBg() -> void:
	var mapConfig := Event31Data.getInstance().getCurrentMapConfig()
	if mapConfig:
		_imgBgr.texture = ResMgr.getTexture(mapConfig.getBgImg())


func _syncMap() -> void:
	var map := Event31Data.getInstance().getMapData()
	if not _map or map.is_empty():
		return
	var win := GameUtils.getWinSize(self)
	var totalH := _panelMap.size.y + _panelTop.size.y + _panelBottom.size.y
	if totalH > win.y:  # the map panel gives up the missing height (kept centred)
		var d := (totalH - win.y) * 0.5
		_panelMap.offset_top += d
		_panelMap.offset_bottom -= d
		_panelMap.pivot_offset = _panelMap.size * 0.5
	_map.setMapContentSize(_panelMap.size)
	var nRow := map.size()
	var wh: float = mini(roundi(_panelMap.size.y / nRow), roundi(_panelMap.size.x / nRow))
	EventUiUtils.setPos(_map, GameUtils.toNodeSpace(_imgPopup, GameUtils.getWorldPosition(_panelMap)))
	_map.setMap(map, Vector2(wh, wh))
	_imgBgMap.size = Vector2(_panelMap.size.x, _panelMap.size.y * 1.3075)
	_imgBgMap.pivot_offset = _imgBgMap.size * 0.5
	EventUiUtils.setPos(_imgBgMap, EventUiUtils.getPos(_map))
	var mapInfo := Event31Data.getInstance().getCurrentMapConfig()
	if mapInfo:
		_imgBgMap.texture = ResMgr.getTexture(mapInfo.getBgImg2())  # reloadImageTextureWithOldSize


func _syncCurrentMap() -> void:
	var curMap := Event31Data.getInstance().getCurrentMapConfig()
	if not curMap:
		return
	loadBg()
	_mapCost.setInfo(curMap)
	_finalRewards.setPressedItem(func(itemID: int): _hintDelegate.showItemHintAtNode(itemID, 3.0, _finalRewards))
	_finalRewards.setInfo(curMap.getSelectedFinalRewards())
	_finalRewards.setVisibleBtnChange(true)
	_finalRewards.setPressedChange(func(): Event31Popups.ChooseChestPopup.showPopup(self))


func _syncEXP(exp: float) -> void:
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
	else:
		_txtRemainTime.text = TimeUtil.formatCountdownTime(remainTime)
		TextUtils.fitTextWidth(_txtRemainTime, 111)


func setCost(_cost: float) -> void:
	pass


func setToken(token: float) -> void:
	_txtTokenAmount.text = MeowUtils.formatNumber(token, 9, true)
	TextUtils.fitTextWidth(_txtTokenAmount, 150)


func spentToken(amount: float) -> void:
	if amount <= 0:
		return
	var pos := GameUtils.toNodeSpace(self, GameUtils.getWorldPosition(_imgToken))
	var text: TextWithIcon = InteractAni.createEffectReceivedGold(self, -amount, pos, 0, Callable(), 0.5)
	if text:
		text.setColor(Color.RED)
		text.enableOutline(Color.BLACK, 1)
		text._icon.texture = ResMgr.getTexture("e31_token.png")  # setIcon
		if text._icon.texture:
			text._icon.size = text._icon.texture.get_size()
			text._icon.pivot_offset = text._icon.size * 0.5
		text._alignCenterText()


# ──────────────────────── turn ────────────────────────

## cells: Event31Data.CellBuiltData[], mapFinishRewards: EventGiftData[]
func turnResponse(cells: Array, mapFinishRewards: Array) -> void:
	_cells = cells
	_mapFinishRewards = mapFinishRewards
	_numItemsCellSpawn = 0
	_itemsEffect = []
	_numSubToken = 0
	if _map:
		_map.opens(cells)


## item: EventGiftData, position: Cocos world point of the cell
func cellSpawnItems(item, position: Vector2) -> void:
	var itemsEffect := EffectCollectItemsBuilder.create()
	itemsEffect.setScale(0.8)
	itemsEffect.setParent(self)
	itemsEffect.setItemInfo(item.getID(), item.getAmount())
	itemsEffect.setZOrder(100)
	itemsEffect.setPositionFrom(position)
	itemsEffect.setPositionTo(position)
	itemsEffect.playEffectThrow()
	_itemsEffect.append(itemsEffect)
	_numItemsCellSpawn += 1
	if _numItemsCellSpawn >= _cells.size():
		_numItemsCellSpawn = _cells.size()
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(self):
				collectAllItems())


func collectAllItems() -> void:
	for itemsEffect in _itemsEffect:
		var itemId: int = itemsEffect.getItemID()
		var itemAmount: float = itemsEffect.getItemAmount()
		var posTo := GameUtils.getWorldPosition(getNodeClaimGift(itemId))
		itemsEffect.setPositionTo(posTo)
		itemsEffect.setFinishCallback(func():
			if not is_instance_valid(self):
				return
			if itemId == ItemConstants.ITEM_ID.EVENT_31_SUB_TOKEN:
				_numSubToken += itemAmount
			else:
				GameUtils.animEarnItem(itemId, itemAmount, self, GameUtils.toNodeSpace(self, posTo))
			finishedCollectItem())
		itemsEffect.clearItem(true)
		itemsEffect.play()
	_itemsEffect = []


func finishedCollectItem() -> void:
	_numItemsCellSpawn -= 1
	if _numItemsCellSpawn <= 0:
		_numItemsCellSpawn = 0
		if _numSubToken > 0:
			earnSubToken(_numSubToken, finishCollectMilestone)
		else:
			finishCollectMilestone()


func earnSubToken(amount: float, callback: Callable) -> void:
	if _grandPrize and amount > 0:
		_grandPrize.earnScore(amount, callback)
	elif callback.is_valid():
		callback.call()


func finishCollectMilestone() -> void:
	if not _hasClaimBlindBox:
		checkFinishMap()


func checkFinishMap() -> void:
	_hasClaimBlindBox = false
	if _mapFinishRewards.size() > 0:
		playEffectFinishMap()
	else:
		unlockTurnBtns()


func playEffectFinishMap() -> void:
	var path := Event31Module.shortestPathBottomToTop(Event31Data.getInstance().getMapData())
	if path.is_empty():
		return
	_map.playEffectFinish(path, playPopupFinishMap)


func playPopupFinishMap() -> void:
	var callback := func():
		var eventData := Event31Data.getInstance()
		var maxMap := eventData.getMaxMapCanPlay(eventData.getToken() / 15)
		var curMap := eventData.getCurrentMapConfig()
		if maxMap and curMap and maxMap.getCost() != curMap.getCost():
			eventData.resetCells()
			var popup := Event31Popups.ChooseMapPopup.showPopup(self)
			if popup:
				popup.setHideCallback(resetMap)
		else:
			resetMap()
	var items := EventRewardUtils.convertEventGiftDataToRewardItemData(_mapFinishRewards)
	Event31Popups.RewardLayer.showLayer(EventRewardUtils.collapseGifts(items), self, callback)
	_mapFinishRewards = []


func resetMap() -> void:
	if not is_instance_valid(self):
		return
	Event31Data.getInstance().resetCells()
	_syncMap()
	unlockTurnBtns()


func _setChangeMapLocked(locked: bool) -> void:
	var f := Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	_btnExchangeMap.mouse_filter = f
	var container: Control = _mapCost._nodes.get("_panelContainer")
	if container:
		container.mouse_filter = f


func lockTurnBtns() -> void:
	_btnPlayX1.disabled = true
	_btnPlayAllIn.disabled = true
	_setChangeMapLocked(true)


func unlockTurnBtns() -> void:
	_btnPlayX1.disabled = false
	_btnPlayAllIn.disabled = false
	_setChangeMapLocked(false)


func highLight(nodes: Array) -> void:
	for node in [_grandPrize, _map]:
		if node:
			EventUiUtils.setLocalZOrder(node, 0)
	for node in nodes:
		if node:
			EventUiUtils.setLocalZOrder(node, 2)
	_highLightLayer.visible = true
	EventUiUtils.setLocalZOrder(_highLightLayer, 1)


func unHighlight() -> void:
	_highLightLayer.visible = false


func checkShowChooseMap() -> bool:
	var key := "Event31_choose_map_" + str(EventRankingData._myUserId())
	if not UserData.getBoolFromKey(key, false):
		UserData.setBoolFromKey(key, true)
		Event31Popups.ChooseMapPopup.showPopup(self)
		return true
	return false


func checkShowTutorial() -> bool:
	var key := "Event31_Tut_" + str(EventRankingData._myUserId())
	if not UserData.getBoolFromKey(key, false):
		UserData.setBoolFromKey(key, true)
		_onBtnHelpClicked()
		return true
	return false


func getNodeClaimGift(itemId: int) -> Control:
	match itemId:
		ItemConstants.ITEM_ID.EVENT_31_SUB_TOKEN:
			return _grandPrize.getNodeClaimToken()
		ItemConstants.ITEM_ID.EVENT_31_TOKEN:
			return _imgToken
	return _btnInventory


## gifts: EventGiftData[]
func claimGifts(gifts: Array, callback: Callable):
	var items := EventRewardUtils.collapseGifts(EventRewardUtils.convertEventGiftDataToRewardItemData(gifts))
	_hasClaimBlindBox = false
	for it in items:
		if ItemsManager.getInstance().checkItemGroup(it.getID(), ItemConstants.GROUP.BLIND_BOX):
			_hasClaimBlindBox = true
			break
	return Event31Popups.RewardLayer.showLayer(EventRewardUtils.collapseGifts(items), self, callback)


func updateReddot() -> void:
	_imgReddotRanking.visible = Event31Data.getInstance().hasReward()


func updateRankStatus() -> void:
	var data := Event31Data.getInstance()
	var myRankIndex := data.getMyRankIndex()
	var icon := data.getIconRankStatus()
	_txtRankIndex.text = str(myRankIndex)
	_txtRankIndex.visible = myRankIndex > 0
	_imgRankStatus.visible = icon != ""
	if icon != "":
		Utility.reloadImageTexture(_imgRankStatus, icon)


func showRankingPopup() -> void:
	Event31Module.getInstance().showRankingPopup()
	Event31NetworkHandler.getInstance().sendEvent31RankingInfoRequest()


func _checkAndShowPopupRanking() -> void:
	var data := Event31Data.getInstance()
	if data.isRanking() and data.hasRanking():
		_hideUI()
		Event31Module.getInstance().showRankingPopup()


func _hideUI() -> void:
	for n in [_btnHelp, _btnClose, _btnRanking, _btnInventory, _map, _nodeBtnPlay, _imgTimer, _imgTokenBg, _grandPrize]:
		n.visible = false


func showMilestonesPopup() -> void:
	if has_node("milestone_popup"):
		return
	var layer := Event31Views.MilestonePopup.new()
	layer.name = "milestone_popup"
	add_child(layer)
	EventUiUtils.setLocalZOrder(layer, 100)
	layer.show_popup()


func getMilestonesPopup() -> Node:
	return get_node_or_null("milestone_popup")


func onClickGrandPrize(node: Control, itemId: int) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, 20)


func showItemHintAtNode(itemId: int, autoHide: float, node: CanvasItem, offsetY: float = 0) -> void:
	_hintDelegate.showItemHintAtNode(itemId, autoHide, node, offsetY)


func changeMapResponse() -> void:
	if _map:
		_map.changeMap()
	_syncCurrentMap()


func changeRewardFinalResponse() -> void:
	_syncCurrentMap()


## position: Cocos world point of the cell, cellBuiltData: null for a cell not built yet
func showPopupGift(position: Vector2, cellBuiltData) -> void:
	var p := GameUtils.toNodeSpace(_imgPopup, position)
	EventUiUtils.setPos(_giftDetails, p)
	if cellBuiltData:
		_giftDetails.setCellState(Event31Data.CELL_STATE.UNLOCKED)
		_giftDetails.setGifts(cellBuiltData.getGifts())
	else:
		var mapInfo := Event31Data.getInstance().getCurrentMapConfig()
		_giftDetails.setCellState(Event31Data.CELL_STATE.LOCK)
		_giftDetails.setGifts(mapInfo.getCellGifts() if mapInfo else [])
	_giftDetails.setAlign(0 if p.x <= _imgPopup.size.x * 0.5 else 1)
	_giftDetails.show_popup()
