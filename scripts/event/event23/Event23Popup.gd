## Event23Popup — ported from src/game/event/event23/view/Event23Popup.js (+ Event23PopupBehavior.js, ItemHintDelegate;
## layout Res.ccs_event_event23_EventPopup). The day tabs (ListView -> horizontal ScrollList), the actions of the
## selected day (ListView -> vertical ScrollList; claimed at the bottom, finished at the top), the action point bar
## with the next milestone's gifts (tap: claim, or the "need more" hint), claim all.
## Kept when hidden (setKeepOnHide): Event23Manager.showPopup shows it again on the current day.
class_name Event23Popup
extends PopupBehavior

const DAY_GAP := 0.0

var _listMilestoneSlot: Array = []
var _isShowHint := false
var _isMaxGift := false
var _selectedDayIndex := 0
var _daySelectors: Array = []  # Event23Widgets.DaySelectorItem[]
var _actions: Array = []
var _actionWidgets: Array = []  # Event23Widgets.ActionWidget[]
var _imgArrowClaimX := 0.0
var _arrowTween: Tween = null
var _hintTween: Tween = null
var _hintTimerGen := 0
var _hintDelegate: ItemHintDelegate = null
var _listMilestone: ScrollList = null
var _listDays: ScrollList = null

var _imgPopup: Control
var _imgTitle: Control
var _listViewMilestone: Control
var _listViewDaySelector: Control
var _imgBarDaySelector: Control
var _imgBaseBottom: Control
var _progressBar: Range
var _imgToken: Control
var _gift: Control
var _txtProgress: Label
var _imgArrowClaim: Control
var _txtClaim: Label
var _nodeHintAp: Control
var _txtHintAP: Label
var _txtAP: Label
var _txtMax: Label
var _btnClaimAll: BaseButton
var _txtClaimAll: Label


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.ccs_event_event23_EventPopup)
	_imgPopup = ui("_imgPopup")
	_imgTitle = ui("_imgTitle")
	_listViewMilestone = ui("_listViewMilestone")
	_listViewDaySelector = ui("_listViewDaySelector")
	_imgBarDaySelector = ui("_imgBarDaySelector")
	_imgBaseBottom = ui("_imgBaseBottom")
	_progressBar = ui("_progressBar")
	_imgToken = ui("_imgToken")
	_gift = ui("_gift")
	_txtProgress = ui("_txtProgress")
	_imgArrowClaim = ui("_imgArrowClaim")
	_txtClaim = ui("_txtClaim")
	_nodeHintAp = ui("_nodeHintAp")
	_txtHintAP = ui("_txtHintAP")
	_txtAP = ui("_txtAP")
	_txtMax = ui("_txtMax")
	_btnClaimAll = ui("_btnClaimAll")
	_txtClaimAll = ui("_txtClaimAll")
	_btnClose = ui("_btnClose")
	_initPopup()
	_hintDelegate = ItemHintDelegate.new(self)
	_localize()
	setKeepOnHide(true)
	_btnClaimAll.pressed.connect(_onBtnClaimAllClicked)
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgBaseBottom.mouse_filter = Control.MOUSE_FILTER_STOP
	_nodeHintAp.visible = false


## Event23PopupBehavior._localize + the claim all text
func _localize() -> void:
	_txtHintAP.text = Localization.text("txt_need_more") + ":"
	_txtClaim.text = Localization.text("TXT_CLAIM")
	TextUtils.fitTextWidth(_txtClaim, _imgArrowClaim.size.x - 10)
	Utility.reloadImageTexture(_imgTitle, "title_event13.png")
	_txtClaimAll.text = Localization.text("txt_claim_all")


## onEnterTransitionDidFinish: the lists (the layout is resolved in the tree), the data
func _ready() -> void:
	super()
	_imgArrowClaimX = _imgArrowClaim.position.x
	_initLists()
	syncData()
	Event23Manager.getInstance().setLayer(self)


func _exit_tree() -> void:
	if Event23Manager.getInstance().getLayer() == self:
		Event23Manager.getInstance().setLayer(null)


func _initLists() -> void:
	_listMilestone = ScrollList.new()
	_listMilestone.separation = 0
	_listMilestone.item_align = ScrollList.ItemAlign.CENTER
	_listMilestone.size = _listViewMilestone.size
	_listViewMilestone.add_child(_listMilestone)
	_listDays = ScrollList.new()
	_listDays.axis = ScrollList.Axis.HORIZONTAL
	_listDays.separation = DAY_GAP
	_listDays.size = _listViewDaySelector.size
	_listViewDaySelector.add_child(_listDays)


func _onShowDone() -> void:
	super()
	var t := create_tween()
	t.tween_interval(0.2)
	t.tween_callback(func(): scrollToDay(Event23Manager.getInstance().getData().getCurrentDayIndex()))


