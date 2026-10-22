## GuiSettingNew — ported from src/game/system/ui/GuiSettingNew.js (layout Ccs.PopupSetting; MenuLayer.showSettingLayer)
## The settings popup: name / id (+ rename or naming), music and sound volume sliders (toggles on iOS), battery
## saving (30 fps free mode), language, logout, fanpage, privacy policy (not in VN), version; cheat buttons off live.
## Added to the lobby as "setting_layer" (MenuLayer.getSettingLayer: the naming response refreshes it).
class_name GuiSettingNew
extends PopupBehavior

const LAYER_NAME := "setting_layer"
const PRIVACY_URL := "https://play.zing.vn/privacy"  # GAME_CONFIG.PRIVACY_URL
const TOGGLE_X := 130.5
const TEXT_MAX_WIDTH := 140.0
const NAME_MAX_WIDTH := 185.0

var _toggleWidgets: Array = []
var _musicToggle: CustomToggleButtonWithText = null
var _sfxToggle: CustomToggleButtonWithText = null
var _fpsToggle: CustomToggleButtonWithText = null
var _sliderMusic: SoundSlider = null
var _sliderSound: SoundSlider = null
var _texts: Array = []


## MenuLayer.showSettingLayer: one per lobby (getSettingLayer)
static func showSettingLayer(parent: Node = null) -> GuiSettingNew:
	if parent == null:
		parent = ScreenMgr.getCurrScreen()
	if parent == null:
		return null
	if getSettingLayer(parent):
		return null
	var layer := GuiSettingNew.new()
	layer.name = LAYER_NAME
	PopupManager.showLayer(layer, LAYER_NAME, parent)
	return layer


## MenuLayer.getSettingLayer
static func getSettingLayer(parent: Node = null) -> GuiSettingNew:
	if parent == null:
		parent = ScreenMgr.getCurrScreen()
	if parent == null:
		return null
	return parent.get_node_or_null(LAYER_NAME) as GuiSettingNew


func _init() -> void:
	super()
	_initCCS()
	_initBgr(180)
	_initState()
	_initListener()
	_initEventListeners()
	_initVersion()
	_toggleWidgets = []
	_initFPSToggle()
	_initStateButton()
	_initUserName()
	if not isIos():
		_initSliderSoundAndMusic()
	else:
		_initToggleSoundAndMusic()
	_localize()


static func isIos() -> bool:
	return OS.get_name() == "iOS"


# ──────────────────────── Init ────────────────────────

func _initCCS() -> void:
	syncAllChild(Ccs.PopupSetting)
	_btnClose = ui("_btnClose") as BaseButton
	_texts = [ui("_txtLogout"), ui("_labelMusic"), ui("_labelSound"), ui("_labelFPS"), ui("_txtFanpage"),
		ui("_txtLanguage"), ui("_txtPrivacyPolicy")]


func _initState() -> void:
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # setTouchEnabled + setSwallowTouches
	if GC.isLive():
		for n in ["_btnCheat", "_btnGuildCheat"]:
			var b: BaseButton = ui(n)
			b.disabled = true
			b.visible = false


func _initListener() -> void:
	_btnClose.pressed.connect(_onBtnCloseClicked)
	(ui("_btnEditName") as BaseButton).pressed.connect(_ontBtnEditNameClicked)
	(ui("_btnLogout") as BaseButton).pressed.connect(_onBtnLogoutClicked)
	(ui("_btnFanpage") as BaseButton).pressed.connect(_onBtnPageClicked)
	(ui("_btnLanguage") as BaseButton).pressed.connect(_onBtnLanguageClicked)
	var panel: Control = ui("_imgPanelName")
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(_onTapRelease.bind(_ontBtnEditNameClicked))
	(ui("_btnPrivacyPolicy") as BaseButton).pressed.connect(_onBtnPrivacyPolicyClicked)
	(ui("_btnCheat") as BaseButton).pressed.connect(_onBtnCheatClicked)
	(ui("_btnGuildCheat") as BaseButton).pressed.connect(_onBtnGuildCheatClicked)
	_addListeners()


func _addListeners() -> void:
	EventBus.addListenerToNode(self, CustomEvent.EVENT_LOCALIZE, func(_v): doEventLocalize())


func _initVersion() -> void:
	(ui("_txtVersion") as Label).text = getSettingVersionString()


