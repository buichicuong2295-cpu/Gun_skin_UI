## Event24Popup — ported from src/game/event/event24/view/Event24Popup.js (layout Ccs.Event24Popup)
## (+ ck.CountdownTimer, ck.TableViewDelegate): action quests (ccui.ListView -> vertical ScrollList), the level
## progress, the milestone track (ck.TableView -> horizontal ScrollList with every level), buy pass / claim all.
## Claiming an action flies gold to the inventory icon and action points to the level icon.
## TODO(GĐ3): MemberShip refresh after a membership card.
class_name Event24Popup
extends PopupBehavior

var _actions: Array = []
var _actionWidgets: Array = []
var _milestones: Array = []
var _milestoneWidgets: Array = []
var _currentMilestoneId := -1
var _minClaimedId := 0
var _currentPointValue: float = 0
var _nextPointValue: float = 0
var _lastClaimTime := 0.0
var _expireTime: float = 0
var _ticking := false
var _tickAcc := 0.0
var _hasReceiveMembershipCard := false
var _listAction: ScrollList = null
var _listMilestone: ScrollList = null
var _imgInventory: Control
var _imgIconExp: Control
var _btnBuyTicket: BaseButton
var _btnClaimAll: BaseButton
var _layoutBuyTicket: Control
var _layoutPayTicket: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event24Popup)
	_btnClose = ui("_btnClose")
	_imgInventory = ui("_imgInventory")
	_imgIconExp = ui("_imgIconExp")
	_btnBuyTicket = ui("_btnBuyTicket")
	_btnClaimAll = ui("_btnClaimAll")
	_layoutBuyTicket = ui("_layoutBuyTicket")
	_layoutPayTicket = ui("_layoutPayTicket")
	_initBgr()
	GameUtils.initPressableWidget(_layoutPayTicket, showBuyPopup)
	(ui("_txtHintMilestone") as Label).text = Localization.text("TXT_EVENT24_HINT_COMPLETE_QUEST")
	(ui("_txtTitle") as Label).text = Localization.text("TXT_EVENT24")
	_imgInventory.modulate.a = 0


## the lists need the stretched layout (in the tree)
func _ready() -> void:
	super()
	Event28Widgets.alignCenterChildren(ui("_layoutHintBuy"), 10)
	_initListView()
	_initTableView()
	Event24Manager.getInstance().setLayer(self)
	refreshUI()


func _exit_tree() -> void:
	if Event24Manager.getInstance().getLayer() == self:
		Event24Manager.getInstance().setLayer(null)


## _layoutActions grows up to 5 px under the milestone container
func _initListView() -> void:
	var actions: Control = ui("_layoutActions")
	var container: Control = ui("_layoutMilestoneContainer")
	var top := container.position.y + container.size.y + 5
	var bottom := actions.position.y + actions.size.y
	actions.position.y = top
	actions.size.y = bottom - top
	var holder: Control = ui("_listViewAction")
	if holder is ScrollContainer:
		(holder as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_listAction = ScrollList.new()
	_listAction.separation = 0
	_listAction.item_align = ScrollList.ItemAlign.CENTER
	holder.add_child(_listAction)
	_listAction.position = Vector2.ZERO
	_listAction.size = Vector2(holder.size.x, actions.size.y)


func _initTableView() -> void:
	var sv: ScrollContainer = ui("_tableViewMilestone")
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_listMilestone = ScrollList.new()
	_listMilestone.axis = ScrollList.Axis.HORIZONTAL
	_listMilestone.separation = 0
	_listMilestone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_listMilestone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_listMilestone)


func onTouchEndEvent(sender: Control) -> void:
	match sender:
		_btnClose:
			_onBtnCloseClicked()
		_btnBuyTicket:
			showBuyPopup()
		_btnClaimAll:
			_claimAll()


# ──────────────────────── countdown (ck.CountdownTimer) ────────────────────────

func setExpireTime(seconds: float) -> void:
	_expireTime = seconds
	_ticking = true
	_updateTime()


func _process(dt: float) -> void:
	if not _ticking:
		return
	_tickAcc += dt
	if _tickAcc >= 0.5:
		_tickAcc = 0
		_updateTime()


func _updateTime() -> void:
	var timeLeft := _expireTime - TimeUtil.now()
	if _expireTime < 0 or timeLeft <= 0:
		_ticking = false
		onTimeExpired()
	else:
		(ui("_txtTimeLeft") as Label).text = TimeUtil.formatCountdownTime(timeLeft)


func onTimeExpired() -> void:
	ui("_txtTimeLeft").visible = false
	hide_popup()


# ──────────────────────── sync ────────────────────────

func refreshUI() -> void:
	_syncData()
	_reloadMilestones()
	if _minClaimedId != 0:
		_scrollToMilestone(_minClaimedId - 1, 0)