func syncData() -> void:
	var eventData := Event23Manager.getInstance().getData()
	updateMilestone(eventData)
	var currentDayIndex := eventData.getCurrentDayIndex()
	createDaySelectors(eventData.getDays(), currentDayIndex)
	showDayActions(currentDayIndex)
	setBtnClaimAllVisible(eventData.hasReddot())


func resetSelectedDay() -> void:
	var currentDayIndex := Event23Manager.getInstance().getData().getCurrentDayIndex()
	_selectedDayIndex = currentDayIndex
	for s in _daySelectors:
		s.setSelected(false)
	if currentDayIndex >= 0 and currentDayIndex < _daySelectors.size():
		_daySelectors[currentDayIndex].setSelected(true)


func refreshUI() -> void:
	if not is_inside_tree():
		return
	updateMilestone(Event23Manager.getInstance().getData())
	showDayActions(_selectedDayIndex)
	updateRedDot()


func _onItemTouched(sender: Control, _type: int) -> void:
	_onBtnGiftClicked(sender)


## the action point bar: the next milestone's gifts, the progress, the claim arrow (MAX once all are claimed)
func updateMilestone(eventData: Event23Data) -> void:
	if not eventData or not is_instance_valid(self):
		return
	var currentMilestone := eventData.getCurrentMilestone()
	_isMaxGift = currentMilestone == null
	_txtMax.visible = _isMaxGift
	_gift.visible = not _isMaxGift
	if _isMaxGift:
		_txtProgress.visible = false
		_progressBar.value = 100
		_imgArrowClaim.visible = false
		return
	for c in _gift.get_children():
		c.queue_free()
	var rewards := currentMilestone.getMilestoneGifts()
	for i in rewards.size():
		if not rewards[i]:
			continue
		var cell := ItemCell.create()
		cell.name = "itemWidget"
		cell.scale = Vector2(0.7, 0.7)
		_gift.add_child(cell)
		cell.setAlignVerticalCenter()
		cell.setTxtAmountFontSize(33)
		cell.setID(rewards[i].getID())
		cell.setAmount(rewards[i].getAmount())
		cell.setItemTouchCallback(true, _onItemTouched)
		# anchor (0, 0.5) at x = width * i * 0.58
		var w := cell.getContentSize().x
		EventUiUtils.setPos(cell, Vector2(w * i * 0.58 + w * 0.7 * 0.5, 0))
	var currentAP := eventData.getCurrentActionPoint()
	var nextAP := currentMilestone.getActionPointToFinish()
	_txtAP.text = str(int(nextAP - currentAP))
	_progressBar.value = currentAP / nextAP * 100 if nextAP != 0 else 0.0
	_txtProgress.text = MeowUtils.formatNumber(currentAP, 7, true) + "/" + MeowUtils.formatNumber(nextAP, 7, true)
	if currentAP >= nextAP and not _isMaxGift:
		_showArrow()
	else:
		_imgArrowClaim.visible = false


## one tab per day ("01", "02"...); locked after today; a single day hides the tabs
func createDaySelectors(days: Array, currentDayIndex: int) -> void:
	_listDays.clear_items()
	_daySelectors = []
	for dayIndex in days:
		var item := Event23Widgets.DaySelectorItem.create()
		var dayNumber: int = dayIndex + 1
		item.setIsLock(dayIndex > currentDayIndex)
		item.setSelected(false)
		item.setData(dayIndex, ("0%d" % dayNumber) if dayNumber < 10 else str(dayNumber), false)
		item.refreshReddot()
		item.setPressCallback(func(_s): onSelectDay(dayIndex))
		var cell := Control.new()
		cell.custom_minimum_size = item.getSize()
		cell.size = cell.custom_minimum_size
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.add_child(item)
		item.position = Vector2(cell.size.x * 0.5, 0)  # origin = top centre
		_listDays.add_item(cell)
		_daySelectors.append(item)
	if days.size() <= 1:
		_hideDaySelector()


## the action list grows down to the bottom base
func _hideDaySelector() -> void:
	_listViewDaySelector.visible = false
	_imgBarDaySelector.visible = false
	var top := _listViewMilestone.position.y
	var bottom := _imgBaseBottom.position.y
	_listViewMilestone.size.y = bottom - top
	_listMilestone.size = _listViewMilestone.size


func onSelectDay(dayIndex: int) -> void:
	showDayActions(dayIndex)


func showDayActions(day: int) -> void:
	if _selectedDayIndex >= 0 and _selectedDayIndex < _daySelectors.size():
		_daySelectors[_selectedDayIndex].setSelected(false)
	_selectedDayIndex = day
	if day >= 0 and day < _daySelectors.size():
		_daySelectors[day].setSelected(true)
	_setActions(Event23Manager.getInstance().getData().getActionsByDay(day), day)


