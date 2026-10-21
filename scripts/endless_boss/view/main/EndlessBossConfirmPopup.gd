## EndlessBossConfirmPopup — ported from src/game/endless-boss/view/main/EndlessBossConfirmPopup.js
## Yes / no popup of the boss mode (plain or rich message).
class_name EndlessBossConfirmPopup
extends PopupBehavior

var _yesCallback: Callable = Callable()
var _noCallback: Callable = Callable()


static func _create(parent: Node) -> EndlessBossConfirmPopup:
	var p := EndlessBossConfirmPopup.new()
	p.syncAllChild(Ccs.EndlessBossConfirmPopup)
	p._initPopup(0)
	(p.ui("_txtYes") as Label).text = Localization.text("ok_text")
	(p.ui("_txtNo") as Label).text = Localization.text("cancel_text")
	(p.ui("_htmlTxtMessage") as Control).visible = false
	GameUtils.initPressableWidget(p.ui("_imgBtnYes"), p._onBtnYesPressed)
	GameUtils.initPressableWidget(p.ui("_imgBtnNo"), p._onBtnNoPressed)
	PopupManager.showLayer(p, "EndlessBossConfirmPopup", parent)
	return p


static func showPopupQuit(parent: Node, callback: Callable, message: String) -> EndlessBossConfirmPopup:
	var p := _create(parent)
	p.setYesCallback(callback)
	p.setMessage(message)
	return p


static func showPopupConfirm(parent: Node, yesCallback: Callable, noCallback: Callable, message: String) -> EndlessBossConfirmPopup:
	var p := _create(parent)
	p.setYesCallback(yesCallback)
	p.setNoCallback(noCallback)
	p.setMessage(message)
	return p


## the rich text message node (inline images, colours)
static func showPopupConfirmHtml(parent: Node, yesCallback: Callable, noCallback: Callable, message: String) -> EndlessBossConfirmPopup:
	var p := _create(parent)
	p.setYesCallback(yesCallback)
	p.setNoCallback(noCallback)
	p.setHtmlMessage(message)
	return p


func _onBtnYesPressed() -> void:
	_onBtnCloseClicked()
	if _yesCallback.is_valid():
		_yesCallback.call()


func _onBtnNoPressed() -> void:
	_onBtnCloseClicked()
	if _noCallback.is_valid():
		_noCallback.call()


func setYesCallback(cb: Callable) -> void: _yesCallback = cb
func setNoCallback(cb: Callable) -> void: _noCallback = cb


## message: a localization key (or text)
func setMessage(message: String) -> void:
	(ui("_txtMessage") as Control).visible = true
	(ui("_htmlTxtMessage") as Control).visible = false
	EndlessBossUi._setText(ui("_txtMessage"), Localization.text(message))


func setHtmlMessage(message: String) -> void:
	(ui("_txtMessage") as Control).visible = false
	(ui("_htmlTxtMessage") as Control).visible = true
	EndlessBossUi._setText(ui("_htmlTxtMessage"), HtmlText.richTextStrToHtmlStr(Localization.text(message)))


func setStringYes(s: String) -> void:
	(ui("_txtYes") as Label).text = Localization.text(s)


func setStringNo(s: String) -> void:
	(ui("_txtNo") as Label).text = Localization.text(s)
