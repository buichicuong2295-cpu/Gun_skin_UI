## GuildInformPopup — ported from src/game/guild/view/GuildInformPopup.js (layout Ccs.GuildInformPopup): a guild
## notice: congratulation title image, a title line, the badge and the guild name, OK (its own function first).
## GuildManager builds it: created / position changed / "your request is completed".
class_name GuildInformPopup
extends PopupBehavior

var _okFunc := Callable()
var _imgPopup: Control
var _imgTitle: Control
var _btnOk: BaseButton
var _txtOk: Label
var _imgBadge: Control
var _txtTitle: Label
var _txtGuildName: Label


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildInformPopup)
	_imgPopup = ui("_imgPopup")
	_imgTitle = ui("_imgTitle")
	_btnOk = ui("_btnOk")
	_txtOk = ui("_txtOk")
	_imgBadge = ui("_imgBadge")
	_txtTitle = ui("_txtTitle")
	_txtGuildName = ui("_txtGuildName")
	_initPopup()
	_btnOk.pressed.connect(_onBtnOKClicked)
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched
	_localize()


func _localize() -> void:
	_txtOk.text = Localization.text("txt_ok")
	TextUtils.fitTextWidth(_txtOk, _btnOk.size.x * 0.9)
	Utility.reloadImageTexture(_imgTitle, "chucmung_orange.png")


func ovr_rootNode() -> Control:
	return _imgPopup


func _onBtnOKClicked() -> void:
	if _okFunc.is_valid():
		_okFunc.call()
	hide_popup()


func setTitle(title: String) -> void:
	_txtTitle.text = title
	TextUtils.fitTextWidth(_txtTitle, _imgPopup.size.x * 0.9)


func setGuildName(s: String) -> void:
	_txtGuildName.text = s


func setBadge(icon: String) -> void:
	Utility.reloadImageTexture(_imgBadge, icon)


func setOkFunc(f: Callable) -> void:
	_okFunc = f


func setTitleVisible(v: bool) -> void:
	_imgTitle.visible = v


func setImageTitle(img: String) -> void:
	Utility.reloadImageTexture(_imgTitle, img)


func setTxtOK(s: String) -> void:
	if is_instance_valid(_txtOk):
		_txtOk.text = s
		TextUtils.fitTextWidth(_txtOk, _btnOk.size.x * 0.9)
