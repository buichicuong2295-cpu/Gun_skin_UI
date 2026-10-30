## Event33Views — the parts of Event33Popup and the lobby icon:
## - NodeMode / ButtonMode: view/Event33NodeMode.js (layouts Ccs.Event33NodeMode / Event33ButtonMode)
## - GrandPrize: view/Event33GrandPrize.js (layout Ccs.Event33GrandPrize)
## - ChangeRewardPopup / RewardOptionWidget: the layout's _changeRewardPopup is a CCChangeRewardPopup
##   (src/game/card-collection/view/CCChangeRewardPopup.js, layout Ccs.CCChangeRewardPopup) and its options are
##   RewardOptionWidget (src/reward-item/view/ChangeRewardPopup.js); Event33ChangeRewardPopup.js is not used by the JS
## - TutorialPopup: view/Event33TutorialPopup.js; Icon: view/Event33Icon.js
## - MilestonePopup / MilestoneWidget / MilestoneFinalWidget: view/milestone/*.js
class_name Event33Views
extends RefCounted


# ──────────────────────── Event33NodeMode ────────────────────────

class NodeMode extends NodePayBehavior:
	const TIME_ACTION := 0.3

	var _modeId := 0

	static func adoptFrom(placeholder: Control) -> NodeMode:
		var c := NodeMode.new()
		EventUiUtils.adopt(c, placeholder)
		c._bindNodePay()
		UIUtils.setCocosWidth(c._layout, 150)
		EventUiUtils.setX(c._btnNext, 155)
		EventUiUtils.setX(c._btnPrev, -155)
		return c

	func _getButtonWidth() -> float: return ButtonMode.WIDTH
	func _getPageTurnActionTime() -> float: return TIME_ACTION

	## onEnter
	func _ready() -> void:
		_syncData()

	func _syncData() -> void:
		_clearBtns()
		var data := Event33Manager.getInstance().getData()
		var index := 0
		for mode in data.getModeInfos():
			if mode:
				_addBtn(mode, index)
				index += 1
		_doLayout(data.getCurrentModeId())
		_updateBtnState()

	## modeData: ica.proto.event33.ModeInfo
	func _addBtn(modeData: Dictionary, index: int) -> void:
		var btn := ButtonMode.create()
		btn.setIndex(index)
		btn.setData(modeData)
		_btns.append(btn)
		_node.add_child(btn)

	func _adjust(currentMode: int) -> void:
		_adjustToMode(currentMode)

	func _onSwitchButton() -> void:
		var button = _btns[_index] if _index >= 0 and _index < _btns.size() else null
		if button:
			var modeId: int = button.getModeId()
			Event33Manager.getInstance().getData().setCurrentModeId(modeId)
			var popup = Event33Manager.getInstance().getPopup()
			if popup:
				popup.changeMode(modeId)

	func _checkCanSwitchBtn() -> bool:
		return Event33Manager.getInstance().getNetwork().canSendCmd(ProtoCmd.EVENT_33_TURN)


class ButtonMode extends BaseNode:
	const WIDTH := 250.0

	var _modeId := 0
	var _index := 0
	var _btn: Control
	var _txtMode: Label

	static func create() -> ButtonMode:
		var b := ButtonMode.new()
		b.syncAllChild(Ccs.Event33ButtonMode)
		b.size = Vector2.ZERO
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(b._rootNode)
		b._btn = b.ui("_btn")
		b._btn.mouse_filter = Control.MOUSE_FILTER_IGNORE  # setTouchEnabled(false)
		if b._btn is Button:  # loadButtonTextures(_btn, "", "", ""): nothing drawn, not the default button box
			(b._btn as Button).flat = true
		b._txtMode = Utility.createText("", 40)
		LabelStyle.enableOutline(b._txtMode, Color("#000000"), 2)
		LabelStyle.enableShadow(b._txtMode, Color("#000000"), Vector2(1, -1))
		b._btn.add_child(b._txtMode)
		Utility.setCenter(b._txtMode, Vector2(b._btn.size.x * 0.5 + 10, b._btn.size.y * 0.5 - 10), b._btn.size.y)
		return b

	func setIndex(index: int) -> void: _index = index
	func getIndex() -> int: return _index
	func getModeId() -> int: return _modeId

	func setData(modeInfo: Dictionary) -> void:
		_modeId = int(modeInfo.get("id", 0))
		_txtMode.text = MeowUtils.formatNumber(float(modeInfo.get("cost", 0)))
		LabelStyle.setFontSize(_txtMode, 40)


