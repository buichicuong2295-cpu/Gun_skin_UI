## Event35Popups — the popups of Event35 besides the tower:
## - RewardPopup: view/Event35RewardPopup.js (a ClaimItemLayer on layout Ccs.Event35RewardPopup: the jump rewards
##   merged by item + days, full amounts, 1..3 columns)
## - Tutorial: view/Event35Tutorial.js (3 steps sliding in, the jackpot reward pops, then "understood")
## - ResetPopup: view/Event35ResetPopup.js (the cycle is completed)
## - InformPopup: view/Event35InformPopup.js (+ PopupInformBehavior: message, emo, left / right buttons)
class_name Event35Popups
extends RefCounted


# ──────────────────────── Event35RewardPopup ────────────────────────

class RewardPopup extends ClaimItemLayer:
	## long enough for MeowUtils.formatNumber not to shorten (K / M / B)
	const AMOUNT_MAX_CHAR := 30
	const AMOUNT_FONT_SIZE := 42
	const AMOUNT_PADDING := 10.0
	const GRID_MAX_COLUMN := 3
	const GRID_MARGIN := 60.0
	const GRID_MARGIN_2_COLS := 110.0
	const GRID_MARGIN_SINGLE := 12.0
	const ITEM_SIZE_SINGLE := 150.0
	const ITEM_SIZE_ONE_ROW := 120.0
	const ITEM_SIZE_MULTI_ROW := 105.0
	const CELL_WIDTH_FALLBACK := 115.0

	## items: RewardItemData[] / ItemGiftData[]
	static func claim(items: Array, callback: Callable = Callable()) -> void:
		var parent := PopupManager.getParentForPopup()
		if items.is_empty() or parent == null:
			if callback.is_valid():
				callback.call()
			return
		var layer := RewardPopup.new()
		layer.setCacheItems(items)
		layer.setHideCallback(callback)
		layer.z_index = PopupManager.POPUP_ZORDER
		parent.add_child(layer)
		layer.show_layer()

	func _getCCSFile() -> String:
		return Ccs.Event35RewardPopup

	func _localize() -> void:
		pass

	## ClaimItemLayer._initCCS: the layout's _txtTitle is a rich text (not the Label the base keeps)
	func _initCCS() -> void:
		syncAllChild(_getCCSFile())
		_imgTitle = ui("_imgTitle")
		_txtClaim = ui("_txtClaim")
		_btnClaim = ui("_btnClaim")
		_btnInventory = ui("_btnInventory")
		_txtClaim.text = Localization.text("TXT_CLAIM")
		_btnInventory.visible = false
		_initNodeItems()

	## the grid at (width * 0.5, height * 0.45) (Cocos)
	func _ready() -> void:
		if _grid:
			_grid.position = Vector2(_rootNode.size.x * 0.5, _rootNode.size.y * 0.55)
		Event35Manager.getInstance().setRewardPopup(self)

	func _exit_tree() -> void:
		if Event35Manager.getInstance().getRewardPopup() == self:
			Event35Manager.getInstance().setRewardPopup(null)

	func _getGridMargin(nCols: int) -> float:
		if nCols <= 1:
			return GRID_MARGIN_SINGLE
		return GRID_MARGIN_2_COLS if nCols == 2 else GRID_MARGIN

	## the fewer gifts the bigger
	func _getItemSize(nItem: int) -> Vector2:
		var side := ITEM_SIZE_SINGLE if nItem <= 1 else (ITEM_SIZE_ONE_ROW if nItem <= GRID_MAX_COLUMN else ITEM_SIZE_MULTI_ROW)
		return Vector2(side, side)

	## the amount may take the distance between two cells (a single one: twice the cell)
	func _getAmountMaxWidth(nItem: int, margin: float) -> float:
		var cell = _cellsQueue[0] if not _cellsQueue.is_empty() else null
		var cellWidth: float = cell.getContentSize().x * cell.scale.x if cell else CELL_WIDTH_FALLBACK
		if nItem <= 1:
			return cellWidth * 2
		return cellWidth + margin - AMOUNT_PADDING

	## full amounts (x800,000,000): at most 3 columns, wider margins
	func adjustItems() -> void:
		var nItem := _cellsQueue.size()
		var nCols := clampi(nItem, 1, GRID_MAX_COLUMN)
		var margin := _getGridMargin(nCols)
		var s := _getItemSize(nItem)
		if _grid:
			_grid.setMaxColumn(nCols)
			_grid.setMargin(margin)
		var maxTextWidth := _getAmountMaxWidth(nItem, margin)
		for item in _cellsQueue:
			EventRewardUtils.formatItemCell(item, s)
			item.setMaxChar(AMOUNT_MAX_CHAR)
			item.setAmount(item.getAmount())
			LabelStyle.setFontSize(item._txtAmount, AMOUNT_FONT_SIZE)
			item._refitAmount()
			TextUtils.fitTextWidth(item._txtAmount, maxTextWidth)
			LabelStyle.enableOutline(item._txtAmount, Color("#0C5B31"), 2)
			item.setItemTouched(true)
			item.setBgrVisible(false)

	## the layout's "show" timeline, then the items
	func show_layer() -> void:
		if _isShowing or _isHiding:
			return
		visible = true
		_isShowing = true
		EventUiUtils.playTimeline(self, "show", 1, 1.0, _onShowDoneE35)
		_bgr.modulate.a = 0
		_bgr.create_tween().tween_property(_bgr, "modulate:a", _bgrOpacity, 0.2)

	func _onShowDoneE35() -> void:
		_isShowing = false
		setItems(_items)

	func setCacheItems(items: Array) -> void:
		_items = _mergeRewards(items)

	## one cell per item + days (amounts added up), on copies (the data model is not touched)
	static func _mergeRewards(items: Array) -> Array:
		var result := []
		var indexByKey := {}
		for item in items:
			if not item:
				continue
			var id: int = item.getID()
			var days: int = item.getDays() if item.has_method("getDays") else 0
			var amount: float = item.getAmount()
			if amount < 0 or floorf(amount) != amount:
				return items.duplicate()
			var key := "%d|%d" % [id, days]
			if not indexByKey.has(key):
				var merged := RewardItemData.createWithData(id, amount)
				merged.setDays(days)
				indexByKey[key] = result.size()
				result.append(merged)
			else:
				var target: RewardItemData = result[indexByKey[key]]
				target.setAmount(target.getAmount() + amount)
		return result


