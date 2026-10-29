## Settings + gift code offline: lobby menu -> GuiSettingNew (music / sound sliders drive Sound, battery-saving toggle
## drives FPS), naming (invalid name, fake PROFILE_NAMING success refreshes the settings) and rename popups, language
## popup, lobby menu -> gift code popup (empty code error, fake GIFT_CODE_REQ failure / success answers).
## Sound / FPS settings are restored at the end. No packet is sent.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_setting.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _click(c: Control, pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	c.gui_input.emit(e)


## a server packet: header (controller 1, id, error 0) + payload
func _packet(id: int, fill: Callable) -> PackedByteArray:
	var p := OutPacket.new(id)
	p.putByte(1)
	p.putShort(id)
	p.putByte(0)
	fill.call(p)
	return p.getData()


func _openMenu(lobby: LobbyLayer) -> PopupMenu_:
	lobby.showMenuSettingLayer()
	await _wait(0.5)
	return lobby.get_node_or_null("_nodeMenu") as PopupMenu_


func _menuButton(menu: PopupMenu_, btn_name: String) -> BaseButton:
	return (menu.ui("_imgPopup") as Control).get_node_or_null(btn_name) as BaseButton


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var oldMusic: float = Sound.music.volumeScale
	var oldSfx: float = Sound.sfx.volumeScale
	FPS.loadSetting()
	var oldFps := FPS.FREE_MODE_FPS
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 785000 + randi() % 1000
	lm.getMyUserInfo()["userName"] = ""
	lm.getMyUserInfo()["level"] = 120
	lm.getData()["timesEnterMenu"] = 1
	lm.getData()["namingCnt"] = 0
	lm.getData()["renamePrice"] = 100000
	SystemModule.GAME_FUNCTION["USE_GIFT_CODE"] = true
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await _wait(1.2)
	var lobby := get_tree().current_scene as LobbyLayer

	# ── settings from the lobby menu ──
	var menu := await _openMenu(lobby)
	_check("lobby menu open", menu != null)
	# the frame's caps (150 + 125) fit once the menu grows past them, sliced with the frame insets (not the layout's
	# clamped 124 + 103), unsliced below
	var imgPopup := menu.ui("_imgPopup") as NinePatchRect
	var fits := imgPopup.size.y >= 275
	_check("menu frame insets (%d px)" % imgPopup.size.y, imgPopup.patch_margin_top == (150 if fits else 0)
		and imgPopup.patch_margin_bottom == (125 if fits else 0) and imgPopup.patch_margin_left == 99)
	await _shot("menu_open")
	var btnSetting := _menuButton(menu, "_btnSetting")
	_check("menu setting reddot (no name yet)", btnSetting != null and (btnSetting.get_node("reddot") as CanvasItem).visible)
	btnSetting.pressed.emit()
	await _wait(0.6)
	var setting := GuiSettingNew.getSettingLayer(lobby)
	_check("setting layer open", setting != null and setting.visible)
	if setting == null:
		return _fail
	_check("id shown without a name", (setting.ui("_labelName") as Label).text == str(lm.getMyUserInfo()["userId"])
		and (setting.ui("_imgEditNameReddot") as CanvasItem).visible)
	_check("version string", (setting.ui("_txtVersion") as Label).text.begins_with(str(GC.CLIENT_VERSION) + ".vn."))
	_check("no privacy policy in VN", not (setting.ui("_btnPrivacyPolicy") as CanvasItem).visible)
	_check("language enabled (vn listLang has 2)", not (setting.ui("_btnLanguage") as BaseButton).disabled)
	await _shot("setting_open")

	# music slider: tap at 75% of the bar, then drag to 40%
	var sm: SoundSlider = setting._sliderMusic
	var bg: Control = sm.ui("_layoutBackground")
	_click(bg, Vector2(bg.size.x * 0.75, bg.size.y * 0.5), true)
	_click(bg, Vector2(bg.size.x * 0.75, bg.size.y * 0.5), false)
	_check("music slider tap -> 75", is_equal_approx(Sound.music.volumeScale, 0.75)
		and (setting.ui("_txtMusicVolume") as Label).text == "75")
	sm.setPercent(40)
	_check("music slider 40 -> Sound.music 0.4 saved", is_equal_approx(Sound.music.volumeScale, 0.4)
		and is_equal_approx(UserData.getNumberFromKey("BGM_VOL_SCALE", -1), 0.4))
	setting._sliderSound.setPercent(0)
	_check("sound slider 0 -> sfx off", Sound.sfx.volumeScale == 0 and not Sound.sfx.isEnabled
		and (setting.ui("_txtSoundVolume") as Label).text == "0")
	setting._sliderSound.setPercent(80)
	_check("sound slider 80 -> sfx on", is_equal_approx(Sound.sfx.volumeScale, 0.8) and Sound.sfx.isEnabled)
	await _wait(0.2)
	await _shot("setting_sliders")

	# battery saving toggle (FPS 30 / 60)
	var fpsToggle: CustomToggleButtonWithText = setting._fpsToggle
	FPS.setFreemodeFPS(60)
	fpsToggle.setState(CustomToggleButtonWithText.STATE.OFF)
	var fbg: Control = fpsToggle.ui("_imgBackground")
	_click(fbg, fbg.size * 0.5, true)
	_click(fbg, fbg.size * 0.5, false)
	await _wait(0.8)
	_check("fps toggle on -> 30", FPS.FREE_MODE_FPS == 30 and fpsToggle.getState() == CustomToggleButtonWithText.STATE.ON)
	await _shot("setting_fps_on")
	fpsToggle.onTouchBackground()
	await _wait(0.8)
	_check("fps toggle off -> 60", FPS.FREE_MODE_FPS == 60 and fpsToggle.getState() == CustomToggleButtonWithText.STATE.OFF)

	# naming (no name yet)
	(setting.ui("_btnEditName") as BaseButton).pressed.emit()
	await _wait(0.6)
	var naming := lobby.get_node_or_null(GuiNaming.LAYER_NAME) as GuiNaming
	_check("naming popup", naming != null and (naming.ui("labelNote") as Label).text.contains("4 - 32"))
	await _shot("setting_naming")
	if naming:
		naming.textField.text = "ab"
		naming.onBtnConfirmClicked()
		await _wait(0.4)
		_check("short name -> invalid name popup", lobby.get_node_or_null("popup_invalid_name") != null)
		await _shot("setting_naming_invalid")
		var inv := lobby.get_node_or_null("popup_invalid_name")
		if inv:
			inv.queue_free()
	var newName := "Ngu Dan Test"
	var ok := SystemModule.getInstance().onGameMessage(PacketId.PROFILE_NAMING, _packet(PacketId.PROFILE_NAMING, func(p: OutPacket):
		p.putByte(1)
		p.putDouble(123456)
		p.putString(newName)
		p.putByte(1)
		p.putInt(100000)))
	await _wait(0.6)
	_check("naming success handled", ok and int(lm.getData()["namingCnt"]) == 1 and lm.getMyUserInfo()["userName"] == newName)
	_check("naming popup closed", lobby.get_node_or_null(GuiNaming.LAYER_NAME) == null)
	_check("setting refreshed with the name", (setting.ui("_labelName") as Label).text == newName
		and not (setting.ui("_imgEditNameReddot") as CanvasItem).visible
		and (setting.ui("_txtNameTitle") as Label).text.begins_with(Localization.text("txt_name")))
	await _shot("setting_named")
	for c in lobby.get_children():
		if c is PopupInformWithEmo:
			c.queue_free()
	await _wait(0.2)

	# rename (has a name)
	(setting.ui("_btnEditName") as BaseButton).pressed.emit()
	await _wait(0.6)
	var rename := lobby.get_node_or_null(GuiRename.LAYER_NAME) as GuiRename
	_check("rename popup", rename != null and rename._textPrice.getInnerString().contains("100"))
	await _shot("setting_rename")
	if rename:
		rename.textField.text = newName
		rename.onBtnConfirmClicked()
		await _wait(0.4)
		_check("same name -> this is your name", lobby.get_node_or_null("PopupThisIsYourName") != null)
		var p2 := lobby.get_node_or_null("PopupThisIsYourName")
		if p2:
			p2.queue_free()
		rename.runActionDisappear()
	# a failing answer
	SystemModule.getInstance().onGameMessage(PacketId.PROFILE_NAMING, _packet(PacketId.PROFILE_NAMING, func(p: OutPacket):
		p.putByte(-2)
		p.putDouble(0)
		p.putString("")
		p.putByte(1)
		p.putInt(0)))
	await _wait(0.5)
	var existed := false
	for c in lobby.get_children():
		if c is PopupInformWithEmo:
			existed = true
			c.queue_free()
	_check("name existed -> message", existed)

	# language popup
	(setting.ui("_btnLanguage") as BaseButton).pressed.emit()
	await _wait(0.6)
	var lang := lobby.get_node_or_null(PopupLanguage.POPUP_NAME) as PopupLanguage
	_check("language popup with 2 languages", lang != null and lang._listButton.size() == 2 and lang._currenntIndex == 0)
	await _shot("setting_language")
	if lang:
		lang.onChooseLanguage(1)
		_check("choose english", lang._currenntIndex == 1 and (lang._listButton[1].get_node("status") as CanvasItem).visible
			and not (lang._listButton[0].get_node("status") as CanvasItem).visible)
		lang.onChooseLanguage(0)
		lang._onBtnConfirmClicked()  # same language -> just closes
		await _wait(0.6)
		_check("language popup closed", not is_instance_valid(lang) or not lang.is_inside_tree())

	setting._onBtnCloseClicked()
	await _wait(0.6)
	_check("setting closed", GuiSettingNew.getSettingLayer(lobby) == null)

	# ── gift code from the lobby menu ──
	menu = await _openMenu(lobby)
	var btnGift := _menuButton(menu, "_btnGiftCode") if menu else null
	_check("gift code button (USE_GIFT_CODE)", btnGift != null)
	if btnGift:
		btnGift.pressed.emit()
	await _wait(0.6)
	var code := SystemModule.getInstance()._getGuiCode()
	_check("gift code popup", code != null)
	if code == null:
		return _fail
	await _shot("giftcode_open")
	(code.ui("btnOk") as BaseButton).pressed.emit()
	await _wait(0.1)
	_check("empty code -> error", (code.ui("labelInfo") as Label).text == Localization.text("giftcode_input"))
	code.fieldCode.text = "TESTCODE"
	(code.ui("btnOk") as BaseButton).disabled = true  # as after a send (no packet sent here)
	SystemModule.getInstance().onGameMessage(PacketId.GIFT_CODE_REQ, _packet(PacketId.GIFT_CODE_REQ, func(p: OutPacket):
		p.putByte(GiftCodeData.GIFT_CODE_FAIL_ALREADY_USED)))
	await _wait(0.6)
	_check("failure -> error on the popup, send enabled", (code.ui("labelInfo") as Label).text == Localization.text("gift_code_fail_already_use_text")
		and not (code.ui("btnOk") as BaseButton).disabled)
	await _shot("giftcode_fail")
	SystemModule.getInstance().onGameMessage(PacketId.GIFT_CODE_REQ, _packet(PacketId.GIFT_CODE_REQ, func(p: OutPacket):
		p.putByte(GiftCodeData.GIFT_CODE_SUCCESS)))
	await _wait(0.6)
	_check("success -> popup closed", SystemModule.getInstance()._getGuiCode() == null)
	var informed := false
	for c in get_tree().current_scene.get_children():
		if c is PopupInformWithEmo:
			informed = informed or c._originMessage == Localization.text("gift_code_success_text")
	_check("success message", informed)
	await _shot("giftcode_success")

	# restore the user's settings
	Sound.setBGMVolumeScale(oldMusic)
	Sound.setSFXVolumeScale(oldSfx)
	FPS.setFreemodeFPS(oldFps)
	lm.getData()["namingCnt"] = 0
	return _fail