# ──────────────────────── Event33GrandPrize ────────────────────────

class GrandPrize extends EventGrandPrizeWidget:
	var _imgContainer: Control
	var _imgGrandPrize: Control

	static func adoptFrom(placeholder: Control) -> GrandPrize:
		var g := GrandPrize.new()
		EventUiUtils.adopt(g, placeholder)
		g._bindChildren()
		g._tokenID = ItemConstants.ITEM_ID.EVENT_21_SUB_TOKEN  # EventGrandPrizeWidget._initData
		g._imgContainer = g.ui("_imgContainer")
		g._imgGrandPrize = g.ui("_imgGrandPrize")
		# initPressableWidget(_panelInfo) (the layout has none), initPressableWidget(_imgContainer)
		GameUtils.initPressableWidget(g._imgContainer, g._onShowInfo)
		UIUtils.addParticleEffect(g._imgGrandPrize, Res.blink_plist, g._imgGrandPrize.size * 0.5)
		return g

	func getPopup() -> Node:
		return Event33Manager.getInstance().getPopup()

	func formatItem(item: ItemCell, size = null, index: int = 0) -> void:
		if index == 3:
			size = Vector2(110, 110)
		EventRewardUtils.formatItemCell(item, size)
		item.setAmountY(25)
		LabelStyle.setFontSize(item._txtAmount, 27)
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, Color("#FFFF00"))
		LabelStyle.enableOutline(item._txtAmount, Color("#5D0808"), 2)
		LabelStyle.enableShadow(item._txtAmount, Color("#5D0808"), Vector2.ZERO, 0)

	func animEarnScore(score: float) -> void:
		var popup = Event33Manager.getInstance().getPopup()
		if not popup:
			return
		GameUtils.animEarnItem(ItemConstants.ITEM_ID.EVENT_33_SUB_TOKEN, score, popup,
			GameUtils.toNodeSpace(popup, GameUtils.getWorldPosition(_imgToken)), 0, 1000, 0, false)

	func getMaxColumn() -> int:
		return 100

	func formatDropItem(item: ItemCell) -> void:
		formatDropItemCell(item, Vector2(60, 60))

	func _onItemTouched(sender: Control, _type: int) -> void:
		var scene = Event33Manager.getInstance().getPopup()
		if is_instance_valid(scene):
			scene.showItemHintAtNode(int(sender.get_meta(&"id", 0)), sender, 20)

	func _onShowInfo() -> void:
		Event33Manager.getInstance().showMilestonesPopup()

	func setVisibleBtnMilestoneInfo(v: bool) -> void:
		if _panelInfo:
			_panelInfo.visible = v

	func formatBestItem(item: ItemCell, size = null, _index: int = 0) -> void:
		if not item:
			return
		item.setAlignVerticalCenter()
		item._imgItem.scale = Vector2.ONE
		var targetSize: Vector2 = size if size is Vector2 else Vector2(60, 60)
		var cs := item.getImgItemSize()
		var s: float = min(targetSize.x / cs.x, targetSize.y / cs.y)
		item._imgItem.scale = Vector2(s, s)
		item._imgBgr.scale = Vector2.ONE * (s * 0.7 / 0.35)
		LabelStyle.setTextColor(item._txtAmount, Color("#FFFF00"))
		LabelStyle.enableOutline(item._txtAmount, Color("#A62823"), 3)
		item.setAmountY(item.getAmountY() - 20)
		_addAmountStroke(item, Color("#FFFFFF"))

	static func formatDropItemCell(item: ItemCell, size = null) -> void:
		if not item:
			return
		item.setAlignVerticalCenter()
		item._imgItem.scale = Vector2.ONE
		var targetSize: Vector2 = size if size is Vector2 else Vector2(50, 50)
		var cs := item.getImgItemSize()
		var s: float = min(targetSize.x / cs.x, targetSize.y / cs.y)
		item._imgItem.scale = Vector2(s, s)
		LabelStyle.enableOutline(item._txtAmount, Color("#5A0667"), 2)
		LabelStyle.enableShadow(item._txtAmount, Color("#5A0667"), Vector2(1, -1), 0)


# ──────────────────────── CCChangeRewardPopup ────────────────────────

