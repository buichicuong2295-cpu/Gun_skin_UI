## Event23Widgets — the parts of Event23Popup and the lobby icon:
## - ActionWidget: view/Event23ActionWidget.js (layout Res.ccs_event_event23_EventActionWidget): one action of the day
## - DaySelectorItem: view/Event23DaySelectorItem.js (+ ck.TabSelectorItem; layout Res.ccs_event_event23_DaySelectorItem)
## - Icon: Event23Item (lobby/ui/EventItem.js, an Event13Item)
## Widgets are zero-size nodes: ActionWidget's origin = its centre, DaySelectorItem's = its top centre (anchor 0.5, 1).
class_name Event23Widgets
extends RefCounted


static func _build(node: BaseNode, layout: String) -> void:
	node.syncAllChild(layout)
	node.size = Vector2.ZERO
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(node._rootNode)


# ──────────────────────── Event23ActionWidget ────────────────────────

class ActionWidget extends BaseNode:
	var _actionData: Event23Data.Action = null
	var _pressCallback: Callable = Callable()
	var _btnMilestone: BaseButton

	static func create() -> ActionWidget:
		var w := ActionWidget.new()
		Event23Widgets._build(w, Res.ccs_event_event23_EventActionWidget)
		w._btnMilestone = w.ui("_btnMilestone")
		Utility.reloadImageTexture(w.ui("_imgReceived"), "DaNhan.png")
		w._btnMilestone.pressed.connect(w._onBtnActionClicked)
		return w

	func getSize() -> Vector2:
		return _btnMilestone.size

	func setData(actionData: Event23Data.Action, day: int, _isLocked: bool = false) -> void:
		if not actionData:
			return
		_actionData = actionData
		var actionID := actionData.getActionId()
		var quest := actionData.getQuestToShow(day)
		var gold: float = quest.getGoldReward() if quest else 0.0
		var actionPoint: float = quest.getActionPointReward() if quest else 0.0
		var currentAccumulate := actionData.getCurrentAmount()
		var nextAccumulate := actionData.getMilestoneToFinish(day)
		var desc: Label = ui("_txtDescription")
		LabelStyle.setFontSize(desc, 20)
		desc.text = EventActionUtils.getDescriptionByID(actionID).replace("@num@", MeowUtils.formatNumber(nextAccumulate, 13, true))
		TextUtils.adjustFontSizeWithArea(desc, Vector2(220, 65))
		(ui("_txtAmountGold") as Label).text = MeowUtils.formatNumber(gold, 5, true)
		(ui("_txtAmountToken") as Label).text = MeowUtils.formatNumber(actionPoint, 5, true)
		(ui("_txtProgress") as Label).text = MeowUtils.formatNumber(currentAccumulate, 13, true) + " / " \
			+ MeowUtils.formatNumber(nextAccumulate, 13, true)
		Utility.reloadImageTexture(ui("_imgIcon"), EventActionUtils.getIconByID(actionID))
		(ui("_progressBar") as Range).value = currentAccumulate * 100 / nextAccumulate if nextAccumulate != 0 else 0.0
		setStatus(actionData.getState(day))

	func getActionId() -> int:
		return _actionData.getActionId() if _actionData else -1

	func setStatus(state: int) -> void:
		for n in ["_imgCover", "_progressBar", "_imgProgressFull", "_txtAmountToken", "_txtAmountGold", "_imgProgress", "_imgReceived"]:
			ui(n).visible = false
		_btnMilestone.disabled = true
		var btnTexture := "event13_milestone_inprogress.png"
		match state:
			Event23Data.QUEST_STATUS.Block:
				ui("_progressBar").visible = true
				_btnMilestone.disabled = false
				ui("_txtAmountToken").visible = true
				ui("_txtAmountGold").visible = true
				ui("_imgProgress").visible = true
			Event23Data.QUEST_STATUS.Pass:
				ui("_imgProgressFull").visible = true
				_btnMilestone.disabled = false
				ui("_txtAmountToken").visible = true
				ui("_txtAmountGold").visible = true
				ui("_imgProgress").visible = true
				btnTexture = "event13_milestone_full.png"
			Event23Data.QUEST_STATUS.Done:
				ui("_imgCover").visible = true
				ui("_imgProgressFull").visible = true
				ui("_imgReceived").visible = true
		UIUtils.loadButtonTextures(_btnMilestone, btnTexture)

	func setPressCallback(cb: Callable) -> void:
		_pressCallback = cb

	func _onBtnActionClicked() -> void:
		if _actionData and _pressCallback.is_valid():
			_pressCallback.call(_actionData)

	func getMilestoneID() -> int: return getActionId()
	func getPosGiftCoin() -> Vector2: return GameUtils.getWorldPosition(ui("_imgGiftGold"))
	func getPosGiftToken() -> Vector2: return GameUtils.getWorldPosition(ui("_imgGiftToken"))
	func resetUI() -> void: pass