func setBtnClaimAllVisible(v: bool) -> void:
	_btnClaimAll.visible = v


## widgets reused in order, one per action of the day
func _setActions(actions: Array, dayIndex: int) -> void:
	sortActions(actions, dayIndex)
	_actions = actions
	var currentDayIndex := Event23Manager.getInstance().getData().getCurrentDayIndex()
	var widgets := _actionWidgets.duplicate()
	for w in widgets:  # (the cleared cells are freed with their children)
		if w.get_parent():
			w.get_parent().remove_child(w)
	_listMilestone.clear_items()
	_actionWidgets = []
	for i in actions.size():
		var widget: Event23Widgets.ActionWidget = widgets[i] if i < widgets.size() else _addActionWidget()
		_actionWidgets.append(widget)
		widget.resetUI()
		var cell := Control.new()
		cell.custom_minimum_size = widget.getSize()
		cell.size = cell.custom_minimum_size
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.add_child(widget)
		widget.position = cell.size * 0.5
		_listMilestone.add_item(cell)
		widget.setData(actions[i], dayIndex, dayIndex > currentDayIndex)
	for i in range(actions.size(), widgets.size()):
		widgets[i].queue_free()


func _addActionWidget() -> Event23Widgets.ActionWidget:
	var w := Event23Widgets.ActionWidget.create()
	w.setPressCallback(_onPressedAction)
	return w


## a finished action is claimed, otherwise the button goes to the feature
func _onPressedAction(action: Event23Data.Action) -> void:
	if not action:
		return
	var actionID := action.getActionId()
	if action.getState(_selectedDayIndex) == Event23Data.QUEST_STATUS.Pass:
		Event23Manager.getInstance().getNetworkHandler().sendClaimRequest(Event23Data.CLAIM_TYPE.Quest, actionID, _selectedDayIndex)
		return
	EventActionUtils.gotoFeature(actionID)  # Event23PopupBehavior.goto
	hide_popup()


## claimed at the bottom, finished at the top, then by progress, then by the goal
static func sortActions(actions: Array, dayIndex: int) -> Array:
	actions.sort_custom(func(a, b):
		var ca: bool = a.isClaimed(dayIndex)
		var cb: bool = b.isClaimed(dayIndex)
		if ca != cb:
			return cb
		var fa: bool = a.isFinished(dayIndex)
		var fb: bool = b.isFinished(dayIndex)
		if fa != fb:
			return fa
		var pd: float = b.getPercent(dayIndex) - a.getPercent(dayIndex)
		if pd != 0:
			return pd < 0
		return b.getMilestoneToFinish(dayIndex) < a.getMilestoneToFinish(dayIndex))
	return actions


## the milestone gifts: claim when reachable, else the "need more" hint and the item hint (4 s)
func _onBtnGiftClicked(sender: Control) -> void:
	var eventManager := Event23Manager.getInstance()
	if eventManager.getData().canClaimChestActionPoint():
		sender.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eventManager.getNetworkHandler().sendClaimRequest(Event23Data.CLAIM_TYPE.Milestone)
		return
	if not _isShowHint:
		_showHintAP()
		_hintTimerGen += 1
		var gen := _hintTimerGen
		get_tree().create_timer(4).timeout.connect(func():
			if is_instance_valid(self) and gen == _hintTimerGen:
				_hideHintAP())
		_hintDelegate.showItemHintAtNode(int(sender.get_meta(&"id", 0)), 4, sender, 50)
		var hint := _hintDelegate.getHint()
		if hint:
			hint.top()
	else:
		_hintTimerGen += 1
		_hideHintAP()
		_hintDelegate.hideItemHint()


