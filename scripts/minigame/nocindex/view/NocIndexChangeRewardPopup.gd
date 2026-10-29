## NocIndexChangeRewardPopup — ported from src/game/mini-game/menu/nocindex/view/reward/NocIndexChangeRewardPopup.js
## (+ NocIndexRewardOption as the inner class RewardOption; layouts Ccs.NocIndexChangeRewardPopup / NocIndexRewardOption)
## "Quà thưởng cuối phiên": at the end of the session every candle turns into the chosen reward. Formula line
## (1 000 candles = gift1 or gift2), one option per server rate (icon + "~" estimate), tap = pending choice,
## "Đổi" commits it (SelectRewardType). Embedded in the reward bar: pops in place over a full-screen black layer.
## The tutorial locks the input step by step (setTutorialInputTarget) and hooks select / done / commit / close
## (the JS tutorial overrides those methods on the instance).
class_name NocIndexChangeRewardPopup
extends BaseNode

const OPTION_GAP_X := 0.0
const BLACK_OPACITY := 180
const FORMULA_GIFT_SIZE := Vector2(50, 50)
const FORMULA_CANDLE := 1000
const CANDLE_ICON_TAG := "<img src=#icons/icon_tokennen.png width=30 height=30>"

var _options: Array = []
var _selectedItemId := 0
var _initialItemId := 0
var _blackLayer: ColorRect = null
var _headerIndex := -1
var _animTween: Tween = null
## {options: bool[], done: bool, close: bool} before the tutorial locked the input
var _tutorialInputState = null
## the only option the tutorial lets through; 0 while only "Đổi" is
var _tutorialAllowedItemId := 0
var _tutorialDoneOnly := false
## tutorial hooks (NocIndexTutorialManager.handleRewardButton)
var tutOnSelect: Callable = Callable()
var tutOnDone: Callable = Callable()
var tutCommit: Callable = Callable()
var tutBlockClose := false


static func adoptFrom(placeholder: Control) -> NocIndexChangeRewardPopup:
	var p := NocIndexChangeRewardPopup.new()
	EventUiUtils.adopt(p, placeholder)
	p._initPopup()
	return p


## formula amount keeps the decimals (12.5 diamonds)
static func getFormulaAmount(rateX10000: float) -> float:
	return FORMULA_CANDLE * rateX10000 / 10000.0 if rateX10000 > 0 else 0.0


func _initPopup() -> void:
	visible = false
	(ui("_panelContainer") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	EventBus.addListenerToNode(self, NocIndexConstants.Event.RewardPreviewUpdated, func(_d): _refresh())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.UpdateAsset, func(_d): _refresh())


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnDone"):
		_onDone()
	elif sender == ui("_btnClose"):
		_onBtnCloseClicked()


func _onBtnCloseClicked() -> void:
	if tutBlockClose:
		return
	hidePopup()


func _prepareData() -> void:
	_selectedItemId = NocIndexData.getInstance().getSelectedRewardItemId()
	_initialItemId = _selectedItemId
	_buildOptions()
	_buildFormulaGifts()
	_refresh()


func _buildFormulaGifts() -> void:
	var rates := NocIndexData.getInstance().getRewardConversionRates()
	(ui("_txtCandle") as Label).text = MeowUtils.formatNumber(FORMULA_CANDLE, 7, true)
	_fillFormulaGift(ui("_gift1"), rates[0] if rates.size() > 0 else null)
	_fillFormulaGift(ui("_gift2"), rates[1] if rates.size() > 1 else null)
	var txtOr: Label = ui("_txtOr")
	txtOr.visible = rates.size() > 1
	# the layout box fits "or" (21 px): "hoặc" was cut; a Cocos Text never clips
	txtOr.clip_text = false


func _fillFormulaGift(node: Control, rate) -> void:
	for c in node.get_children():
		c.queue_free()
	if rate == null:
		node.visible = false
		return
	node.visible = true
	var cell := ItemCell.create()
	cell.setID(rate.itemId)
	cell.setItemSize(FORMULA_GIFT_SIZE)
	cell.setItemTouched(false)
	var amount := getFormulaAmount(rate.exchangeRateX10000)
	cell.setAmount(amount)
	# ItemCell keeps 4 characters ("12.53" -> "12"): show 2 decimals as is
	var shown := roundf(amount * 100) / 100
	if fmod(shown, 1.0) != 0 and cell._txtAmount:
		cell._txtAmount.text = "x" + str(shown)
		cell._txtAmount.visible = true
	node.add_child(cell)


