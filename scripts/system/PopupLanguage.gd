## PopupLanguage — ported from src/game/system/ui/GuiChooseLanguage.js (PopupLanguage + ButtonLanguage, layout Ccs.PopupLanguage)
## The market's languages (config.json listLang) as buttons, two per row (a lone last one centred); confirm sends
## SYSTEM_CHANGE_LANGUAGE, the success answer (SystemModule.onChangeLanguageResponse -> onChangeLanguage) swaps the
## text file, caches the choice and dispatches EVENT_LOCALIZE.
## The language's text sheets (replaceTextSheet: title images with text) are swapped by Localization.replaceTextSheet.
class_name PopupLanguage
extends PopupBehavior

const POPUP_NAME := "PopupLanguage"
const N_ITEMS_PER_ROW := 2
const DY := 20.0
const ROW_H := 80.0
const BTN_FILE := "Button_Blue.png"

var _currenntIndex := 0
var _currentLanguage := 0
var _listButton: Array = []  # TextureButton (ButtonLanguage), meta "lang"
var _listLang: Array = []
var _defaultLang := 0
var _scrollList: ScrollList = null


## PopupLanguage.showPopup(callback): one on the running scene
static func showPopup(callback: Callable = Callable()) -> PopupLanguage:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := PopupLanguage.new()
	popup.setHideCallback(callback)
	PopupManager.showLayer(popup, POPUP_NAME, parent)
	return popup


## ClientConfig.getListLang / getDefaultLanguage: the market's config.json
static func _config() -> Dictionary:
	var path := GC.marketPath("config.json")
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func getListLang() -> Array:
	var l = _config().get("listLang", [])
	var out := []
	if l is Array:
		for v in l:
			out.append(int(v))
	return out


static func getDefaultLanguage() -> int:
	return int(_config().get("defaultLang", GC.DEFAULT_LANGUAGE))


## gc.getLanguageName
static func getLanguageName(lang: int) -> String:
	match lang:
		LangsConfig.VN: return "Tiếng Việt"
		LangsConfig.MM: return "မြန်မာစာ"
		LangsConfig.TH: return "ไทย"
		LangsConfig.PH, LangsConfig.GL, LangsConfig.US, LangsConfig.SG: return "English"
		LangsConfig.BR, LangsConfig.AR: return "Português"
		LangsConfig.ID: return "Bahasa Indonesia"
		LangsConfig.MX, LangsConfig.CO, LangsConfig.CL, LangsConfig.PE, LangsConfig.ES: return "Español"
		LangsConfig.IN: return "हिन्दी"
		LangsConfig.MY: return "Bahasa Melayu"
		LangsConfig.RU: return "Русский"
		LangsConfig.SA: return "العربية"
		LangsConfig.TR: return "Türkçe"
		LangsConfig.TW: return "繁體中文"
		LangsConfig.CN: return "简体中文"
	return "English"


func _init() -> void:
	super()
	syncAllChild(Ccs.PopupLanguage)
	_btnClose = ui("_btnClose") as BaseButton
	_initPopup(210)
	_initState()
	(ui("_btnConfirm") as BaseButton).pressed.connect(_onBtnConfirmClicked)
	_initData()
	_localize()


## the language list needs the ScrollList ready (in the tree)
func _ready() -> void:
	super()
	_initLanguages()


func _initState() -> void:
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_imgTitle") as Control).scale = Vector2(1.2, 1.2)
	_btnClose.visible = false


func _initData() -> void:
	_currenntIndex = 0
	_currentLanguage = 0
	_listButton = []
	_listLang = getListLang()
	_defaultLang = getDefaultLanguage()


func _initLanguages() -> void:
	var useLanguage := int(UserData.getNumberFromKey("cache_language", -1))
	if useLanguage < 0:
		useLanguage = _defaultLang
	var listView: Control = ui("_listViewMain")
	var rows := ceili(_listLang.size() / float(N_ITEMS_PER_ROW))
	if rows <= 3:
		adjust(rows)
	_scrollList = ScrollList.new()
	_scrollList.size = listView.size
	_scrollList.custom_minimum_size = listView.size
	_scrollList.separation = 0
	_scrollList.scroll_enabled = rows > 3  # setBounceEnabled(false) when it fits
	listView.add_child(_scrollList)
	var row: Control = null
	for i in _listLang.size():
		var lang: int = _listLang[i]
		if lang == useLanguage:
			_currenntIndex = i
			_currentLanguage = i
		var btn := _createButton(lang)
		btn.pressed.connect(onChooseLanguage.bind(i))
		_listButton.append(btn)
		if i % N_ITEMS_PER_ROW == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.custom_minimum_size = Vector2(listView.size.x, btn.size.y + DY)
			row.size = row.custom_minimum_size
			_scrollList.add_item(row)
		row.add_child(btn)
		# two columns; a lone last button is centred (JS: lastButton.x += layout.width * 0.25)
		var col := i % N_ITEMS_PER_ROW
		var cx := row.size.x * (0.25 + 0.5 * col)
		if col == 0 and i == _listLang.size() - 1:
			cx = row.size.x * 0.5
		btn.position = Vector2(cx, row.size.y * 0.5) - btn.size * 0.5
	onChooseLanguage(_currenntIndex)