func _syncData() -> void:
	var data := Event24Manager.getInstance().getData()
	setExpireTime(data.getEXP())
	setMilestones(data.getCurrentActionPoint(), data.getMilestones(), data.getMinClaimedId())
	setActions(data.getActions())
	var isUnlocked := data.getIsUnlockedPass()
	_btnBuyTicket.visible = not isUnlocked
	ui("_imgLock").visible = not isUnlocked
	_layoutPayTicket.mouse_filter = Control.MOUSE_FILTER_IGNORE if isUnlocked else Control.MOUSE_FILTER_STOP
	if isUnlocked:
		EventUiUtils.setX(_btnClaimAll, _layoutBuyTicket.size.x / 2)
	else:
		var pack := ShopModule.getInstance().getMinPackForPrice(ShopConstant.SHOP_TYPE.SHOP_GOLD, data.getUnlockPrice())
		if pack:
			(ui("_txtPriceTicket") as Label).text = pack.getPriceText()


func setMilestones(currentActionPoint: float, milestones: Array, minClaimedId: int) -> void:
	var current: Event24Data.Milestone = null
	for m in milestones:
		if m.getFreeGiftState() == Event24Data.STATUS.Progress:
			current = m
			break
	_currentMilestoneId = -1
	if current:
		_currentMilestoneId = current.getMilestoneId()
		(ui("_txtLevel") as Label).text = str(_currentMilestoneId)
		_setProgress(currentActionPoint, current.getActionPointToFinish())
	else:
		(ui("_txtProgress") as Label).text = Localization.text("txt_done")
		(ui("_progressBarLevel") as Range).value = 100
	_minClaimedId = minClaimedId
	_milestones = milestones


func _setProgress(current: float, maxValue: float) -> void:
	_currentPointValue = current
	_nextPointValue = maxValue
	current = floorf(current)
	(ui("_txtProgress") as Label).text = MeowUtils.formatNumber(current, 13, true) + "/" + MeowUtils.formatNumber(maxValue, 13, true)
	(ui("_progressBarLevel") as Range).value = current / maxValue * 100 if maxValue != 0 else 0.0


## ck.TableView reloadData: one widget per level
func _reloadMilestones() -> void:
	if not _listMilestone:
		return
	if _milestoneWidgets.size() != _milestones.size():
		_listMilestone.clear_items()
		_milestoneWidgets = []
		for i in _milestones.size():
			var cell := Control.new()
			cell.custom_minimum_size = Event24Widgets.MilestoneWidget.SIZE
			cell.size = cell.custom_minimum_size
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			var w := Event24Widgets.MilestoneWidget.create()
			w.setPressCallback(_onPressedMilestone)
			cell.add_child(w)
			w.position = cell.size * 0.5
			_listMilestone.add_item(cell)
			_milestoneWidgets.append(w)
	_updateVisibleCells()


func _updateVisibleCells() -> void:
	for i in _milestoneWidgets.size():
		var data: Event24Data.Milestone = _milestones[i]
		_milestoneWidgets[i].setData(data)
		_milestoneWidgets[i].setFinishState(data.getMilestoneId() < _currentMilestoneId)


func _scrollToMilestone(milestoneId: int, time: float = 0.25) -> void:
	milestoneId = maxi(milestoneId, 0)
	if _listMilestone:
		_listMilestone.scroll_to(milestoneId * Event24Widgets.MilestoneWidget.SIZE.x, time)


func setActions(actions: Array) -> void:
	sortActions(actions)
	_actions = actions
	var hasActionToClaim := false
	for i in actions.size():
		var widget: Event24Widgets.ActionWidget
		if i < _actionWidgets.size():
			widget = _actionWidgets[i]
		else:
			widget = _addActionWidget()
		widget.resetUI()
		widget.setData(actions[i])
		if actions[i].getState() == Event24Data.STATUS.Pass:
			hasActionToClaim = true
	_btnClaimAll.visible = hasActionToClaim
	EventUiUtils.setX(_btnBuyTicket, _layoutBuyTicket.size.x * (0.41 if hasActionToClaim else 0.5))


func _addActionWidget() -> Event24Widgets.ActionWidget:
	var w := Event24Widgets.ActionWidget.create()
	w.setPressCallback(_onPressedAction)
	var cell := Control.new()
	cell.custom_minimum_size = w.getSize()
	cell.size = cell.custom_minimum_size
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_child(w)
	w.position = cell.size * 0.5
	_listAction.add_item(cell)
	_actionWidgets.append(w)
	return w


func _onPressedAction(action: Event24Data.Action) -> void:
	if not action:
		return
	if action.getState() == Event24Data.STATUS.Pass:
		var now := TimeUtil.now()
		if now - _lastClaimTime < 0.15:
			return
		_lastClaimTime = now
		Event24Manager.getInstance().getNetworkHandler().sendClaimActionRequest(action.getActionId())
		return
	Event13Utils.gotoFeature(action.getActionId())
	hide_popup()


