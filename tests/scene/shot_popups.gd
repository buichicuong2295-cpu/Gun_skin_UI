## Visual check (needs a window): lobby layout as a screen + PopupInformWithEmo, then PopupConfirmWithEmo.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/shot_popups.gd <out_dir>
## Headless runs just return OK without screenshots (run_tests.sh).
extends Node


func run() -> int:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		return 0
	var out_dir: String = args[1]
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func():
		var s := BaseNode.new()
		s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		s.ready.connect(func(): s.syncAllChild(Res.LbyScene))
		return s)
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(0.3).timeout
	PopupManager.inform(Localization.text("TXT_CONNECTING_SERVER"), "emo_11.png")
	await get_tree().create_timer(0.6).timeout
	await _shot(out_dir.path_join("popup_inform.png"))
	PopupManager.getParentForPopup().get_children().filter(func(c): return c is PopupInformWithEmo).map(func(c): c.queue_free())
	PopupManager.showPopupConfirm("c", Localization.text("txt_cant_join_this_room_now"), "emo_2.png")
	await get_tree().create_timer(0.6).timeout
	await _shot(out_dir.path_join("popup_confirm.png"))
	PopupManager.getParentForPopup().get_children().filter(func(c): return c is PopupConfirmWithEmo).map(func(c): c.queue_free())
	var rich := PopupManager.inform("")
	rich.setRichTextEnabled(true)
	rich.setMessage("Cần <color = #FF6A00>500.000</color> <image = common_gold.png>0.6</image>\n<stroke = 2;#FFFFFF><size = 30>để mở khoá</size></stroke>")
	await get_tree().create_timer(0.6).timeout
	await _shot(out_dir.path_join("popup_rich.png"))
	return 0


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)