## GameUtils.getSettingVersionString: <client version>.<country>.<server symbol>[.<server commit hash>]
static func getSettingVersionString() -> String:
	var symbols := {GC.SERVER_LOCAL: "lo", GC.SERVER_DEV: "de", GC.SERVER_SANDBOX: "sa", GC.SERVER_LIVE: "li",
		GC.SERVER_HAPPY: "ha"}
	var cfg: Dictionary = LangsConfig.CONFIG.get(GC.DEFAULT_LANGUAGE, LangsConfig.CONFIG[LangsConfig.VN])
	var text := "%d.%s.%s" % [GC.CLIENT_VERSION, cfg["countryCode"], symbols.get(GC.SERVER_ID, "")]
	var contentVersion := CdnUpdate.getContentVersion()  # GAME_CONFIG.SCRIPT_VERSION
	if contentVersion != "":
		text += "." + contentVersion
	var hash := str(LobbyModule.getInstance().getData().get("serverCommitHash", ""))
	if hash != "":
		text += "." + hash
	return text


## iOS: on / off toggles instead of the sliders (Sound.music / Sound.sfx setIsEnabled)
func _initToggleSoundAndMusic() -> void:
	(ui("_nodeMusicSlider") as Control).visible = false
	(ui("_nodeSoundSlider") as Control).visible = false
	_musicToggle = _addToggle(ui("_nodeMusic"), "_musicToggle", 0.0)
	_musicToggle.setState(CustomToggleButtonWithText.STATE.ON if Sound.music.isEnabled else CustomToggleButtonWithText.STATE.OFF)
	_musicToggle.setOnCallback(func(): Sound.setBGMVolumeScale(1.0))
	_musicToggle.setOffCallback(func(): Sound.setBGMVolumeScale(0.0))
	_sfxToggle = _addToggle(ui("_nodeSound"), "_sfxToggle", 0.0)
	_sfxToggle.setState(CustomToggleButtonWithText.STATE.ON if Sound.sfx.isEnabled else CustomToggleButtonWithText.STATE.OFF)
	_sfxToggle.setOnCallback(func(): Sound.setSFXVolumeScale(1.0))
	_sfxToggle.setOffCallback(func(): Sound.setSFXVolumeScale(0.0))


## the sliders write Sound.music / Sound.sfx setVolumeScale(percent / 100)
func _initSliderSoundAndMusic() -> void:
	_sliderMusic = SoundSlider.new()
	_sliderMusic.name = "_sliderMusic"
	(ui("_nodeMusicSlider") as Control).add_child(_sliderMusic)
	_sliderMusic.setOnChangeCallback(func(percent: float):
		var p := floori(percent)
		(ui("_txtMusicVolume") as Label).text = str(p)
		Sound.setBGMVolumeScale(p / 100.0))
	_sliderMusic.setPercent(Sound.music.volumeScale * 100)

	_sliderSound = SoundSlider.new()
	_sliderSound.name = "_sliderSound"
	(ui("_nodeSoundSlider") as Control).add_child(_sliderSound)
	_sliderSound.setOnChangeCallback(func(percent: float):
		var p := floori(percent)
		(ui("_txtSoundVolume") as Label).text = str(p)
		Sound.setSFXVolumeScale(p / 100.0))
	_sliderSound.setPercent(Sound.sfx.volumeScale * 100)


## battery saving: on = 30 fps in free mode, off = 60
func _initFPSToggle() -> void:
	var icon: Control = ui("_imgIconFPS")
	_fpsToggle = _addToggle(ui("_nodeFPS"), "_fpsToggle", UIUtils.getCocosY(icon))
	_fpsToggle.setState(CustomToggleButtonWithText.STATE.OFF if FPS.is60FPSFreemode() else CustomToggleButtonWithText.STATE.ON)
	_fpsToggle.setOnCallback(func(): FPS.setFreemodeFPS(30))
	_fpsToggle.setOffCallback(func(): FPS.setFreemodeFPS(60))


## a toggle at Cocos (130.5, y) of a zero-size node
func _addToggle(parent: Control, toggle_name: String, y: float) -> CustomToggleButtonWithText:
	var toggle := CustomToggleButtonWithText.new()
	toggle.name = toggle_name
	parent.add_child(toggle)
	toggle.position = UIUtils.cocosToLocal(parent, Vector2(TOGGLE_X, y))
	_toggleWidgets.append(toggle)
	return toggle


