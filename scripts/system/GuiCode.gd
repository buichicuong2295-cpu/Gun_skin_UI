## GuiCode — ported from src/game/system/ui/GuiCode.js (layout Res.gCode; SystemModule.showCode)
## Gift code input: code edit box, send (GIFT_CODE_REQ via SystemModule.sendReqGetGift); the answer
## (SystemModule.cmdReceiveCodeResp) closes it with a message on success or shows the error here (shake).
## JS keeps one retained instance; here a new popup is created per showCode (SystemModule.guiCode points at it).
class_name GuiCode
extends PopupBehavior

const LAYER_NAME := "GuiCode"
const COMMON_TEXT_COLOR := Color8(10, 83, 119)  # Utility.setCommonColorText
const FIELD_COLOR := Color8(182, 235, 254)
const FIELD_FONT_SIZE := 30
const SHAKE_DX := 20.0
const SHAKE_TIME := 0.05

var fieldCode: LineEdit = null
var _shakeTween: Tween = null
var _bgrX := NAN  # imageBgr x at rest (read on the first shake, after layout)


func _init() -> void:
	super()
	syncAllChild(Res.gCode)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(150)
	GuiNaming.setTitleGUI(ui("labelTitle"))
	Utility.setTextColor(ui("labelGuide"), COMMON_TEXT_COLOR)
	Utility.setTextBtnOrange(ui("labelBtnOkTitle"))
	var bgr: Control = ui("imageBgr")
	bgr.mouse_filter = Control.MOUSE_FILTER_STOP  # setSwallowTouches + setTouchEnabled
	localize()
	createEditBox()
	(ui("labelInfo") as Label).text = ""
	(ui("btnOk") as BaseButton).disabled = false


## Utility.creatEditBox over imageCode: font 30, light blue, "touch to input" placeholder
func createEditBox() -> void:
	if fieldCode:
		fieldCode.queue_free()
	fieldCode = GuiSendMessage.createEditBox(ui("imageCode"), Localization.text("touch_to_input"), FIELD_FONT_SIZE, FIELD_COLOR)
	fieldCode.name = "fieldCode"
	fieldCode.text = ""


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnOk"):
		if fieldCode.text == "":
			setError(Localization.text("giftcode_input"))
			return
		(ui("btnOk") as BaseButton).disabled = true
		(ui("labelInfo") as Label).text = ""
		SystemManager.showProcessing()  # PoolFunction.SYSTEM_SHOW_DISABLE_SCREEN
		sendReqGetGift(fieldCode.text)


func sendReqGetGift(code: String) -> void:
	SystemModule.getInstance().sendReqGetGift(code)


## the error under the field, the send button back on, a shake
func setError(text: String) -> void:
	if not is_instance_valid(ui("labelInfo")):
		return
	(ui("labelInfo") as Label).text = text
	(ui("btnOk") as BaseButton).disabled = false
	if text == "":
		return
	fxNotice()


## noticeAction: x + 20, x - 20, x, three times (0.05 s each)
func fxNotice() -> void:
	var bgr: Control = ui("imageBgr")
	if _shakeTween and _shakeTween.is_valid():
		_shakeTween.kill()
	if is_nan(_bgrX):
		_bgrX = bgr.position.x
	bgr.position.x = _bgrX
	_shakeTween = bgr.create_tween()
	for i in 3:
		_shakeTween.tween_property(bgr, "position:x", _bgrX + SHAKE_DX, SHAKE_TIME)
		_shakeTween.tween_property(bgr, "position:x", _bgrX - SHAKE_DX, SHAKE_TIME)
		_shakeTween.tween_property(bgr, "position:x", _bgrX, SHAKE_TIME)


func localize() -> void:
	(ui("labelTitle") as Label).text = Localization.text("giftcode_title_text").to_upper()
	(ui("labelGuide") as Label).text = Localization.text("code_input_text")
	(ui("labelBtnOkTitle") as Label).text = Localization.text("txt_send")
	if GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		Utility._settings(ui("labelBtnOkTitle")).font_size = 25


func hideGui() -> void:
	hide_popup()