func _showHintAP() -> void:
	_isShowHint = true
	_nodeHintAp.visible = true
	if _hintTween and _hintTween.is_valid():
		_hintTween.kill()
	TextUtils.fitTextWidth(_txtAP, 32)
	_nodeHintAp.scale = Vector2(0.1, 0.1)
	_nodeHintAp.modulate.a = 100 / 255.0
	_hintTween = _nodeHintAp.create_tween()
	_hintTween.tween_property(_nodeHintAp, "scale", Vector2(1.2, 1.2), 0.2)
	_hintTween.tween_property(_nodeHintAp, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hintTween.parallel().tween_property(_nodeHintAp, "modulate:a", 1.0, 0.4)


func _hideHintAP() -> void:
	_isShowHint = false
	if _hintTween and _hintTween.is_valid():
		_hintTween.kill()
	_hintTween = _nodeHintAp.create_tween()
	_hintTween.tween_property(_nodeHintAp, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hintTween.parallel().tween_property(_nodeHintAp, "modulate:a", 0.0, 0.4)


## the claim arrow points right and back (ActionUtils.pointHorizontal 0.4 s, 20 px)
func _showArrow() -> void:
	_imgArrowClaim.visible = true
	if _arrowTween and _arrowTween.is_valid():
		_arrowTween.kill()
	_imgArrowClaim.position.x = _imgArrowClaimX
	_arrowTween = _imgArrowClaim.create_tween().set_loops()
	_arrowTween.tween_property(_imgArrowClaim, "position:x", _imgArrowClaimX + 20, 0.4)
	_arrowTween.tween_property(_imgArrowClaim, "position:x", _imgArrowClaimX, 0.4)


## UIUtils.scrollListViewToIndex(list, dayIndex - 2, 0.2)
func scrollToDay(dayIndex: int) -> void:
	if not _listDays or _daySelectors.is_empty():
		return
	var index := maxi(dayIndex - 2, 0)
	_listDays.scroll_to(index * _daySelectors[0].getSize().x, 0.2)


func getActionWidgetById(actionId: int) -> Event23Widgets.ActionWidget:
	for w in _actionWidgets:
		if w.getActionId() == actionId:
			return w
	return null


## the lobby gold icon (MenuLayer.getImageGold), (0, 0) out of the lobby
func _lobbyGoldPos() -> Vector2:
	var lobby = ScreenMgr.getCurrScreen()
	if lobby is BaseNode and lobby.hasUi("_imgIconGold"):
		return GameUtils.getWorldPosition(lobby.ui("_imgIconGold"))
	return Vector2.ZERO


func _lobbyInventoryPos() -> Vector2:
	var lobby = ScreenMgr.getCurrScreen()
	if lobby is BaseNode and lobby.hasUi("_btnInventory"):
		return GameUtils.getWorldPosition(lobby.ui("_btnInventory"))
	return Vector2.ZERO


## gold to the lobby gold, action points to the bar's token
func claimAction(actionId: int, dayIndex: int, gifts: Array) -> void:
	if dayIndex != _selectedDayIndex:
		return
	var w := getActionWidgetById(actionId)
	if not w:
		return
	var fromPosArr := [w.getPosGiftCoin(), w.getPosGiftToken()]
	var desPosArr := [_lobbyGoldPos(), GameUtils.getWorldPosition(_imgToken)]
	for i in 2:
		if i < gifts.size() and gifts[i]:
			collectItem(gifts[i].getID(), fromPosArr[i], desPosArr[i], gifts[i].getAmount(), 0)
	_setActions(_actions, dayIndex)
	updateRedDot()


## the milestone gifts: gold to the lobby gold, the others to the inventory, 0.5 s apart
func claimMilestone(gifts: Array) -> void:
	var fromPos := GameUtils.getWorldPosition(_gift)
	var delay := 0.0
	for gift in gifts:
		var toPos := _lobbyGoldPos() if gift.getID() == ItemConstants.ITEM_ID.GOLD else _lobbyInventoryPos()
		collectItem(gift.getID(), fromPos, toPos, gift.getAmount(), delay)
		delay += 0.5
	updateRedDot()


func updateRedDot() -> void:
	setBtnClaimAllVisible(Event23Manager.getInstance().getData().hasReddot())
	for item in _daySelectors:
		item.refreshReddot()


func _onBtnClaimAllClicked() -> void:
	Event23Manager.getInstance().getNetworkHandler().sendClaimRequest(Event23Data.CLAIM_TYPE.All)


func claimAll(_gifts: Array = []) -> void:
	_btnClaimAll.visible = false
	refreshUI()


## Event23PopupBehavior.collectItem: icons fly fromPos -> toPos (Cocos world) on the running scene, "+N" at the end
func collectItem(itemID: int, fromPos: Vector2, toPos: Vector2, itemAmount: float, delay: float) -> void:
	var frames := GameUtils.getAnimFrames(itemID)
	var amount := GameUtils._getItemAmountForCollectingAmin(itemID, itemAmount)
	if amount < 10 and itemID == ItemConstants.ITEM_ID.GOLD:
		amount = 10
	var scene := PopupManager.getParentForPopup()
	if scene == null:
		return
	var onFinish := func():
		var p := toPos
		if itemID == ItemConstants.ITEM_ID.GOLD:
			p.y -= 30
		if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
			LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
		GameUtils.animEarnItem(itemID, itemAmount, scene, GameUtils.toNodeSpace(scene, p), 0, 2)
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(func():
		ActionUtils.collectItems(scene, "", frames, amount, GameUtils.toNodeSpace(scene, fromPos),
			GameUtils.toNodeSpace(scene, toPos), Callable(), 1, null, Vector2(30, 30), onFinish, Callable(), 0, 2))
