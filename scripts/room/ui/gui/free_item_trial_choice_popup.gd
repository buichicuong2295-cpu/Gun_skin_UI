## FreeItemTrialChoicePopup — ported from src/game/room/ui/gui/FreeItemTrialChoicePopup.js
## (_ccs.FreeItemTrialChoicePopup + PopupBehavior): pick one of the trial options the server sent (1 or 2 guns, the
## first free item). Confirm stores the flight start, then SELECT; the flight starts on the ACTIVE response
## (RoomModule.onFreeItemTrialResponse). Close / outside asks FreeItemTrialDismissConfirmPopup, then DISMISS (the
## offer is locked on the server for the current new day).
class_name FreeItemTrialChoicePopup
extends PopupBehavior

const POPUP_NAME := "FreeItemTrialChoicePopup"

var _trial = null
var _selectedOptionIndex := 0
var _isSubmitting := false
var _panel: Control
var _optionLeft: FreeItemTrialOptionNode
var _optionRight: FreeItemTrialOptionNode
var _btnConfirm: BaseButton


## showPopup(trial): the shown one is reused
static func showPopup(trial) -> FreeItemTrialChoicePopup:
	var popup := PopupManager.showLayerClass(FreeItemTrialChoicePopup, POPUP_NAME, true) as FreeItemTrialChoicePopup
	if popup:
		popup.setTrial(trial)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.FreeItemTrialChoicePopup)
	_panel = ui("_panel")
	_optionLeft = FreeItemTrialOptionNode.fromNode(ui("_optionLeft"))
	_optionRight = FreeItemTrialOptionNode.fromNode(ui("_optionRight"))
	_btnConfirm = ui("_btnConfirm")
	_initPopup(180)
	_initEvents()
	_localize()


func _initEvents() -> void:
	_optionLeft.setPressedCallback(_onOptionPressed.bind(0))
	_optionRight.setPressedCallback(_onOptionPressed.bind(1))
	_btnConfirm.pressed.connect(_onBtnConfirmPressed)


func _localize() -> void:
	(ui("_txtHeader") as Label).text = Localization.text(FreeItemTrialUIUtils.TEXT_KEY.HEADER)
	(ui("_txtDescription") as Label).text = Localization.text(FreeItemTrialUIUtils.TEXT_KEY.DESCRIPTION)
	(ui("_txtConfirm") as Label).text = Localization.text("txt_confirm")


func ovr_rootNode() -> Control:
	return _panel


func setTrial(trial) -> void:
	_trial = trial
	_setInteractionEnabled(true)
	var options: Array = trial.get("options", []) if trial else []
	if options.size() < 1:
		return
	# the server supports several free items; the popup art has one slot, so the first configured item shows (the HUD
	# still shows them all)
	var itemId := FreeItemTrialUIUtils.getFirstFreeItemId(trial)
	_optionLeft.setInfo(options[0], itemId)
	_optionRight.node.visible = options.size() > 1
	if options.size() > 1:
		_optionRight.setInfo(options[1], itemId)
	else:
		# setPositionX((panel.width - option.width) * 0.5) on the option anchor point (its centre), as in the JS
		_optionLeft.node.position.x = (_panel.size.x - _optionLeft.getWidth()) * 0.5
	_onOptionPressed(0)
	var itemName := ItemUtils.getName(itemId) if itemId else ""
	(ui("_txtTitle") as Label).text = Localization.text(FreeItemTrialUIUtils.TEXT_KEY.TITLE).replace("@itemName@", itemName)


func _onOptionPressed(index: int) -> void:
	if _isSubmitting or _trial == null or index >= (_trial.get("options", []) as Array).size():
		return
	_selectedOptionIndex = index
	_optionLeft.setSelected(index == 0)
	_optionRight.setSelected(index == 1)


func _onBtnConfirmPressed() -> void:
	if _isSubmitting or _trial == null:
		return
	var options: Array = _trial.get("options", [])
	if _selectedOptionIndex >= options.size():
		return
	var option: Dictionary = options[_selectedOptionIndex]
	var selectedNode := _optionLeft if _selectedOptionIndex == 0 else _optionRight
	var source := selectedNode.getTrialEffectSource()
	var roomModule := RoomModule.getInstance()
	# the start comes from the layout while the popup is still shown; the flight waits for the server ACTIVE state
	roomModule.prepareFreeItemTrialSelectionEffect({
		"optionIndex": _selectedOptionIndex,
		"gunPower": int(option.get("gunPower", 0)),
		"itemId": FreeItemTrialUIUtils.getFirstFreeItemId(_trial),
		"gunWorldPos": source["gunWorldPos"],
	})
	_setInteractionEnabled(false)
	roomModule.requestFreeItemTrial(ProtoEnum.ingame.FreeItemTrialAction.FREE_ITEM_TRIAL_ACTION_SELECT, _selectedOptionIndex)


func _setInteractionEnabled(enabled: bool) -> void:
	_isSubmitting = not enabled
	_btnConfirm.disabled = not enabled
	_optionLeft.setInteractionEnabled(enabled)
	_optionRight.setInteractionEnabled(enabled)


## closing on the client is not enough: DISMISS locks the offer on the server for the current new day, so entering
## the room again does not show it
func _onDismissConfirmed() -> void:
	hide_popup()
	RoomModule.getInstance().requestFreeItemTrial(ProtoEnum.ingame.FreeItemTrialAction.FREE_ITEM_TRIAL_ACTION_DISMISS, 0)


func _onBtnCloseClicked() -> void:
	if _isSubmitting or _isShowing or _isHiding:
		return
	FreeItemTrialDismissConfirmPopup.showPopup(FreeItemTrialUIUtils.getFirstFreeItemId(_trial), _onDismissConfirmed)