## claimed at the bottom, finished at the top, then by progress
static func sortActions(actions: Array) -> Array:
	actions.sort_custom(func(a, b):
		var ca: bool = a.isClaimed()
		var cb: bool = b.isClaimed()
		if ca != cb:
			return cb
		var fa: bool = a.isFinished()
		var fb: bool = b.isFinished()
		if fa != fb:
			return fa
		if a.getPercent() != b.getPercent():
			return a.getPercent() > b.getPercent()
		return a.getMilestoneToFinish() > b.getMilestoneToFinish())
	return actions


func _claimAll() -> void:
	Event24Manager.getInstance().getNetworkHandler().sendClaimActionRequest(-1)


func showBuyPopup() -> void:
	if get_node_or_null("Event24BuyPassPopup"):
		return
	var popup := Event24Popups.BuyPassPopup.create()
	popup.name = "Event24BuyPassPopup"
	add_child(popup)
	popup.show_popup()


func _onPressedMilestone(milestone, milestoneType: int, giftStatus: int) -> void:
	if milestoneType == Event24Data.MILESTONE_TYPE.Pass and not Event24Manager.getInstance().getData().getIsUnlockedPass():
		showBuyPopup()
		return
	if giftStatus == Event24Data.STATUS.Pass:
		Event24Manager.getInstance().getNetworkHandler().sendClaimMilestoneRequest(milestoneType)


func getActionWidgetById(actionId: int) -> Event24Widgets.ActionWidget:
	for w in _actionWidgets:
		if w.getActionId() == actionId:
			return w
	return null


## gold flies to the inventory icon, action points to the level icon
func claimAction(actionId: int, finalGifts: Array) -> void:
	var w := getActionWidgetById(actionId)
	if not is_instance_valid(w):
		return
	var gold := 0.0
	var actionPoint := 0.0
	for g in finalGifts:
		if g.getID() == ItemConstants.ITEM_ID.GOLD:
			gold += g.getAmount()
		elif g.getID() == ItemConstants.ITEM_ID.EVENT24_ACTION_POINT:
			actionPoint += g.getAmount()
	_imgInventory.create_tween().tween_property(_imgInventory, "modulate:a", 1.0, 0.2)
	_collectItem(ItemConstants.ITEM_ID.GOLD, w.getPosGiftCoin(), GameUtils.getWorldPosition(_imgInventory), gold)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	_collectItem(ItemConstants.ITEM_ID.EVENT24_ACTION_POINT, w.getPosGiftToken(), GameUtils.getWorldPosition(_imgIconExp), actionPoint)
	_updateMilestoneFromData()
	setActions(Event24Manager.getInstance().getData().getActions())


## fromPos / toPos: Cocos world points
func _collectItem(itemID: int, fromPos: Vector2, toPos: Vector2, itemAmount: float) -> void:
	var frames := GameUtils.getAnimFrames(itemID)
	var amount := GameUtils._getItemAmountForCollectingAmin(itemID, itemAmount)
	var onFinish := func():
		if not is_instance_valid(self):
			return
		GameUtils.animEarnItem(itemID, itemAmount, self, GameUtils.toNodeSpace(self, toPos), 0, 2)
		_imgInventory.create_tween().tween_property(_imgInventory, "modulate:a", 0.0, 0.2)
	ActionUtils.collectItems(self, "", frames, amount, GameUtils.toNodeSpace(self, fromPos), GameUtils.toNodeSpace(self, toPos),
		Callable(), 1, null, Vector2(50, 50), onFinish, Callable(), 0, 2)


## (_animUpdateMilestone returns right after this in the JS)
func _updateMilestoneFromData() -> void:
	var data := Event24Manager.getInstance().getData()
	setMilestones(data.getCurrentActionPoint(), data.getMilestones(), data.getMinClaimedId())
	_updateVisibleCells()


func claimMilestone(_milestoneType: int, claimedMilestoneId: int, rewards: Array) -> void:
	var data := Event24Manager.getInstance().getData()
	setMilestones(data.getCurrentActionPoint(), data.getMilestones(), data.getMinClaimedId())
	_updateVisibleCells()
	var rewardPopup := Event24Popups.RewardPopup.create()
	var payRewards := [] if data.getIsUnlockedPass() else data.getPayGifts()
	add_child(rewardPopup)
	rewardPopup.setData(claimedMilestoneId, rewards, payRewards, data.getUnlockPrice())
	rewardPopup.show_popup()
	var cards := [ItemConstants.ITEM_ID.MEMBERSHIP_CARD, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN]
	_hasReceiveMembershipCard = rewards.any(func(r): return cards.has(r.getID()))


func hide_popup() -> void:
	super()
	if _hasReceiveMembershipCard and MemberShipModule.getInstance().has_method("sendMemberShipInfoRequest"):
		MemberShipModule.getInstance().call("sendMemberShipInfoRequest")


func claimAll(gifts: Array) -> void:
	setActions(Event24Manager.getInstance().getData().getActions())
	var popup := Event24Popups.ActionRewardPopup.showLayer(gifts, self)
	if popup:
		popup.setImgTokenPos(GameUtils.getWorldPosition(_imgIconExp))
	_updateMilestoneFromData()


func getLayoutPass() -> Control:
	return _layoutPayTicket
