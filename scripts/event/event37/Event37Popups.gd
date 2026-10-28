## Event37Popups — the Event37 popups (src/game/event/event37/view/): GiftSelectPopup (pick the grand prize option:
## forced at the start of a journey, closeable when opened again to change it, the option in use preselected),
## ResetLayer (the end of the journey: a free reset), TutorialPopup, ResultPopup (ClaimItemLayer with the station's
## rewards bubble when one station was visited).
## GiftSelectPopup: a hint hand (UIUtils.addHintHand) on the first option when confirming without a choice.
class_name Event37Popups
extends RefCounted


## the generated _ccs ctor sets these texts from localization keys (not all were marked by the converter)
static func localize(node: BaseNode, names: Array, upper: bool = false) -> void:
	for n in names:
		var lbl = node._nodes.get(n)
		if lbl is Label:
			var t := Localization.text((lbl as Label).text)
			(lbl as Label).text = t.to_upper() if upper else t


static func _buildingTexture(img: Control) -> void:
	var idx := Event37Manager.getInstance().getData().getGrandPrizeIndex()
	if idx < 0 or idx >= Event37Data.BUILDING_IMAGES.size():
		return
	Utility.reloadImageTexture(img, Event37Data.BUILDING_IMAGES[idx])
	EventUiUtils.fitMin(img, 190, 190)


# ──────────────────────── Event37GiftSelectPopup ────────────────────────

class GiftSelectPopup extends PopupBehavior:
	var _grandOptions: Array = []
	var _selectedIndex := -1
	var _optionWidgets: Array = []
	var _onSelectCallback: Callable
	var _isShowedHint := false
	var _nodeHint: Control = null
	var _isCloseable := false  # opened again to change the grand prize: closing (outside tap / back) keeps it

	static func create() -> GiftSelectPopup:
		return GiftSelectPopup.new()

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event37GiftSelectPopup)
		Event37Popups._buildingTexture(ui("_imgBuilding"))
		_initBgr(220)
		_btnClose = _nodes.get("_btnClose") as BaseButton  # _initBtnClose
		if _btnClose:
			_btnClose.pressed.connect(_onBtnCloseClicked)
		GameUtils.initPressableWidget(ui("_btnConfirm"), onConfirm)

	func _ready() -> void:
		super()
		_initOptions()

	func _onBtnCloseClicked() -> void:
		if not _isCloseable:
			return
		super()

	## the start of a journey forces a choice; opened again to change it, the close button keeps the old option
	func setCloseable(v: bool) -> void:
		_isCloseable = v
		setBtnCloseVisible(v)

	## the option in use selected
	func setSelectedGiftId(giftId: int) -> void:
		var w = getOptionWidget(giftId)
		if w:
			onSelectOption(w)

	func _initOptions() -> void:
		_grandOptions = Event37Manager.getInstance().getData().getGrandPrizeOptions()
		var layout: Control = ui("_layoutGifts")
		_optionWidgets = []
		for i in _grandOptions.size():
			var w := Event37Widgets.GiftOptionItem.create()
			w.setGiftData(_grandOptions[i], i)
			w.setIsSelected(false)
			w.setOnPressedCallback(onSelectOption)
			layout.add_child(w)
			_optionWidgets.append(w)
		EventUiUtils.layoutGrid(_optionWidgets, layout.size * 0.5, 320, 240, 2)

	func onConfirm() -> void:
		if _selectedIndex < 0:
			PopupManager.showPopupInform("txt_e04_not_choose_gift_paris", "emo_6.png", true, "E04HaventChooseGiftParis",
				showHintChooseGift)
			return
		if _onSelectCallback.is_valid():
			_onSelectCallback.call(_grandOptions[_selectedIndex].getId())

	func setOnSelectCallback(cb: Callable) -> void: _onSelectCallback = cb

	## the hand at the first option's world position, 35 % of its height higher
	func showHintChooseGift() -> void:
		var group = _optionWidgets[0] if not _optionWidgets.is_empty() else null
		if _isShowedHint or not is_instance_valid(group) or _selectedIndex > 0:
			return
		var h: float = group.size.y if group.size.y > 0 else group._root.size.y
		var pos := GameUtils.toLocal(self, GameUtils.getWorldPosition(group)) - Vector2(0, h * 0.35)
		_nodeHint = UIUtils.addHintHand(self, pos)
		_isShowedHint = true

	func onSelectOption(widget) -> void:
		var index: int = widget.getIndex()
		if index == _selectedIndex:
			return
		if _selectedIndex >= 0 and _selectedIndex < _optionWidgets.size():
			_optionWidgets[_selectedIndex].setIsSelected(false)
		_optionWidgets[index].setIsSelected(true)
		_selectedIndex = index
		if is_instance_valid(_nodeHint):
			_nodeHint.queue_free()

	func getOptionWidget(id: int):
		for o in _optionWidgets:
			if o.getGiftId() == id:
				return o
		return null