# ──────────────────────── Event23DaySelectorItem (ck.TabSelectorItem) ────────────────────────

class DaySelectorItem extends BaseNode:
	var _id := -1
	var _isLocked := false
	var _pressCallback: Callable = Callable()
	var _hideRedDotOnSelect := false
	var _layoutRoot: Control
	var _imgBgrNormal: Control
	var _imgBgrSelected: Control
	var _imgBgrPass: Control
	var _txtDay: Label
	var _txtName: Label
	var _imgRedDot: Control
	var _imgLock: Control

	static func create() -> DaySelectorItem:
		var d := DaySelectorItem.new()
		Event23Widgets._build(d, Res.ccs_event_event23_DaySelectorItem)
		d._layoutRoot = d.ui("_layoutRoot")
		d._imgBgrNormal = d.ui("_imgBgrNormal")
		d._imgBgrSelected = d.ui("_imgBgrSelected")
		d._imgBgrPass = d.ui("_imgBgrPass")
		d._txtDay = d.ui("_txtDay")
		d._txtName = d.ui("_txtName")
		d._imgRedDot = d.ui("_imgRedDot")
		d._imgLock = d.ui("_imgLock")
		d._imgBgrPass.visible = false
		d._txtDay.text = Localization.text("TXT_DAY")  # setTextString(_txtDay, "TXT_DAY", 70)
		TextUtils.fitTextWidth(d._txtDay, 70)
		GameUtils.initPressableWidget(d._layoutRoot, d.onPressed)
		d.setSelected(false)
		return d

	func getSize() -> Vector2:
		return _layoutRoot.size

	func onPressed() -> void:
		if _pressCallback.is_valid():
			_pressCallback.call(self)

	func getID() -> int: return _id
	func setID(id: int) -> void: _id = id
	func setPressCallback(cb: Callable) -> void: _pressCallback = cb

	func setIsLock(v: bool) -> void:
		_isLocked = v
		_imgLock.visible = v

	func setSelected(isSelected: bool) -> void:
		_imgBgrSelected.visible = isSelected
		_imgBgrNormal.visible = not isSelected
		if isSelected and _hideRedDotOnSelect:
			_imgRedDot.visible = false
		_txtName.pivot_offset = _txtName.size * 0.5
		if isSelected:
			LabelStyle.setTextColor(_txtDay, Color("#29268F"))
			LabelStyle.setTextColor(_txtName, Color("#29268F"))
			_txtName.scale = Vector2.ONE
			_imgBgrPass.visible = false
		else:
			var textColor := Color("#bdc0f5") if _isLocked else Color("#bee2ee")
			LabelStyle.setTextColor(_txtDay, textColor)
			LabelStyle.setTextColor(_txtName, textColor)
			_txtName.scale = Vector2(0.9, 0.9)
			_imgBgrPass.visible = not _isLocked
			_imgBgrNormal.visible = _isLocked

	func setTabName(n: String) -> void:
		_txtName.text = n

	func setRedDotVisible(v: bool) -> void:
		_imgRedDot.visible = v

	## ck.TabSelectorItemData {id, name, hasRedDot}
	func setData(id: int, tabName: String, hasRedDot: bool) -> void:
		setID(id)
		setTabName(tabName)
		setRedDotVisible(hasRedDot)

	func refreshReddot() -> void:
		if _isLocked:
			setRedDotVisible(false)
			return
		setRedDotVisible(Event23Manager.getInstance().getData().hasFinishedActionInDay(_id))


# ──────────────────────── Event23Item (an Event13Item) ────────────────────────

class Icon extends EventItem:
	func _init() -> void:
		super()
		_id = EventConstant.EVENT_ID.EVENT_23

	func getBtnFileName() -> String:
		return "event13_icon.png"

	func onBtnClicked(_sender = null) -> void:
		Event23Manager.getInstance().showPopup()
		Event23Manager.getInstance().sendUpdateInfo()

	func adjust() -> void:
		_setBtnScale(1)
		var x := size.x * 0.5 + _btn.size.x * _btn.scale.x * 0.35
		var y := size.y * 0.55 + _btn.size.y * _btn.scale.y * 0.32
		_place(_reddot, x, y)
		_setTimeTextPos(size.x * 0.55, 0)

	func getDefaultSize() -> Vector2:
		return Vector2(99, 85)

	func _onEarnToken() -> void:
		setRedDotVisible(Event23Manager.getInstance().getData().hasReddot())