## options side by side, centred on _nodeOptions
func _buildOptions() -> void:
	var mount: Control = ui("_nodeOptions")
	for c in mount.get_children():
		c.queue_free()
	_options = []
	var rates := NocIndexData.getInstance().getRewardConversionRates()
	var candle := _candle()
	var n := rates.size()
	var step := 0.0
	for i in n:
		var opt := RewardOption.create()
		opt.setData(rates[i].itemId, rates[i].exchangeRateX10000, candle)
		opt.setOnSelect(_onSelectItem)
		if step == 0:
			step = opt.getWidth() + OPTION_GAP_X
		opt.position = Vector2((i - (n - 1) * 0.5) * step, 0)
		mount.add_child(opt)
		_options.append(opt)


func _candle() -> float:
	var data := NocIndexData.getInstance()
	var rp = data.getRewardPreview()
	if rp and rp.totalAssetCandle:
		return rp.totalAssetCandle
	return data.getTotalAsset()


## highlight the pending choice (not re-read from the data)
func _refresh() -> void:
	if not visible:
		return
	var candle := _candle()
	_updateChooseLabel(candle)
	for opt in _options:
		opt.updateAmount(candle)
		opt.setSelected(opt.getItemId() == _selectedItemId)
	_updateDoneState()


func _updateDoneState() -> void:
	(ui("_btnDone") as Control).visible = _selectedItemId != _initialItemId or NocIndexData.getInstance().isTutorialActive()


func _updateChooseLabel(candle: float) -> void:
	ui("_txtChooseLabel").setString(Localization.text("txt_noc_index_reward_popup_choose") \
		.replace("%d", MeowUtils.formatNumber(candle, 7, true)).replace("{icon}", CANDLE_ICON_TAG))


func _onSelectItem(itemId: int) -> void:
	_onSelectItemBase(itemId)
	if tutOnSelect.is_valid():
		tutOnSelect.call(itemId)


func _onSelectItemBase(itemId: int) -> void:
	if _tutorialInputState != null and (_tutorialDoneOnly or itemId != _tutorialAllowedItemId):
		return
	if _selectedItemId == itemId:
		return
	_selectedItemId = itemId
	for opt in _options:
		opt.setSelected(opt.getItemId() == itemId)
	_updateDoneState()