# ──────────────────────── Event35Tutorial ────────────────────────

class Tutorial extends PopupBehavior:
	const ENTER_MOVE_DURATION := 0.32
	const ENTER_FADE_DURATION := 0.18
	const ENTER_STAGGER := 0.5
	const ENTER_OFFSET_EXTRA := 120.0
	const FINAL_PANEL_POP_DURATION := 0.3
	const HINT_ENTER_DELAY := 0.08
	const HINT_POP_DURATION := 0.3
	const EXTRA_ITEM_SCALE := 0.8

	var _enterMoveNodes: Array = []
	var _panelFinal: Control
	var _imgHintButton: Control
	var _txtHint: Control

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event35Tutorial)
		_initPopup(220)
		_panelFinal = ui("_panelFinal")
		_imgHintButton = ui("_imgHintButton")
		_txtHint = ui("_txtHint")
		_initText()
		_initReward()

	## the tutorial plays its own entrance (no zoom of the root)
	func playShowAnimation(callback: Callable) -> void:
		if _bgr:
			_bgr.modulate.a = 0.0
			_bgr.create_tween().tween_property(_bgr, "modulate:a", _bgrOpacity, 0.2)
		callback.call()

	## onEnter (the stretched layout has its positions in the tree)
	func _ready() -> void:
		super()
		_playEnterAction.call_deferred()

	func _getEnterMoveNodes() -> Array:
		return [ui("_imgTitle"), ui("_panelStep1"), ui("_panelStep2"), ui("_panelStep3")].filter(func(n): return n != null)

	## each block slides in from the right (back out) one after another, the jackpot pops, then the hint
	func _playEnterAction() -> void:
		_enterMoveNodes = _getEnterMoveNodes()
		var moveOffsetX := GameUtils.getWinSize(self).x + ENTER_OFFSET_EXTRA
		for index in _enterMoveNodes.size():
			var node: Control = _enterMoveNodes[index]
			var target := node.position
			node.position = target + Vector2(moveOffsetX, 0)
			node.modulate.a = 0
			var t := node.create_tween()
			t.tween_interval(index * ENTER_STAGGER)
			t.tween_property(node, "position", target, ENTER_MOVE_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(node, "modulate:a", 1.0, ENTER_FADE_DURATION)
		var regularEndDelay := (_enterMoveNodes.size() - 1) * ENTER_STAGGER + ENTER_MOVE_DURATION if not _enterMoveNodes.is_empty() else 0.0
		_popIn(_panelFinal, regularEndDelay, FINAL_PANEL_POP_DURATION)
		var hintDelay := regularEndDelay + (FINAL_PANEL_POP_DURATION if _panelFinal else 0.0) + HINT_ENTER_DELAY
		if not _imgHintButton:
			if _txtHint:
				ActionUtils.fadeIdle(_txtHint)
			return
		_popIn(_imgHintButton, hintDelay, HINT_POP_DURATION, func():
			if _txtHint:
				ActionUtils.fadeIdle(_txtHint))

	func _popIn(node: Control, delay: float, duration: float, done: Callable = Callable()) -> void:
		if not node:
			return
		var target := node.scale
		node.pivot_offset = node.size * 0.5 if node.pivot_offset == Vector2.ZERO else node.pivot_offset
		node.scale = Vector2.ZERO
		node.modulate.a = 0
		var t := node.create_tween()
		t.tween_interval(delay)
		t.tween_property(node, "scale", target, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(node, "modulate:a", 1.0, ENTER_FADE_DURATION)
		if done.is_valid():
			t.tween_callback(done)

	func _initText() -> void:
		var tokenIcon := "<img src=#" + Event35Data.getTokenIcon() + " scale=0.55>"
		ui("_txtCallout01").setString(Localization.text("txt_event35_tutorial_step_1").replace("{icon}", tokenIcon))
		ui("_txtCallout02").setString(Localization.text("txt_event35_tutorial_step_2").replace("{icon}", tokenIcon))
		ui("_txtCallout03").setString(Localization.text("txt_event35_tutorial_step_3"))
		(ui("_txtTitle") as Label).text = Localization.text("txt_guide").to_upper()
		(ui("_txtRewardTitle") as Label).text = Localization.text("txt_event35_tutorial_reward_title")
		var understoodKey := "txt_event35_understood"
		var understood := Localization.text(understoodKey)
		if understood == understoodKey:
			understood = Localization.text("TXT_TAP_TO_CLOSE")
		_setText(_txtHint, understood)

	static func _setText(n: Node, t: String) -> void:
		if n is Label:
			(n as Label).text = t
		elif n and n.has_method("setString"):
			n.setString(t)

	## the jackpot of the final milestone (+ its blind box extra)
	func _initReward() -> void:
		var box: Control = ui("_nodeBlinkBox")
		box.visible = false
		var finalMilestone := Event35Manager.getInstance().getData().getFinalMilestone()
		var pedestals: Array = finalMilestone.getPedestals() if finalMilestone else []
		var pedestal: Event35Data.ChestInfo = pedestals[0] if not pedestals.is_empty() else null
		var gifts: Array = pedestal.getGifts() if pedestal else []
		var main := pedestal.getMainGift() if pedestal else null
		var extra: ItemGiftData = gifts[1] if gifts.size() > 1 else null
		var imgItem: Control = ui("_imgItem")
		var txtAmount: Label = ui("_txtItemAmount")
		imgItem.visible = main != null
		txtAmount.visible = main != null
		if main:
			txtAmount.text = GameUtils.formatTextAmountItem(main.getID(), main.getAmount(), 13)
		if extra:
			var cell := ItemCell.create()
			cell.scale = Vector2(EXTRA_ITEM_SCALE, EXTRA_ITEM_SCALE)
			cell.setID(extra.getID())
			cell.setAmount(extra.getAmount())
			cell.setDays(extra.getDays())
			cell.getTxtAmount().visible = extra.getAmount() > 1
			box.add_child(cell)
			var plus: Control = ui("_imgPlus")
			if plus:
				EventUiUtils.setLocalZOrder(plus, 1)
			box.visible = true


# ──────────────────────── Event35ResetPopup ────────────────────────

class ResetPopup extends PopupBehavior:
	const HIGHLIGHT_COLOR := "#FFFF00"

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event35ResetPopup)
		_initPopup()
		GameUtils.initPressableWidget(ui("_layoutOk"), _onOkClicked)
		_syncMilestone()

	func ovr_rootNode() -> Control:
		return ui("_imgPopup")

	func _onOkClicked() -> void:
		if _isShowing or _isHiding:
			return
		hide_popup()

	## the last milestone = the milestone count of the cycle (from 1, as the milestone widgets)
	func _syncMilestone() -> void:
		var count := Event35Manager.getInstance().getData().getMilestones().size()
		(ui("_txtMilestoneIndex") as Label).text = str(count)
		var milestone := Localization.text("txt_event35_milestone_format").replace("%s", str(count))
		var highlight := "<font color=" + HIGHLIGHT_COLOR + ">" + milestone + "</font>"
		Tutorial._setText(ui("_txtMessage"), Localization.text("txt_event35_reset_notify").replace("%s", highlight))


# ──────────────────────── Event35InformPopup (PopupInformBehavior) ────────────────────────

class InformPopup extends PopupBehavior:
	var _leftFunc: Callable = Callable()
	var _rightFunc: Callable = Callable()
	var _imgPopup: Control
	var _layoutLeft: Control
	var _layoutRight: Control

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event35InformPopup)
		_btnClose = ui("_btnClose")
		_initPopup()
		_imgPopup = ui("_imgPopup")
		_layoutLeft = ui("_layoutLeft")
		_layoutRight = ui("_layoutRight")
		GameUtils.initPressableWidget(_layoutLeft, _onLeftLayoutPressed)
		GameUtils.initPressableWidget(_layoutRight, _onRightLayoutPressed)
		Tutorial._setText(ui("_txtTitle"), Localization.text("notice_text"))

	func ovr_rootNode() -> Control:
		return _imgPopup

	## the board is laid out in the tree: the code-placed buttons get fixed anchors there
	func _ready() -> void:
		super()
		LayoutUtils.freezeAnchors(_imgPopup)
		_layoutButtons()

	func _onLeftLayoutPressed() -> void:
		if _leftFunc.is_valid():
			_leftFunc.call()
		hide_popup()

	func _onRightLayoutPressed() -> void:
		if _rightFunc.is_valid():
			_rightFunc.call()
		hide_popup()

	func setLeftFunc(f: Callable) -> void: _leftFunc = f
	func setRightFunc(f: Callable) -> void: _rightFunc = f

	func setTitle(title: String) -> void:
		Tutorial._setText(ui("_txtTitle"), title)

	func setTextLeft(text: String) -> void:
		var l: Label = ui("_txtLeft")
		l.text = text
		TextUtils.fitTextWidth(l, _layoutLeft.size.x * 0.95)

	func setTextRight(text: String) -> void:
		var l: Label = ui("_txtRight")
		l.text = text
		TextUtils.fitTextWidth(l, _layoutLeft.size.x * 0.95)

	func setMessage(message: String) -> void:
		Tutorial._setText(ui("_txtMessage"), message)

	func setEmo(emo: String) -> void:
		if emo != "":
			Utility.reloadImageTexture(ui("_imgEmo"), emo)

	func setLayoutLeftVisible(v: bool) -> void:
		_layoutLeft.visible = v
		_layoutButtons()

	func setLayoutRightVisible(v: bool) -> void:
		_layoutRight.visible = v
		_layoutButtons()

	## at most 2 buttons, side by side (220 apart) at (0.5, 0.2) of the board
	func _layoutButtons() -> void:
		var buttons := []
		if _layoutLeft.visible:
			buttons.append(_layoutLeft)
		if _layoutRight.visible:
			buttons.append(_layoutRight)
		EventUiUtils.layoutHorizontal(buttons, Vector2(_imgPopup.size.x * 0.5, _imgPopup.size.y * 0.2), 220)