func _initUserName() -> void:
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	var hasName := int(lm.getData().get("namingCnt", 0)) > 0
	var key := "txt_name" if hasName else "txt_id"
	(ui("_txtNameTitle") as Label).text = Localization.text(key) + ": "
	var text := str(me.get("userName", "")) if hasName else str(me.get("userId", ""))
	(ui("_imgEditNameReddot") as Control).visible = not hasName
	var label: Label = ui("_labelName")
	# an auto-size Cocos text centred on its anchor (formatName fits it to 185, wider than the layout box)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text
	MeowUtils.formatName(label, NAME_MAX_WIDTH)


func refresh() -> void:
	_initStateButton()
	_initUserName()


func _initStateButton() -> void:
	_initStateBtnEditName()
	_initStateBtnLanguage()
	_initStateBtnLogOut()
	_initStateBtnFanPage()
	_initStateBtnPolicy()


func _initStateBtnEditName() -> void:
	var hasName := int(LobbyModule.getInstance().getData().get("namingCnt", 0)) > 0
	(ui("_imgEditNameReddot") as Control).visible = not hasName


## more than one language in the market config (ClientConfig.getListLang); the icon is gray when disabled
func _initStateBtnLanguage() -> void:
	var enable := PopupLanguage.getListLang().size() > 1
	(ui("_btnLanguage") as BaseButton).disabled = not enable
	(ui("_imgReddotLanguage") as Control).visible = false
	GameUtils.setGrayScaleEnabled(ui("_imgIconLanguage"), not enable)


func _initStateBtnLogOut() -> void:
	(ui("_imgReddotLogout") as Control).visible = false


func _initStateBtnFanPage() -> void:
	(ui("_imgReddotFanpage") as Control).visible = false


## no privacy policy in VN: logout moves to the middle
func _initStateBtnPolicy() -> void:
	var isVisible := GC.DEFAULT_LANGUAGE != LangsConfig.VN
	(ui("_btnPrivacyPolicy") as Control).visible = isVisible
	if not isVisible:
		UIUtils.setCocosX(ui("_btnLogout"), (ui("_imgPopup") as Control).size.x * 0.5)


func _setTextString(label_name: String, key: String, max_width: float = 0.0) -> void:
	var label: Label = ui(label_name)
	label.text = Localization.text(key)
	if max_width > 0:
		TextUtils.fitTextWidth(label, max_width)


func _localize() -> void:
	_setTextString("_txtLogout", "log_out_text", TEXT_MAX_WIDTH)
	_setTextString("_labelMusic", "TXT_BGM")
	_setTextString("_labelSound", "sound_text")
	_setTextString("_labelFPS", "txt_fps_setting", TEXT_MAX_WIDTH)
	_setTextString("_txtFanpage", "fanpage_text", TEXT_MAX_WIDTH)
	_setTextString("_txtLanguage", "txt_language", TEXT_MAX_WIDTH)
	_setTextString("_txtPrivacyPolicy", "txt_privacy_policy", TEXT_MAX_WIDTH)
	Utility.reloadImageTexture(ui("_imgTitle"), "title_cai_dat.png")
	for widget in _toggleWidgets:
		widget.setTextOn(Localization.text("txt_on"))
		widget.setTextOff(Localization.text("txt_off"))
	_initVersion()


func doEventLocalize() -> void:
	_localize()


# ──────────────────────── Events ────────────────────────

func _onBtnLanguageClicked() -> void:
	SystemModule.getInstance().showLanguage()


## rename (has a name: costs gold) or naming (first name, free)
func _ontBtnEditNameClicked() -> void:
	var hasName := int(LobbyModule.getInstance().getData().get("namingCnt", 0)) > 0
	var menuLayer := get_parent()
	if menuLayer:
		if hasName:
			GuiRename.addRenameLayer(menuLayer)
		else:
			GuiNaming.addNamingLayer(menuLayer)


func _onBtnLogoutClicked() -> void:
	LoginManager.getInstance().logout()


## gc.openFanpage -> Utility.openFacebookFanpage(id) (desktop: the web page)
func _onBtnPageClicked() -> void:
	OS.shell_open("https://www.facebook.com/" + str(GC.MARKET.get("fanpageID", LangsConfig.CONFIG[LangsConfig.VN]["fanpageID"])))


func _onBtnPrivacyPolicyClicked() -> void:
	OS.shell_open(PRIVACY_URL)


## game.cheat.showView (CheatModule.showView also hides the lobby setting layer)
func _onBtnCheatClicked() -> void:
	CheatModule.getInstance().showView()
	hide_popup()


func _onBtnGuildCheatClicked() -> void:
	GuildManager.getInstance().showCheatMenu(self)
