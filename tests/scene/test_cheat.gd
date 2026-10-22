## Cheat tools offline: the lobby menu's "Chit" button opens the cheat menu (sections, collapse, quick value +
## add gold / set level, raw command, item picker by tab, token picker), a fake CHEAT_SUCCESSFUL, the guild cheat menu
## (calc points, collapse), the assistive touch widget (menu) and the test UI side panel.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_cheat.gd [shot_dir]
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


## a tap on a CheatMenuUtils.onTap widget (press + release at the same point)
func _tap(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.global_position = p
		e.position = p
		c.gui_input.emit(e)


## CHEAT_SUCCESSFUL: [controller, cmd hi, cmd lo, error] bool result, string command, string fullCommand
static func _cheatPacket(command: String, fullCommand: String) -> PackedByteArray:
	var id := PacketId.CHEAT_SUCCESSFUL
	var b := PackedByteArray([1, id >> 8, id & 255, 0, 1])
	for s in [command, fullCommand]:
		var u: PackedByteArray = (s as String).to_utf8_buffer()
		b.append_array(PackedByteArray([u.size() >> 8, u.size() & 255]))
		b.append_array(u)
	return b


func _sent() -> Array:
	return CheatModule.getInstance().getHandler().sentCommands


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 786000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 50
	lm.getMyUserInfo()["gold"] = 5000.0
	lm.getData()["timesEnterMenu"] = 1
	_check("not live", CheatModule.getInstance().isEnabled())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.5).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	for c in lobby.get_children():
		if c is PopupBehavior:
			c.queue_free()
	lobby._funcsQueue.clear()
	await get_tree().process_frame

	# lobby menu -> Chit
	lobby.showMenuSettingLayer()
	await get_tree().create_timer(0.4).timeout
	var menu: PopupMenu_ = null
	for c in lobby.get_children():
		if c is PopupMenu_:
			menu = c
	var btnChit: BaseButton = menu.find_child("_btnChit", true, false) if menu else null
	_check("menu has the cheat button", btnChit != null)
	await _shot("cheat_lobby_menu")
	if btnChit == null:
		return _fail
	btnChit.pressed.emit()
	await get_tree().create_timer(0.6).timeout
	var cm := CheatModule.getInstance().getView() as CheatMenu
	_check("cheat menu shown", cm != null and cm.is_inside_tree() and cm.visible)
	if cm == null:
		return _fail
	var list := cm.getListView()
	print("  sections: ", list.get_item_count())
	_check("sections in the scroll list (+ voucher cmd header / section)", list.get_item_count() == 19)
	_check("map saga collapsed, profile expanded", not (cm.ui("_layoutMapSaga") as Control).visible and (cm.ui("_layoutProfile") as Control).visible)
	_check("server header has the address", (cm.ui("_txtServerHeader") as Label).text.begins_with("Server("))
	_check("IAP cheat on (not live)", (cm.ui("_txtPay") as Label).text.ends_with("On"))
	await _shot("cheat_menu")

	# quick value 1K-ish + add gold
	_sent().clear()
	_tap(cm.ui("_layoutPropertyGold"))
	var quick: Control = cm.ui("_layoutPropertyValue1")
	var quickText: String = (quick.get_node("_txtValue") as Label).text
	_tap(quick)
	_tap(cm.ui("_layoutAddPropertyValue"))
	var expected := "gold;" + CheatModule._numStr(cm._abbreviateStringToValue(quickText))
	_check("quick value %s + add -> %s" % [quickText, expected], _sent().size() == 1 and _sent()[0] == expected)
	# typed value + set level
	_tap(cm.ui("_layoutPropertyLevel"))
	cm._editBoxCustomValue.text = "70"
	cm.editBoxReturn(cm._editBoxCustomValue)
	_tap(cm.ui("_layoutSetPropertyValue"))
	_check("set level 70 -> level;70", _sent().back() == "level;70")
	# set gold = 8000 when I have 5000 -> gold;3000
	_tap(cm.ui("_layoutPropertyGold"))
	cm._editBoxCustomValue.text = "8000"
	cm.editBoxReturn(cm._editBoxCustomValue)
	_tap(cm.ui("_layoutSetPropertyValue"))
	_check("set gold 8000 (have 5000) -> gold;3000", _sent().back() == "gold;3000")
	# raw command
	cm._editBoxCmd.text = "questComp"
	_tap(cm.ui("_layoutSendCmd"))
	_check("raw command sent", _sent().back() == "questComp")
	_tap(cm.ui("_layoutNewDay"))
	_check("new day", _sent().back() == "newday;1")
	# Xu (membership point): add only
	_tap(cm.ui("_layoutPropertyMemPoint"))
	cm._editBoxCustomValue.text = "5"
	cm.editBoxReturn(cm._editBoxCustomValue)
	_tap(cm.ui("_layoutAddPropertyValue"))
	_check("add xu 5 -> addmempoint;5", _sent().back() == "addmempoint;5")
	var n := _sent().size()
	_tap(cm.ui("_layoutSetPropertyValue"))
	_check("set xu sends nothing", _sent().size() == n)
	# piggy voucher: reset / phase / login day
	_tap(cm.ui("_layoutPiggyVoucher"))
	_check("piggy voucher reset", _sent().back() == "piggyvoucherreset")
	_tap(cm.ui("_layoutVoucher_11"))
	_check("piggy voucher phase 2", _sent().back() == "piggyvoucherphase;2")
	cm._editBoxVoucherCmd.text = "15"
	_tap(cm.ui("_layoutSendVoucherCmd"))
	_check("voucher login day 15", _sent().slice(-2) == ["piggyvoucherreset", "piggyvoucherlogin;15"])
	await _shot("cheat_menu_level")

	# collapse / expand a section
	var cmdHelper := cm.getCollapseHelper("_layoutCmdHeader")
	_tap(cm.ui("_layoutCmdHeader"))
	await get_tree().process_frame
	await get_tree().process_frame
	_check("cmd section collapsed", cmdHelper.isCollapsed() and not (cm.ui("_layoutCmd") as Control).visible)
	var profileHeader: Control = cm.ui("_layoutProfileHeader")
	_check("next header moved up", profileHeader.position.y < (cm.ui("_layoutCmd") as Control).size.y + 40 + 100)
	_tap(cm.ui("_layoutCmdHeader"))
	await get_tree().process_frame
	_check("cmd section expanded", not cmdHelper.isCollapsed())
	# scroll down to the item / token sections
	list.scroll_to(800, 0.0)
	await get_tree().create_timer(0.2).timeout
	await _shot("cheat_menu_scrolled")

	# item picker
	_tap(cm.ui("_layoutImageItem"))
	await get_tree().create_timer(0.3).timeout
	_check("item picker shown", (cm.ui("_layoutSelect") as Control).visible)
	_check("gun skin tab has items", cm.getTableItemCount() > 0)
	print("  gun skins: ", cm.getTableItemCount())
	await _shot("cheat_item_picker")
	cm._onSelectItemTabIdx(6)
	await get_tree().create_timer(0.3).timeout
	print("  others: ", cm.getTableItemCount())
	_check("others tab", cm.getTableItemCount() > 0)
	await _shot("cheat_item_picker_others")
	var firstRow: Control = cm._tableViewItems.get_items()[0]
	var firstBox: Control = firstRow.get_child(0)
	var picked: int = cm._itemIds[0]
	_tap(firstBox)
	await get_tree().process_frame
	_check("item picked, picker hidden", cm.getItemSelectedId() == picked and not (cm.ui("_layoutSelect") as Control).visible)
	cm._editBoxItem.text = "3"
	_tap(cm.ui("_layoutAddItem"))
	_check("add item -> ADD_ITEM;%d;3" % picked, _sent().back() == "ADD_ITEM;%d;3" % picked)
	# token picker
	_tap(cm.ui("_layoutImageToken"))
	await get_tree().create_timer(0.3).timeout
	var tokens := cm.getListCheatableEventTokens()
	print("  tokens: ", tokens)
	_check("token picker shown", (cm.ui("_layoutSelectToken") as Control).visible)
	await _shot("cheat_token_picker")
	(cm.ui("_layoutSelectToken") as Control).visible = false
	_tap(cm.ui("_layoutAddToken"))
	_check("add token -> " + CheatModule.getInstance().convertTokenIdToString(cm.getTokenSelectedId()) + ";1",
		_sent().back() == CheatModule.getInstance().convertTokenIdToString(cm.getTokenSelectedId()) + ";1")

	# fake CHEAT_SUCCESSFUL
	var h := CheatModule.getInstance().getHandler()
	_check("CHEAT_SUCCESSFUL handled", h.onGameMessage(PacketId.CHEAT_SUCCESSFUL, _cheatPacket("ADD_ITEM", "ADD_ITEM;10000;3")))
	var r := CheatHandler.CheatResponse.new(_cheatPacket("GOLD", "gold;1000"))
	_check("response parsed", r.result and r.command == "GOLD" and r.fullCommand == "gold;1000")
	_check("other packet not handled", not h.onGameMessage(PacketId.PROFILE_NAMING, PackedByteArray([1, 0, 0, 0])))
	await get_tree().create_timer(0.3).timeout
	await _shot("cheat_successful_toast")
	cm.hide_popup()
	await get_tree().create_timer(0.6).timeout
	_check("cheat menu closed", CheatModule.getInstance().getView() == null)

	# guild cheat menu
	var guild := GuildData.create()
	guild.setGuildExpInfo({"currentExp": 1200.0, "nextExp": 5000.0})
	GuildManager.getInstance().setMyGuildInfo(guild)
	var gm := GuildManager.getInstance().showCheatMenu() as GuildCheatMenu
	await get_tree().create_timer(0.6).timeout
	_check("guild cheat menu shown", gm != null and gm.is_inside_tree())
	if gm:
		_check("guild sections", gm.getListView().get_item_count() == 7)
		var rows: Array = (gm.ui("_gridLeague") as Control).get_children()
		_check("league rows stacked inside the league block", rows[0].get_global_rect().position.y >= (gm.ui("_layoutLeague") as Control).get_global_rect().position.y - 1 			and rows.back().get_global_rect().end.y <= (gm.ui("_layoutLeague") as Control).get_global_rect().end.y + 1)
		_tap(gm.ui("_layoutCalcPoint"))
		_check("calc points left = 3800", gm._textBoxAddPoint.text == "3800")
		await _shot("guild_cheat_menu")
		_tap(gm.ui("_layoutLeagueHeader"))
		await get_tree().process_frame
		_check("league collapsed", not (gm.ui("_layoutLeague") as Control).visible)
		await _shot("guild_cheat_menu_collapsed")
		gm.hide_popup()
		await get_tree().create_timer(0.6).timeout
	GuildManager.getInstance().setMyGuildInfo(null)

	# assistive touch
	CheatModule.getInstance().initAssistiveTouch(get_tree())
	await get_tree().create_timer(0.3).timeout
	var at = CheatModule.getInstance().getAssistiveTouch()
	_check("assistive touch on screen", at != null and at.is_inside_tree())
	if at:
		var root: Control = at.ui("_root")
		var win := get_viewport().get_visible_rect().size
		_check("inside the window", root.get_global_rect().end.x <= win.x + 1 and root.get_global_rect().end.y <= win.y + 1)
		at.onClicked()
		await get_tree().process_frame
		_check("menu shown", at.isMenuShown())
		var bgr: Rect2 = (at.ui("_imgBgrMenu") as Control).get_global_rect()
		_check("menu inside the window", bgr.position.x >= -1 and bgr.end.x <= win.x + 1 and bgr.position.y >= -1 and bgr.end.y <= win.y + 1)
		await _shot("cheat_assistive_touch")
		_tap(at.ui("_btnTestUI"))
		await get_tree().create_timer(0.5).timeout
		_check("test UI shown, menu hidden", CheatModule.getInstance()._testUIView != null and not at.isMenuShown())
		await _shot("cheat_test_ui")
		_tap(at.ui("_root"))  # toggle the menu, then Cheat
		_tap(at.ui("_btnCheat"))
		await get_tree().create_timer(0.6).timeout
		_check("cheat menu from the widget", CheatModule.getInstance().getView() != null)
		CheatModule.getInstance().toggleAssistiveTouch()
		_check("toggle hides", not at.visible)
		CheatModule.getInstance().toggleAssistiveTouch()
	return _fail