## shown under the gift's change button (setPosition from the popup), the board shifts left / right / centre so it
## stays on screen; a touch outside the board closes it
class ChangeRewardPopup extends PopupBehavior:
	var _options: Array = []  # RewardOptionWidget[]
	var _originSelectedItemId := 0
	var _selectedItemId := 0
	var _slotId := 0
	var _doneCallback: Callable = Callable()
	var _imgPopup: Control
	var _layoutOptions: Control
	var _btnSubmit: BaseButton

	static func adoptFrom(placeholder: Control) -> ChangeRewardPopup:
		var p := ChangeRewardPopup.new()
		EventUiUtils.adopt(p, placeholder)
		p._imgPopup = p.ui("_imgPopup")
		p._layoutOptions = p.ui("_layoutOptions")
		p._btnSubmit = p.ui("_btnSubmit")
		p._btnClose = p.ui("_btnClose")
		p._btnSubmit.pressed.connect(p._onSelectDone)
		p._btnClose.pressed.connect(p.hide_popup)
		p._imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP  # setTouchEnabled + swallow
		p.setKeepOnHide(true)
		return p

	## the adopted node keeps its placeholder geometry (zero size at the anchor)
	func _ready() -> void:
		pass

	## slotId: the gift's wheel id; options: Event33Data.RewardOption[]
	func setGiftOptions(slotId: int, options: Array) -> void:
		_slotId = slotId
		_clearOptions()
		_originSelectedItemId = 0
		_selectedItemId = 0
		var nOption := options.size()
		if nOption <= 0:
			return
		var multiValue := _getRewardMultiple()
		var maxDx := 170.0
		var dx: float = min(_layoutOptions.size.x / nOption, maxDx)
		var margin := 30.0
		var optionW := dx - margin
		for optionData in options:
			var widget := createOption(optionData, multiValue)
			var s: float = min(1.0, optionW / widget.size.x)
			widget.scale = Vector2(s, s)
			if optionData.getIsSelected():
				_originSelectedItemId = optionData.getID()
			_layoutOptions.add_child(widget)
			_options.append(widget)
		_selectedItemId = _originSelectedItemId
		EventUiUtils.layoutHorizontal(_options, _layoutOptions.size * 0.5, dx)

	func _clearOptions() -> void:
		for option in _options:
			if is_instance_valid(option):
				option.queue_free()
		_options = []

	## the first ancestor with getModeMultiple
	func _getRewardMultiple() -> float:
		var parent := get_parent()
		while parent:
			if parent.has_method("getModeMultiple"):
				var m: float = parent.getModeMultiple()
				return m if m else 1.0
			parent = parent.get_parent()
		return 1.0

	func _onClickOption(option) -> void:
		var itemId: int = option.getID()
		_selectedItemId = itemId
		for widget in _options:
			widget.setIsSelected(widget.getItemId() == itemId)

	## onDoneCallback(slotId, itemId, optionWidget)
	func setOnDoneCallback(onDoneCallback: Callable) -> void:
		_doneCallback = onDoneCallback

	func _onSelectDone() -> void:
		if _selectedItemId != _originSelectedItemId and _doneCallback.is_valid():
			_doneCallback.call(_slotId, _selectedItemId, _getSelectedOptionWidget())
		else:
			hide_popup()

	func _getSelectedOptionWidget():
		for option in _options:
			if option.getItemId() == _selectedItemId:
				return option
		return null

	func createOption(optionData, multiValue: float) -> RewardOptionWidget:
		var widget := RewardOptionWidget.new()
		var display = optionData
		if multiValue != 1:  # _createDisplayOptionData: the amount times the mode multiple
			display = Event33Data.RewardOption.create3(optionData.getID(), floorf(optionData.getAmount() * multiValue),
				optionData.getIsSelected())
		widget.setData(display)
		widget.setOnSelectCallback(_onClickOption)
		return widget

	func show_popup() -> void:
		_detectPopupDirection()
		super()

	func playShowAnimation(callback: Callable) -> void:
		ActionGame.doZoomIn(self, 0.0, callback)

	func playHideAnimation(callback: Callable) -> void:
		ActionGame.hidePopup(self, callback)

	func _detectPopupDirection() -> void:
		var worldPos := GameUtils.getWorldPosition(self)
		var halfWidth := getPopupSize().x * 0.5
		var win := GameUtils.getWinSize(self)
		if worldPos.x <= halfWidth:
			_playCCSAnim(Vector2(100, -9))  # playCCSAnimLeft
		elif worldPos.x >= win.x - halfWidth:
			_playCCSAnim(Vector2(-100, -9.0002))  # playCCSAnimRight
		else:
			_playCCSAnim(Vector2(-0.0005, -9.0002))  # playCCSAnimCenter
		_keepPopupInsideScreen()

	func _playCCSAnim(p: Vector2) -> void:
		EventUiUtils.setPos(_imgPopup, p)
		_imgPopup.scale = Vector2(0.7, 0.7)
		_imgPopup.rotation = 0

	func _keepPopupInsideScreen() -> void:
		var margin := 5.0
		var popupWorldPos := GameUtils.getWorldPosition(_imgPopup)
		var halfWidth := getPopupSize().x * 0.5
		var left := popupWorldPos.x - halfWidth
		var right := popupWorldPos.x + halfWidth
		var win := GameUtils.getWinSize(self)
		var dx := 0.0
		if left < margin:
			dx = margin - left
		elif right > win.x - margin:
			dx = win.x - margin - right
		if dx != 0:
			_imgPopup.position.x += dx

	func getPopupSize() -> Vector2:
		return _imgPopup.size * _imgPopup.scale

	## EventUtils.onTouched(this, true, close) once shown: a touch the board does not take closes the popup
	func _input(event: InputEvent) -> void:
		if not _closeEnabled or not visible or _isShowing or _isHiding:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if not _imgPopup.get_global_rect().has_point(event.position):
				_onBtnCloseClicked()


