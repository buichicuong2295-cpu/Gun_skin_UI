## RecommendUpdatePopup — ported from src/game/recommend-update/view/RecommendUpdatePopup.js
## (layout Res.ccs_popup_recommend_update): "a new version of <game> is out". "Update" opens the store link
## (OS.shell_open, cc.Application.openURL) and tells the server (UPDATE). Not forced: it then closes, and a tap
## outside / back closes it too. Forced: nothing closes it.
class_name RecommendUpdatePopup
extends PopupBehavior

const POPUP_NAME := "RECOMMEND_UPDATE_POPUP"  # CONSTANTS.NODE_NAME.RECOMMEND_UPDATE_POPUP


## showPopup(hideCallback): on the running scene, once; 1 when shown, -1 otherwise
static func showPopup(hideCallback: Callable = Callable()) -> int:
	var parent := PopupManager.getParentForPopup()
	if parent == null or not is_instance_valid(parent) or parent.has_node(POPUP_NAME):
		return -1
	var popup := RecommendUpdatePopup.new()
	popup.name = POPUP_NAME
	popup.setHideCallback(hideCallback)
	parent.add_child(popup)
	popup.show_popup()
	return 1


func _init() -> void:
	super()
	syncAllChild(Res.ccs_popup_recommend_update)
	_initPopup(200)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnUpdate") as BaseButton).pressed.connect(_onBtnUpdateClicked)
	_localize()


func _localize() -> void:
	var label := ui("_labelUpdate") as Label
	label.text = Localization.text("txt_update")
	(ui("_labelNote") as Label).text = Localization.text("txt_update_notify").replace("@appName@", Localization.text("GAME_NAME"))
	TextUtils.fitTextWidth(label, (ui("_btnUpdate") as Control).size.x * 0.85)
	Utility.reloadImageTexture(ui("_imgTextUpdate"), "txt_update_ngay.png")
	Utility.reloadImageTexture(ui("_imgTextNewVersion"), "txt_ica_phien_ban_moi.png")
	var logo := getImageLogo()
	if logo != "":
		Utility.reloadImageTexture(ui("_imgAppLogo"), logo)


func _onBtnUpdateClicked() -> void:
	var data := RecommendUpdateData.getInstance()
	var deepLink := data.getDeepLinkUpdate()
	if deepLink == "":
		push_warning("RecommendUpdate: deep link must not be empty!!!")
	else:
		OS.shell_open(deepLink)
		RecommendUpdateNetworkHandler.getInstance().sendRecommendUpdateInfo(RecommendUpdateNetworkHandler.ACTION.UPDATE)
	if not data.isForced():
		hide_popup()


## onEnterTransitionDidFinish: forced -> the back key and the taps outside do nothing
func _onShowDone() -> void:
	super()
	if RecommendUpdateData.getInstance().isForced():
		removeEventListeners()


static func getImageLogo() -> String:
	if GC.DEFAULT_LANGUAGE == LangsConfig.VN:  # gc.ORIGINAL_MARKET
		return "app_logo_vn.png"
	return ""