## tutorial: only option `itemId` (0 = none) or only "Đổi"; the black layer still eats the rest
func setTutorialInputTarget(itemId: int, doneEnabled: bool) -> void:
	if _tutorialInputState == null:
		var optionStates := []
		for o in _options:
			optionStates.append((o.ui("_panelContainer") as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE)
		_tutorialInputState = {options = optionStates, done = _isTouchOn(ui("_btnDone")), close = _isTouchOn(ui("_btnClose"))}
	_tutorialAllowedItemId = itemId
	_tutorialDoneOnly = doneEnabled
	for o in _options:
		o.setInputEnabled(not doneEnabled and o.getItemId() == itemId)
	_setTouch(ui("_btnDone"), doneEnabled)
	_setTouch(ui("_btnClose"), false)


func clearTutorialInputTarget() -> void:
	var state = _tutorialInputState
	for i in _options.size():
		_options[i].setInputEnabled(state.options[i] if state and i < state.options.size() else true)
	_setTouch(ui("_btnDone"), state.done if state else true)
	_setTouch(ui("_btnClose"), state.close if state else true)
	_tutorialInputState = null
	_tutorialAllowedItemId = 0
	_tutorialDoneOnly = false


## the tutorial hooks off: the normal behaviour again
func clearTutorialHooks() -> void:
	tutOnSelect = Callable()
	tutOnDone = Callable()
	tutCommit = Callable()
	tutBlockClose = false


func _isTouchOn(c: Control) -> bool:
	return c.mouse_filter != Control.MOUSE_FILTER_IGNORE


func _setTouch(c: Control, on: bool) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


func _commitSelection() -> void:
	if tutCommit.is_valid():
		tutCommit.call()
		return
	var data := NocIndexData.getInstance()
	if _selectedItemId == data.getSelectedRewardItemId():
		return
	data.setSelectedRewardItemId(_selectedItemId)
	NocIndexNetworkHandler.getInstance().sendSelectRewardType(_selectedItemId)


func _onDone() -> void:
	if tutOnDone.is_valid():
		tutOnDone.call()
		return
	onDoneBase()


func onDoneBase() -> void:
	if _tutorialInputState != null and not _tutorialDoneOnly:
		return
	_commitSelection()
	hidePopup()


## embedded: pops in place over a black layer; the header goes in front of the body while it is open
func showPopup() -> void:
	visible = true
	_prepareData()
	_showBlackLayer()
	_bringHeaderFront()
	var p: Control = ui("_panelContainer")
	if _animTween:
		_animTween.kill()
	p.scale = Vector2.ONE * 0.6
	p.modulate.a = 0
	_animTween = p.create_tween().set_parallel()
	_animTween.tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_animTween.tween_property(p, "modulate:a", 1.0, 0.15)


func hidePopup() -> void:
	_restoreHeader()
	_hideBlackLayer()
	var p: Control = ui("_panelContainer")
	if _animTween:
		_animTween.kill()
	_animTween = p.create_tween()
	_animTween.tween_property(p, "scale", Vector2.ONE * 0.6, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_animTween.parallel().tween_property(p, "modulate:a", 0.0, 0.12)
	_animTween.tween_callback(func():
		p.scale = Vector2.ONE
		p.modulate.a = 1
		visible = false)


## full-screen black layer (top level: screen coordinates), swallows touches, tap = close
func _showBlackLayer() -> void:
	if not _blackLayer:
		_blackLayer = ColorRect.new()
		_blackLayer.name = "blackLayer"
		_blackLayer.color = Color.BLACK
		# not top_level: a top level item draws and takes input apart from its siblings, so it covered the popup
		# itself (dimmed it and ate the option taps); the first child is drawn under the popup and picked last
		_blackLayer.mouse_filter = Control.MOUSE_FILTER_STOP
		_blackLayer.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_onBtnCloseClicked())
		add_child(_blackLayer)
		move_child(_blackLayer, 0)
	# the whole screen in this popup's space (it sits in the header, maybe scaled)
	var inv := get_global_transform().affine_inverse()
	_blackLayer.position = inv * Vector2.ZERO
	_blackLayer.size = inv.basis_xform(get_viewport_rect().size)
	_blackLayer.visible = true
	_blackLayer.mouse_filter = Control.MOUSE_FILTER_STOP
	_blackLayer.modulate.a = 0
	_blackLayer.create_tween().tween_property(_blackLayer, "modulate:a", BLACK_OPACITY / 255.0, 0.15)


func _hideBlackLayer() -> void:
	if not _blackLayer:
		return
	_blackLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := _blackLayer.create_tween()
	t.tween_property(_blackLayer, "modulate:a", 0.0, 0.12)
	t.tween_callback(func(): _blackLayer.visible = false)


## the popup lives in the header: draw / pick it above the body (_layoutBody comes later in the tree)
func _bringHeaderFront() -> void:
	var scene = NocIndexManager.getInstance().getScene()
	if not scene or not is_instance_valid(scene._header) or NocIndexData.getInstance().isTutorialActive():
		return
	var h: Control = scene._header
	if _headerIndex < 0:
		_headerIndex = h.get_index()
	h.get_parent().move_child(h, -1)


func _restoreHeader() -> void:
	if _headerIndex < 0:
		return
	var scene = NocIndexManager.getInstance().getScene()
	if scene and is_instance_valid(scene._header):
		var h: Control = scene._header
		h.get_parent().move_child(h, _headerIndex)
	_headerIndex = -1


## NocIndexRewardOption: one reward choice (icon + estimate); the panel is the button
class RewardOption extends BaseNode:
	const ICON_SIZE := Vector2(54, 54)

	var _itemId := 0
	var _rateX10000 := 0.0
	var _onSelect: Callable = Callable()

	static func create() -> RewardOption:
		var o := RewardOption.new()
		o.syncAllChild(Ccs.NocIndexRewardOption)
		NocIndexUi.pressable(o.ui("_panelContainer"), o._onClick)
		if o.hasUi("_imgSelected"):
			(o.ui("_imgSelected") as Control).visible = false
		return o

	func getWidth() -> float:
		return (ui("_panelContainer") as Control).size.x

	func setOnSelect(fn: Callable) -> void: _onSelect = fn
	func getItemId() -> int: return _itemId

	func setInputEnabled(enabled: bool) -> void:
		(ui("_panelContainer") as Control).mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE

	func setData(itemId: int, rateX10000: float, candle: float) -> void:
		_itemId = itemId
		_rateX10000 = rateX10000
		_buildIcon(itemId)
		updateAmount(candle)

	func updateAmount(candle: float) -> void:
		(ui("_txtAmount") as Label).text = MeowUtils.formatNumber(NocIndexUtils.estimateRewardByRate(candle, _rateX10000), 7, true)

	func _buildIcon(itemId: int) -> void:
		var mount: Control = ui("_nodeIcon")
		for c in mount.get_children():
			c.queue_free()
		var cell := ItemCell.create()
		cell.setID(itemId)
		cell.setItemSize(ICON_SIZE)
		cell.setItemTouched(false)
		cell.setAmount(0)
		mount.add_child(cell)

	## the green tick frame of the chosen option (not in this layout version, like in the JS build)
	func setSelected(sel: bool) -> void:
		if hasUi("_imgSelected"):
			(ui("_imgSelected") as Control).visible = sel

	func _onClick() -> void:
		if _onSelect.is_valid():
			_onSelect.call(_itemId)