## ButtonLanguage: blue button, language name (25, outline, fit 140), check mark top-right
func _createButton(lang: int) -> TextureButton:
	var btn := TextureButton.new()
	btn.texture_normal = ResMgr.getTexture(BTN_FILE)
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_SCALE
	btn.size = btn.texture_normal.get_size() if btn.texture_normal else Vector2(200, 70)
	btn.pivot_offset = btn.size * 0.5
	btn.name = "lang_%d" % lang
	btn.set_meta(&"lang", lang)
	_wireButton(btn)
	var bw := btn.size.x
	var bh := btn.size.y
	var text := Utility.createText(getLanguageName(lang), 25)
	Utility.setOutline(text, Color.BLACK, 1)
	var ls := Utility._settings(text)
	ls.shadow_color = Color.BLACK
	ls.shadow_offset = Vector2(0, 2)
	text.name = "text"
	btn.add_child(text)
	TextUtils.fitTextWidth(text, 140)
	Utility.setCenter(text, Vector2(bw * 0.5, bh * 0.6), bh)
	# the flag icon (gc.getFlagByLang) is hidden in JS
	var status := TextureRect.new()
	status.name = "status"
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.texture = ResMgr.getTexture("ui_btn_check.png")
	if status.texture:
		status.size = status.texture.get_size()
	status.scale = Vector2(0.55, 0.55)
	btn.add_child(status)
	Utility.setCenter(status, Vector2(bw * 0.95, bh * 0.88), bh)
	return btn


## up to 3 rows: the popup shrinks to 500 + 80 per extra row
func adjust(row: int) -> void:
	var popup: Control = ui("_imgPopup")
	var h := 500 + (row - 1) * ROW_H
	UIUtils.setCocosHeight(popup, h)
	UIUtils.setCocosY(_btnClose, h * 0.92)
	UIUtils.setCocosY(ui("_imgRibbon"), h * 0.88)
	UIUtils.setCocosY(ui("_btnConfirm"), h * (0.17 - row * 0.015))
	var listView: Control = ui("_listViewMain")
	UIUtils.setCocosY(listView, h * 0.45)
	UIUtils.setCocosHeight(listView, row * ROW_H)


func _localize() -> void:
	(ui("_txtConfirm") as Label).text = Localization.text("txt_confirm")
	Utility.reloadImageTexture(ui("_imgTitle"), "title_language.png")


func disabledAll() -> void:
	for btn in _listButton:
		(btn.get_node("status") as CanvasItem).visible = false
		btn.self_modulate = Color8(185, 185, 185)


func onChooseLanguage(index: int) -> void:
	if index < 0 or index >= _listButton.size():
		return
	disabledAll()
	var btn: TextureButton = _listButton[index]
	(btn.get_node("status") as CanvasItem).visible = true
	btn.self_modulate = Color.WHITE
	_currenntIndex = index


func _onBtnConfirmClicked() -> void:
	if _currenntIndex == _currentLanguage:
		_onBtnCloseClicked()
		return
	SystemModule.getInstance().sendChangeLanguageRequest(int(_listButton[_currenntIndex].get_meta(&"lang")))


## the server accepted: swap the texts, remember the choice, relocalize, send the profile again
func onChangeLanguage() -> void:
	if _currentLanguage == _currenntIndex:
		return
	_currentLanguage = _currenntIndex
	var languageCode := int(_listButton[_currentLanguage].get_meta(&"lang"))
	Localization.replaceTextSheet(languageCode)
	UserData.setNumberFromKey("reddot_change_language", ShopModule.getCurrentNumOfDays())
	UserData.setNumberFromKey("cache_language", languageCode)
	# setOptionLanguage: the cached language (in listLang) becomes the game language
	Localization.changeLanguage(languageCode)
	Localization.setLanguage(languageCode)
	EventBus.dispatchCustomEvent(CustomEvent.EVENT_LOCALIZE)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	hide_popup()