## RewardOptionWidget: item box (normal / vip when selected), item icon, amount, dark overlay when not selected,
## check mark when selected. Origin = its centre (ccui.Widget anchor 0.5)
class RewardOptionWidget extends Control:
	var _data = null  # RewardItemData with getIsSelected (Event33Data.RewardOption)
	var _isSelected := false
	var _onSelectCallback: Callable = Callable()
	var _imgBackground: TextureRect
	var _imgItem: TextureRect
	var _txtAmount: Label
	var _imgOverlay: TextureRect
	var _imgCheck: TextureRect

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_imgBackground = _image("item_box_normal.png")
		size = _imgBackground.size
		pivot_offset = size * 0.5
		_imgBackground.position = Vector2.ZERO  # (centred before the widget took its size)
		_imgItem = _image("")
		_txtAmount = Utility.createText("", 40)
		_txtAmount.name = "_txtAmount"
		LabelStyle.enableOutline(_txtAmount, Color("#6E2F08"), 3)
		add_child(_txtAmount)
		Utility.setCenter(_txtAmount, Vector2(size.x * 0.5, size.y * 0.15), size.y)
		_imgOverlay = _image("item_box_normal.png")
		_imgOverlay.modulate = Color(0, 0, 0, 120 / 255.0)
		_imgCheck = TextureRect.new()
		_imgCheck.texture = ResMgr.getTexture("check_in_checkbox.png")
		_imgCheck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _imgCheck.texture:
			_imgCheck.size = _imgCheck.texture.get_size()
		_imgCheck.pivot_offset = _imgCheck.size * 0.5
		_imgCheck.scale = Vector2(1.2, 1.2)
		add_child(_imgCheck)
		_imgCheck.position = Vector2(size.x * 0.85, size.y * 0.15) - _imgCheck.pivot_offset
		gui_input.connect(_onGuiInput)

	func _image(frame: String) -> TextureRect:
		var img := TextureRect.new()
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(img)
		_setTexture(img, frame)
		return img

	## loadTexture + alignCenter
	func _setTexture(img: TextureRect, frame: String) -> void:
		img.texture = ResMgr.getTexture(frame) if frame != "" else null
		if img.texture:
			img.size = img.texture.get_size()
		img.pivot_offset = img.size * 0.5
		img.position = size * 0.5 - img.pivot_offset

	func _onGuiInput(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed \
				and Rect2(Vector2.ZERO, size).has_point(e.position):
			if _onSelectCallback.is_valid():
				_onSelectCallback.call(_data)

	func setOnSelectCallback(callback: Callable) -> void:
		_onSelectCallback = callback

	func setData(data) -> void:
		_data = data
		var itemId: int = data.getID()
		if itemId == ItemConstants.ITEM_ID.GOLD:
			name = "_optionGold"
		elif itemId == ItemConstants.ITEM_ID.GEM:
			name = "_optionDiamond"
		_setTexture(_imgItem, ItemUtils.getItemImage(itemId))
		EventUiUtils.fitMin(_imgItem, _imgBackground.size.x * 0.8, _imgBackground.size.y * 0.8)
		setIsSelected(data.getIsSelected())
		_txtAmount.text = GameUtils.formatTextAmountItem(itemId, data.getAmount(), 4, true)

	## clone(): a new widget with the same data (Node.duplicate() reran _init, its item image stayed empty)
	func clone() -> RewardOptionWidget:
		var w := RewardOptionWidget.new()
		if _data != null:
			w.setData(_data)
		w.setIsSelected(_isSelected)  # (the choice is kept on the widget, not in the data)
		return w

	func getItemId() -> int: return _data.getID()
	func getItemAmount() -> float: return _data.getAmount()

	func setIsSelected(value: bool) -> void:
		_isSelected = value
		_imgCheck.visible = value
		_imgOverlay.visible = not value
		_imgBackground.texture = ResMgr.getTexture("item_box_vip.png" if value else "item_box_normal.png")


# ──────────────────────── Event33TutorialPopup ────────────────────────

class TutorialPopup extends PopupBehavior:
	const CacheKey := "Event33Tutorial1stShow"

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event33TutorialPopup)
		_initPopup()  # PopupBehavior._initBgr(): the 180 black layer (the touch closes it once shown)
		setKeepOnHide(true)
		_initText()
		Utility.reloadImageTexture(ui("_imgTitle"), "text_guide.png")

	func _initText() -> void:
		ui("_txtCallout01").setString(_withIcon("txt_event33_tutorial_1", "event33_token.png"))
		ui("_txtCallout02").setString(_withIcon("txt_event33_tutorial_2", "event33_token.png"))
		ui("_txtCallout03").setString(_withIcon("txt_event33_tutorial_3", "event33_sub_token.png"))

	static func _withIcon(key: String, icon: String) -> String:
		return Localization.text(key).replace("{icon}", "<img src=#" + icon + " scale=0.5>")


