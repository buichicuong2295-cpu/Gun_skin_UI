## EndlessBossBuyAmount — the amount part shared by EndlessBossShopBuyPopup.js and EndlessBossChestRatePopup.js
## (no JS counterpart: both carry the same code) Edit box (typing = a LineEdit over the _editBox panel), +/- buttons
## (a press steps once, holding repeats every 0.05 s after 0.2 s), clamp 1..max affordable, total flame cost, "left
## today", buy button grey when it cannot buy.
class_name EndlessBossBuyAmount
extends RefCounted

const UPDATE_INTERVAL := 0.05
const HOLD_DELAY := 0.2

var _popup: BaseNode = null
var _inventory: EndlessBossInventoryData = null
var _data: EndlessBossShopData.ShopPack = null
var _value := 1
var _edit: LineEdit = null
var _isIncreasing := false
var _holdTimer: Timer = null
var _holdCounter := 0.0
## extra refresh of the owner (item amount)
var onChanged: Callable = Callable()


func _init(popup: BaseNode) -> void:
	_popup = popup
	_inventory = EndlessBossManager.getInstance().getData().getInventory()
	_setupEditBox()
	for n in ["_imgBtnIncrease", "_imgBtnDecrease"]:
		var btn: Control = popup.ui(n)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.pivot_offset = btn.size * 0.5
		btn.gui_input.connect(_onAdjustInput.bind(btn))
	_holdTimer = Timer.new()
	_holdTimer.wait_time = UPDATE_INTERVAL
	_holdTimer.timeout.connect(_scheduleUpdateAmount)
	popup.add_child(_holdTimer)


## the cc EditBox: a numeric LineEdit over the box; the display label shows the value
func _setupEditBox() -> void:
	var box: Control = _popup.ui("_editBox")
	_edit = LineEdit.new()
	_edit.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edit.flat = true
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_edit.add_theme_color_override("font_color", Color(1, 1, 1, 0))
	_edit.add_theme_color_override("caret_color", Color(1, 1, 1, 0))
	_edit.text_submitted.connect(func(_t): _onEditReturn())
	_edit.focus_exited.connect(_onEditReturn)
	_edit.text_changed.connect(func(t): (_popup.ui("_txtEditBoxTextDisplay") as Label).text = t)
	box.add_child(_edit)


func setData(data: EndlessBossShopData.ShopPack) -> void:
	_data = data
	_value = 1
	updateNumbers()


func getValue() -> int:
	return clampi(_value, 1, getMaxAmountCanBuy())


func _onEditReturn() -> void:
	_value = int(_edit.text) if _edit.text.is_valid_int() else 1
	updateNumbers()


func updateNumbers() -> void:
	if not _data:
		return
	_value = getValue()
	_edit.text = str(_value)
	(_popup.ui("_txtEditBoxTextDisplay") as Label).text = MeowUtils.formatNumber(_value, 13)
	_calcTotalPrice()
	_updateLimit()
	if onChanged.is_valid():
		onChanged.call()
	if not _canUpdateAmount():
		_stopUpdateAmount()


func _calcTotalPrice() -> void:
	var txt: Label = _popup.ui("_txtCost")
	txt.text = MeowUtils.formatNumber(getTotalCost(_value), 13)
	txt.size = txt.get_combined_minimum_size()
	EndlessBossUi.alignCenterNodes([txt, _popup.ui("_imgCostIcon")], 5)
	_setButtonEnabled(_popup.ui("_imgBtnBuy"), canBuy(), false)
	_setButtonEnabled(_popup.ui("_imgBtnDecrease"), _value > 1)
	_setButtonEnabled(_popup.ui("_imgBtnIncrease"), _value < getMaxAmountCanBuy())


## at least 1 (the buy button then explains why not)
func getMaxAmountCanBuy() -> int:
	if not _data or _data.getFlameCost() <= 0:
		return 1
	var maxAmount := mini(floori(_inventory.getFlame() / _data.getFlameCost()), _data.getRemainBuyCount())
	return 1 if maxAmount <= 0 else maxAmount


func getTotalCost(amount: int) -> float:
	return _data.getFlameCost() * amount


func canBuy() -> bool:
	return _inventory.getFlame() >= getTotalCost(getValue()) and _data.getRemainBuyCount() > 0


func _setButtonEnabled(btn: Control, enabled: bool, setTouch: bool = true) -> void:
	GameUtils.setGrayScaleEnabled(btn, not enabled)
	if setTouch:
		btn.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


func _updateLimit() -> void:
	var txt: Label = _popup.ui("_txtLimitSale")
	var limit := _data.getLimitPerDay()
	if limit >= 9007199254740991:
		txt.visible = false
		return
	var remain := maxi(0, _data.getRemainBuyCount() - getValue())
	txt.text = Localization.text("txt_remain_2").replace("{amount}",
		MeowUtils.formatNumber(remain, 13) + "/" + MeowUtils.formatNumber(limit, 13))
	txt.visible = true


func _onAdjustInput(e: InputEvent, btn: Control) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if e.pressed:
		_isIncreasing = btn == _popup.ui("_imgBtnIncrease")
		_updateAmount()
		var t := btn.create_tween()
		if _canUpdateAmount():
			_holdCounter = 0
			_holdTimer.start()
			t.tween_property(btn, "scale", Vector2.ONE * 0.9, 0.15)
		else:
			t.tween_property(btn, "scale", Vector2.ONE * 0.9, 0.15)
			t.tween_property(btn, "scale", Vector2.ONE, 0.15)
	else:
		_stopUpdateAmount()


## the user holds a bit before it repeats
func _scheduleUpdateAmount() -> void:
	if _holdCounter >= HOLD_DELAY:
		_updateAmount()
	_holdCounter += UPDATE_INTERVAL


func _stopUpdateAmount() -> void:
	if is_instance_valid(_holdTimer):
		_holdTimer.stop()
	for n in ["_imgBtnIncrease", "_imgBtnDecrease"]:
		var btn: Control = _popup.ui(n)
		btn.create_tween().tween_property(btn, "scale", Vector2.ONE, 0.15)


func _updateAmount() -> void:
	if _isIncreasing and _canIncrease():
		_value += 1
	elif not _isIncreasing and _canDecrease():
		_value -= 1
	updateNumbers()


func _canUpdateAmount() -> bool:
	return _canIncrease() if _isIncreasing else _canDecrease()


func _canDecrease() -> bool:
	return getValue() > 1


func _canIncrease() -> bool:
	return getValue() < getMaxAmountCanBuy()


func resetToOne() -> void:
	_value = 1
	updateNumbers()


## buy = the request; else the tooltip (not enough flame / no buy left today)
func onBuyPressed(shopTab) -> void:
	if canBuy():
		if shopTab:
			shopTab.setIsWaitingBuyResponse(true)
		EndlessBossManager.getInstance().getNetwork().sendShopBuy(_data.getPackID(), getValue())
		return
	var key := "txt_not_enough_flame" if _data.getRemainBuyCount() > 0 else "txt_out_of_buy_today"
	(_popup.ui("_txtBuyTooltip") as Label).text = Localization.text(key)
	EndlessBossUi.showThenHideTooltip(_popup.ui("_imgBuyTooltip"))
