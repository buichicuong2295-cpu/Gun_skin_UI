## FreeItemTrialDismissConfirmPopup — ported from src/game/room/ui/gui/FreeItemTrialDismissConfirmPopup.js
## (_ccs.FreeItemTrialDismissConfirmPopup + PopupBehavior): "you really do not want the free <item>?" before the
## choice popup sends DISMISS. Yes = confirm, No / outside = cancel.
class_name FreeItemTrialDismissConfirmPopup
extends PopupBehavior

const POPUP_NAME := "FreeItemTrialDismissConfirmPopup"

var _confirmCallback := Callable()
var _cancelCallback := Callable()


## showPopup(itemId, confirmCallback, cancelCallback): the shown one is reused
static func showPopup(itemId: int, confirmCallback: Callable, cancelCallback: Callable = Callable()) -> FreeItemTrialDismissConfirmPopup:
	var popup := PopupManager.showLayerClass(FreeItemTrialDismissConfirmPopup, POPUP_NAME, true) as FreeItemTrialDismissConfirmPopup
	if popup:
		popup.setInfo(itemId, confirmCallback, cancelCallback)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.FreeItemTrialDismissConfirmPopup)
	_initPopup(180)
	_localize()
	(ui("_btnYes") as BaseButton).pressed.connect(_onBtnYesPressed)
	(ui("_btnNo") as BaseButton).pressed.connect(_onBtnNoPressed)


func _localize() -> void:
	(ui("_txtFree") as Label).text = Localization.text("txt_free")
	(ui("_txtYes") as Label).text = Localization.text("ok_text")
	(ui("_txtNo") as Label).text = Localization.text("cancel_text")


func ovr_rootNode() -> Control:
	return ui("_panel")


func setInfo(itemId: int, confirmCallback: Callable, cancelCallback: Callable = Callable()) -> void:
	var itemName := ItemUtils.getName(itemId) if itemId else ""
	(ui("_txtTitle") as Label).text = Localization.text(FreeItemTrialUIUtils.TEXT_KEY.DISMISS_CONFIRM).replace("@itemName@", itemName)
	_confirmCallback = confirmCallback
	_cancelCallback = cancelCallback
	FreeItemTrialUIUtils.setItemIcon(ui("_imgItem"), itemId)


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
