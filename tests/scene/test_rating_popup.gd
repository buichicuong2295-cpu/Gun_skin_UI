## Rating offline (INGAME_RATING): the Google Play popup after its delay, the fanpage one, the "do you like this
## game?" question first; close answers no and removes it.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_rating_popup.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen
	var rm := RoomModule.getInstance()
	rm.onRatingResponse(PopupRating.TYPE_GOOGLEPLAY, false, 0.3)
	var g: PopupRating = screen.get_node_or_null("PopupRatingGoogle")
	_check("google popup, hidden for the delay", g != null and not g.visible)
	await get_tree().create_timer(0.6).timeout
	_check("google popup shown", is_instance_valid(g) and g.visible and (g.ui("labelHint") as Label).text != "")
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("rating_google.png"))
	g._onBtnCloseClicked()
	await get_tree().process_frame
	_check("closed", screen.get_node_or_null("PopupRatingGoogle") == null)
	rm.onRatingResponse(PopupRating.TYPE_FACEBOOK, false, 0)
	await get_tree().create_timer(0.4).timeout
	var f: PopupRating = screen.get_node_or_null("PopupLikeFanpage")
	_check("fanpage popup", f != null and f.visible)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("rating_fanpage.png"))
	f._onBtnCloseClicked()
	rm.onRatingResponse(PopupRating.TYPE_GOOGLEPLAY, true, 0)
	await get_tree().create_timer(0.4).timeout
	_check("do you like this game first", screen.get_node_or_null("PopupDoYouLikeThisGame") != null
		and screen.get_node_or_null("PopupRatingGoogle") == null)
	get_tree().current_scene = scene0
	screen.queue_free()
	return _fail
