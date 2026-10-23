## FreeItemTrialConfirmPopup — ported from src/game/room/ui/gui/FreeItemTrialConfirmPopup.js
## (_ccs.FreeItemTrialConfirmPopup + PopupBehavior): "leaving the room ends the free item now" with the item and its
## countdown (RoomScene.onBtnQuitClicked while an active trial has time left). Yes = leave, No / outside = stay.
class_name FreeItemTrialConfirmPopup
extends PopupBehavior

const POPUP_NAME := "FreeItemTrialConfirmPopup"

var _confirmCallback := Callable()
var _cancelCallback := Callable()
var _expireAt := 0.0
var _panel: Control
var _txtWarning: HtmlText
var _itemInfo: FreeItemTrialItemNode
var _timer: Timer


## showLeave(trial, confirmCallback, cancelCallback): the shown one is reused
static func showLeave(trial, confirmCallback: Callable, cancelCallback: Callable = Callable()) -> FreeItemTrialConfirmPopup:
	var popup := PopupManager.showLayerClass(FreeItemTrialConfirmPopup, POPUP_NAME, true) as FreeItemTrialConfirmPopup
	if popup:
		popup.setInfo(trial, confirmCallback, cancelCallback)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.FreeItemTrialConfirmPopup)
	_panel = ui("_panel")
	# HtmlText.createFromText keeps the left edge of the text box (the JS sets it back to warningLeft)
	_txtWarning = HtmlText.createFromText(ui("_txtWarning"))
	_txtWarning.setHorizontalAlign(HtmlText.Align.LEFT)
	_txtWarning.setVerticalAlign(HtmlText.Align.CENTER)
	_nodes["_txtWarning"] = _txtWarning
	_itemInfo = FreeItemTrialItemNode.fromNode(ui("_itemInfo"))
	_timer = Timer.new()
	_timer.name = "countdownTimer"
	_timer.wait_time = 1.0
	_timer.timeout.connect(_updateCountdown)
	add_child(_timer)
	_initPopup(180)
	(ui("_btnYes") as BaseButton).pressed.connect(_onBtnYesPressed)
	(ui("_btnNo") as BaseButton).pressed.connect(_onBtnNoPressed)
	_localize()


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("notice_confirm_leave_zone")
	(ui("_txtYes") as Label).text = Localization.text("ok_text")
	(ui("_txtNo") as Label).text = Localization.text("cancel_text")


func ovr_rootNode() -> Control:
	return _panel


func setInfo(trial, confirmCallback: Callable, cancelCallback: Callable = Callable()) -> void:
	var itemId := FreeItemTrialUIUtils.getFirstFreeItemId(trial)
	var itemName := ItemUtils.getName(itemId) if itemId else ""
	_txtWarning.setString(Localization.text(FreeItemTrialUIUtils.TEXT_KEY.LEAVE_WARNING).replace("@itemName@", itemName))
	_confirmCallback = confirmCallback
	_cancelCallback = cancelCallback
	_expireAt = float(trial.get("expireAt", 0)) if trial else 0.0
	_itemInfo.setItem(itemId)
	_updateCountdown()
	_timer.stop()
	if _timer.is_inside_tree():
		_timer.start()


func _updateCountdown() -> void:
	var remainSeconds := maxf(0, (_expireAt - RoomModule.nowMs()) / 1000.0)
	_itemInfo.setCountdownSeconds(remainSeconds)
	if remainSeconds <= 0:
		_timer.stop()


func _dismiss(callback: Callable) -> void:
	if _isShowing or _isHiding:
		return
	_close()
	if callback.is_valid():
		callback.call()


func _onBtnYesPressed() -> void:
	_dismiss(_confirmCallback)


func _onBtnNoPressed() -> void:
	_dismiss(_cancelCallback)


func _onBtnCloseClicked() -> void:
	_dismiss(_cancelCallback)


func _onHide() -> void:
	_timer.stop()
	super._onHide()