# ──────────────────────── Event37ResetLayer ────────────────────────

## adopted from Event37Layer's _layoutReset (createLayoutReset); the reset at the end of the journey is free
class ResetLayer extends BaseNode:
	static func adoptFrom(placeholder: Control) -> ResetLayer:
		var r := ResetLayer.new()
		EventUiUtils.adopt(r, placeholder)
		r.mouse_filter = Control.MOUSE_FILTER_STOP
		GameUtils.initPressableWidget(r.ui("_layoutReset"), r._onResetPressed)
		return r

	func syncData() -> void:
		setGem(float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0)))
		setToken(Event37Manager.getInstance().getData().getToken())
		(ui("_layoutCost") as Control).visible = false

	func setGem(value: float) -> void:
		(ui("_txtGem") as Label).text = MeowUtils.formatNumber(value, 7, true)

	func setToken(value: float) -> void:
		(ui("_txtToken") as Label).text = MeowUtils.formatNumber(value, 7, true)

	func _onResetPressed() -> void:
		Event37Manager.getInstance().requestReset()


# ──────────────────────── Event37TutorialPopup ────────────────────────

class TutorialPopup extends PopupBehavior:
	var _hintDelegate: ItemHintDelegate = null

	static func create() -> TutorialPopup:
		return TutorialPopup.new()

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event37TutorialPopup)
		Event37Popups.localize(self, ["_txtHeaderTitle", "_txtStep31", "_txtStep32", "_txtTapToClose"])
		_initPopup()
		_hintDelegate = ItemHintDelegate.new(self)
		Event37Popups._buildingTexture(ui("_imgBuilding"))
		ui("_txtStep1").setString(_formatTokenName(Localization.text("txt_event28_guide_1")))
		ui("_txtStep2").setString(_formatTokenName(Localization.text("txt_event28_guide_2")))
		_initStep3()

	func _ready() -> void:
		super()
		ActionUtils.fadeIdle(ui("_txtTapToClose"))

	func _initStep3() -> void:
		var gift = Event37Manager.getInstance().getData().getGrandPrize()
		if not gift:
			return
		var widgets := Event37Widgets.GiftItemWidget.createFromItemMap(gift.getItems())
		for w in widgets:
			ui("_nodeRewards").add_child(w)
			w.setPressedCallback(func(iw): _hintDelegate.showItemHintAtNode(iw.getItemId(), 3, iw.getContainer(), 10))
		EventUiUtils.layoutHorizontal(widgets, Vector2.ZERO, 80)

	func _formatTokenName(s: String) -> String:
		var tokenName := Localization.text("txt_event28_token_name").to_upper()
		return s.replace("<a>", "<font color='#50F528'> ").replace("</a>", "</font>") \
			.replace("{token}", "<font color=#50F528>" + tokenName + "</font>")


# ──────────────────────── Event37ResultPopup ────────────────────────