# ──────────────────────── Event33Icon ────────────────────────

class Icon extends EventItem:
	func _init() -> void:
		super()
		_id = EventConstant.EVENT_ID.EVENT_33

	func getBtnFileName() -> String:
		return "icon_event03.png"

	func onBtnClicked(_sender = null) -> void:
		Event33Manager.getInstance().goToEvent()

	func adjust() -> void:
		var x := size.x * 0.55 + _btn.size.x * _btn.scale.x * 0.35
		var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.34
		_setBtnScale(0.95)
		_place(_btn, size.x * 0.5, size.y * 0.5)
		_place(_reddot, x, y)
		_setTimeTextPos(size.x * 0.5, _timeTextY() - 10)

	func getDefaultSize() -> Vector2:
		return Vector2(99, 80)

	func _onEarnToken() -> void:
		setRedDotVisible(Event33Manager.getInstance().getData().hasReddot())

	func _enter_tree() -> void:
		Event33Manager.getInstance().setIcon(self)

	func _exit_tree() -> void:
		if Event33Manager.getInstance().getIcon() == self:
			Event33Manager.getInstance().setIcon(null)


# ──────────────────────── milestones ────────────────────────

class MilestonePopup extends EventMilestonePopup:
	const WIDGET_SIZE := Vector2(400, 175)  # Event33MilestoneWidget.SIZE

	func _getCCSFile() -> String:
		return Ccs.Event33MilestonePopup

	func _initEventMilestoneData() -> void:
		_data = Event33Manager.getInstance().getData().getGrandPrizeData()

	func _initMilestoneSize() -> void:
		_milestoneSize = WIDGET_SIZE

	func _createMilestoneWidget() -> EventMilestoneWidget:
		var w := MilestoneWidget.new()
		w.syncAllChild(Ccs.Event33MilestoneWidget)
		w.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(w._rootNode)
		w._bindWidget()
		return w

	func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
		var w := MilestoneWidget.new()
		EventUiUtils.adopt(w, placeholder)
		w._bindFinal()
		return w

	func _ready() -> void:
		super()
		Event33Manager.getInstance().setMilestonePopup(self)

	func _exit_tree() -> void:
		if Event33Manager.getInstance().getMilestonePopup() == self:
			Event33Manager.getInstance().setMilestonePopup(null)


## Event33MilestoneWidget / Event33MilestoneFinalWidget (the final one takes the widget's methods)
class MilestoneWidget extends EventMilestoneWidget:
	func _onItemTouched() -> void:
		var popupMilestone = Event33Manager.getInstance().getMilestonePopup()
		if is_instance_valid(popupMilestone) and _info:
			var gifts := _info.getGifts()
			if gifts.size() > 0:
				popupMilestone.showItemHintAtNode(gifts[0].getID(), ui("_imgItem"), 50)

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		var check: Control = _nodes.get("_imgCheck")
		if check:
			check.visible = isUnlocked
