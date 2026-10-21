## PopupMenu — ported from src/game/system/ui/PopupMenu.js (layout Ccs.PopupMenu_; class PopupMenu_ because
## PopupMenu is a Godot class). Lobby menu button drop-down: setting, fish library, map saga, gift code, cheat, logout.
## The popup grows from _btnMenu, placed on the lobby's _btnSetting (show(position)).
## Setting -> GuiSettingNew (LobbyScene.showSettingLayer), gift code -> SystemModule.showCode (GuiCode).
## Cheat (non-live) -> CheatModule.showView (the cheat menu).
class_name PopupMenu_
extends PopupBehavior

const BTN_DY := 80.0
const MARGIN := 15.0
const MIN_HEIGHT := 120.0

var _btns: Array = []
var _btnCount := 0
var _iconReddotSetting: Control = null


func _init() -> void:
	super()
	syncAllChild(Ccs.PopupMenu_)
	name = "_nodeMenu"
	_initPopup()
	_initEvent()
	_addBtns()
	_layout()


func _initEvent() -> void:
	(ui("_btnMenu") as BaseButton).pressed.connect(func(): hide_popup())
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)


## show(position): position = the lobby button's centre (global)
func showAt(global_center: Vector2) -> void:
	var b: Control = ui("_btnMenu")
	b.global_position = global_center - b.pivot_offset
	show_popup()


func ovr_rootNode() -> Control:
	return ui("_btnMenu")


func _addBtns() -> void:
	_btns = []
	_btnCount = 0
	_addBtnSetting()
	_addBtnFishLibrary()
	_addBtnMapLibrary()
	_addBtnGiftCode()
	_addBtnCheat()
	_addBtnLogout()


func _addBtnSetting() -> void:
	var uis := _addBtn("btn_menu.png", "icon_setting.png", "txt_setting", func():
		GuiSettingNew.showSettingLayer()  # LobbyScene.instance.showSettingLayer()
		hide_popup(), "_btnSetting")
	var hasName: bool = int(LobbyModule.getInstance()._data.get("namingCnt", 0)) > 0
	_iconReddotSetting = uis["reddot"]
	_iconReddotSetting.visible = not hasName


func _addBtnFishLibrary() -> void:
	_addBtn("btn_menu.png", "icon_fishlib.png", "text_fish_lib", _onBtnFishLibClicked, "_btnFishLib")


func _addBtnMapLibrary() -> void:
	_addBtn("btn_menu.png", "icon_member_tut_6.png", "map_saga", func():
		MapSagaModule.getInstance().showMainPopup()
		hide_popup(), "_btnSaga")


func _addBtnCheat() -> void:
	if not GC.isLive():
		_addBtn("btn_menu.png", "icon_gift_red.png", "Chit", func():
			CheatModule.getInstance().showView()  # game.cheat.showView
			hide_popup(), "_btnChit")


func _addBtnGiftCode() -> void:
	if SystemModule.isOn("USE_GIFT_CODE"):
		_addBtn("btn_menu.png", "icon_giftcode_2.png", "code_text", func():
			SystemModule.getInstance().showCode()
			hide_popup(), "_btnGiftCode")


func _addBtnLogout() -> void:
	_addBtn("btn_menu.png", "icon_logout.png", "log_out_text", func():
		hide_popup()
		LoginManager.getInstance().logout(), "_btnLogout")


func _addBtn(buttonFile: String, iconFile: String, key: String, callback: Callable, btn_name: String = "button") -> Dictionary:
	var button := TextureButton.new()
	button.texture_normal = ResMgr.getTexture(buttonFile)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.size = button.texture_normal.get_size() if button.texture_normal else Vector2(240, 70)
	button.pivot_offset = button.size * 0.5
	button.name = btn_name
	button.pressed.connect(callback)
	_wireButton(button)
	(ui("_imgPopup") as Control).add_child(button)
	var bw := button.size.x
	var bh := button.size.y

	var icon := TextureRect.new()
	icon.name = "icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture = ResMgr.getTexture(iconFile)
	if icon.texture:
		icon.size = icon.texture.get_size()
	button.add_child(icon)
	Utility.setCenter(icon, Vector2(bw * 0.17, bh * 0.55), bh)
	# fitMax then fitMin(force) -> the icon fits in 55 x 55
	if icon.size.x > 0 and icon.size.y > 0:
		var s := minf(55 / icon.size.x, 55 / icon.size.y)
		icon.scale = Vector2(s, s)

	var text := Utility.createText(Localization.text(key), 28)
	Utility.setOutline(text, Color.BLACK, 1)
	var ls := Utility._settings(text)
	ls.shadow_color = Color.BLACK
	ls.shadow_offset = Vector2(1, 1)  # cc.size(1, -1), y up
	text.name = "text"
	button.add_child(text)
	TextUtils.fitTextWidth(text, 155)
	Utility.setCenter(text, Vector2(bw * 0.65, bh * 0.55), bh)

	var reddot := TextureRect.new()
	reddot.name = "reddot"
	reddot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reddot.texture = ResMgr.getTexture("icon_reddot.png")
	if reddot.texture:
		reddot.size = reddot.texture.get_size()
	reddot.visible = false
	button.add_child(reddot)
	Utility.setCenter(reddot, Vector2(bw * 0.95, bh * 0.92), bh)

	_btnCount += 1
	_btns.append(button)
	return {"button": button, "icon": icon, "reddot": reddot, "text": text}


## height = margin * 2 + n * dy (min 120); buttons from the top, dy apart (_imgPopup is anchored at its top)
func _layout() -> void:
	var popup: Control = ui("_imgPopup")
	var height := maxf(MARGIN * 2 + _btns.size() * BTN_DY, MIN_HEIGHT)
	UIUtils.setCocosHeight(popup, height)
	var by := height - 55
	var bx := popup.size.x * 0.5
	for button in _btns:
		button.position = Vector2(bx, height - by) - button.size * 0.5
		by -= BTN_DY


## TODO(GĐ3): FishLibLayer.showLayer(LobbyScene.instance, FishLibTabIndex.FishLib)
func _onBtnFishLibClicked() -> void:
	FishLibLayer.showLayer(ScreenMgr.getCurrScreen(), FishConstant.FishLibTabIndex["FishLib"])
	hide_popup()
