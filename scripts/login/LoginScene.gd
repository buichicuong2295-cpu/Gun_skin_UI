## LoginScene — ported from src/login/view/LoginScene.js (LoginScene + LoginLayer)
## Loading background (cover), black 50% layer and the login layout (hidden until popupLogin), ID login on non-live
## servers (opened right away on local). Facebook / Google: LoginManager.loginFacebook / loginGoogle (SocialLogin, the
## GodotFacebook / zps_firebase plugins); without the plugin (desktop / editor) the button says "not available".
## The first LOGIN screen of the app runs LoginManager.start (autoLogin: the cached session key, else the popup).
class_name LoginScene
extends Control

var _bgr: TextureRect
var _blackBgr: ColorRect
var _ccs: BaseNode
var _popupLayer: Control
var _idLoginLayer: IDLoginLayer = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initBgr()
	_initCCS()
	_initPopupLayer()
	_initByServer()


## UIUtils.fitBgr: centred, scaled to cover the screen
func _initBgr() -> void:
	_bgr = TextureRect.new()
	_bgr.texture = load(Res.background_loading)
	_bgr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bgr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bgr)
	_blackBgr = ColorRect.new()
	_blackBgr.color = Color(0, 0, 0, 0.5)
	_blackBgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackBgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blackBgr.visible = false
	add_child(_blackBgr)


func _initCCS() -> void:
	_ccs = BaseNode.new()
	_ccs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ccs)
	_ccs.syncAllChild(Res.login_layer_ccs)
	var img_popup: Control = _ccs.ui("_imgPopup")
	UIUtils.loadTexture(_ccs.ui("_imgTitle"), "title_dang_nhap.png")
	(_ccs.ui("_txtFacebook") as Label).text = Localization.text("TXT_FACEBOOK")
	(_ccs.ui("_txtGoogle") as Label).text = Localization.text("TXT_GOOGLE")
	(_ccs.ui("_btnFacebook") as BaseButton).pressed.connect(_onBtnFacebookClicked)
	(_ccs.ui("_btnGoogle") as BaseButton).pressed.connect(_onBtnGoogleClicked)
	(_ccs.ui("_btnIDLogin") as BaseButton).pressed.connect(_popupIDLogin)
	# not RU: no OK / VK buttons, Facebook + Google moved to 45% of the popup height
	_ccs.ui("_btnOK").visible = false
	_ccs.ui("_btnVK").visible = false
	UIUtils.setCocosY(_ccs.ui("_btnGoogle"), 0.45 * img_popup.size.y)
	UIUtils.setCocosY(_ccs.ui("_btnFacebook"), 0.45 * img_popup.size.y)
	_ccs.visible = false


func _initPopupLayer() -> void:
	_popupLayer = Control.new()
	_popupLayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popupLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_popupLayer)


## _initByServer + LoginManager.start (JS: ScreenMgr LOGIN -> autoLogin when not local; _initDelegate setLoginLayer)
func _initByServer() -> void:
	LoginManager.getInstance().setLoginLayer(self)
	if GC.isLiveBuild():
		_ccs.ui("_btnIDLogin").visible = false
	elif GC.isLocal():
		initLocalLogin()
		return
	if not LoginManager.getInstance().start():
		popupLogin()


func _exit_tree() -> void:
	if LoginManager.getInstance().getLoginLayer() == self:
		LoginManager.getInstance().setLoginLayer(null)


func _onBtnFacebookClicked() -> void:
	if not SocialLogin.getInstance().hasFacebook():
		PopupManager.showPopupUnavailable()
		return
	LoginManager.getInstance().loginFacebook()


func _onBtnGoogleClicked() -> void:
	if not SocialLogin.getInstance().hasGoogle():
		PopupManager.showPopupUnavailable()
		return
	LoginManager.getInstance().loginGoogle()


func _popupIDLogin() -> void:
	if is_instance_valid(_idLoginLayer):
		_idLoginLayer.show_popup()
	else:
		_idLoginLayer = IDLoginLayer.new()
		_popupLayer.add_child(_idLoginLayer)
		_idLoginLayer.setKeepOnHide(true)


func setCCSVisible(v: bool) -> void:
	_ccs.visible = v


func initLocalLogin() -> void:
	_popupIDLogin()
	_blackBgr.visible = true
	_ccs.visible = true
	_idLoginLayer.removeEventListeners()


func popupLogin() -> void:
	_blackBgr.visible = true
	_ccs.visible = true