class ResultPopup extends ClaimItemLayer:
	const LAYER_NAME := "Event37ResultPopup"
	var _resultBuilding: Event37Building.ResultBuilding = null
	var _layoutPopup: Control

	## items: RewardItemData[], giftIndices: the visited stations
	static func showLayer(items: Array, giftIndices: Array, cb: Callable = Callable(), parent: Node = null) -> ResultPopup:
		if items.is_empty():
			return null
		if not is_instance_valid(parent):
			parent = PopupManager.getParentForPopup()
		if not is_instance_valid(parent) or parent.get_node_or_null(LAYER_NAME):
			return null
		var popup := ResultPopup.new()
		popup.name = LAYER_NAME
		parent.add_child(popup)
		popup.setItems(items)
		popup.setIndices(giftIndices)
		popup.show_layer()
		popup.setHideCallback(cb)
		Sound.playSoundEffect(SoundEffects.event28_reward)
		return popup

	func _getCCSFile() -> String:
		return Ccs.Event37ResultPopup

	func _initCCS() -> void:
		syncAllChild(_getCCSFile())
		_layoutPopup = ui("_layoutPopup")
		_imgTitle = ui("_imgTitle")
		_btnClaim = null
		_btnInventory = ui("_btnInventory")
		_btnInventory.visible = false
		Event37Popups.localize(self, ["_txtCongrat", "_txtTitleMulti"], true)
		Event37Popups.localize(self, ["_txtClaim"])
		var claim: Control = ui("_btnClaim")
		GameUtils.initPressableWidget(claim, _onBtnClaimClicked)
		claim.scale = Vector2.ZERO
		var holder: Control = _nodes.get("_resultBuilding")
		if holder:
			holder.visible = false  # createResultBuilding (lazy)
		_initNodeItems()

	func _setBtnClaimVisible(v: bool) -> void:
		var btn: Control = ui("_btnClaim")
		RewardActions.stop(btn)
		if v:
			btn.scale = Vector2.ONE
			RewardActions.scaleIn(btn, 0.1)
		elif btn.scale.x > 0:
			RewardActions.scaleOut(btn, 0.1)

	func adjustItems() -> void:
		for cell in _cellsQueue:
			cell.setItemSize(Vector2(120, 120))
			cell.setItemClickedCallback(func(c: ItemCell): _hintDelegate.showItemHintAtNode(c.getID(), 0, c, 50))

	func createResultBuilding() -> void:
		if is_instance_valid(_resultBuilding):
			return
		_resultBuilding = Event37Building.ResultBuilding.new()
		EventUiUtils.adopt(_resultBuilding, ui("_resultBuilding"))
		_resultBuilding._bind()
		_resultBuilding.visible = true

	func setIndices(indices: Array) -> void:
		var isSingle := indices.size() <= 1
		ui("_txtTitleSingle").visible = isSingle
		ui("_txtTitleMulti").visible = not isSingle
		_grid.visible = not isSingle
		if not isSingle:
			return
		var buildingIndex: int = indices[0]
		var buildingName := Localization.text("txt_event28_place_%d" % buildingIndex)
		var html := "<font color=#FFFF00>" + buildingName + "</font>"
		ui("_txtTitleSingle").setString(Localization.text("txt_event28_reward_from_place").replace("{place}", html))
		createResultBuilding()
		_resultBuilding.setItemList(_items)
		_resultBuilding.resetCCSAnimShowRewards()
		_resultBuilding.setIndex(buildingIndex)
		_resultBuilding.setIsGrandReward(buildingIndex == Event37Manager.getInstance().getData().getGrandPrizeIndex())

	func getItems() -> Array:
		if not is_instance_valid(_resultBuilding):
			return super()
		return _resultBuilding.getItemWidgets()

	func playShowAnimation(cb: Callable) -> void:
		EventUiUtils.playTimeline(self, "Show", 1, 1.0, func(): _onCCSAnimShowDone(cb))

	func _onCCSAnimShowDone(cb: Callable) -> void:
		if not is_instance_valid(_resultBuilding):
			if cb.is_valid():
				cb.call()
			return
		_resultBuilding.playCCSAnimShowRewards(0, func():
			if cb.is_valid():
				cb.call()
			_setBtnClaimVisible(true))

	func playHideAnimation(cb: Callable) -> void:
		ActionGame.hidePopup(_layoutPopup, cb)

	func hide_layer() -> void:
		if _isShowing or _isHiding:
			return
		_isHiding = true
		ActionGame.hidePopup(_layoutPopup, _onHideDone)
		_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)

	func _collectItems() -> void:
		super()
		if is_instance_valid(_resultBuilding):
			_resultBuilding.hideRewardsBg()

	func onGridLoadCellsDone(_sender) -> void:
		if is_instance_valid(_resultBuilding):
			return
		_setBtnClaimVisible(true)

	func onTouchEndEvent(sender: Control) -> void:
		if sender == _btnInventory:
			_onBtnInventoryClicked()
