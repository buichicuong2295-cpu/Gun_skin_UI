## The feature icons column on the left of the room (GuiRoomLayoutFeature): icons added by other modules stack in
## rows of 90 px, the arrow folds the column to the preferred icons; a 2-row icon (getNIcons) takes 2 rows.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_features.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


class TallIcon extends Sprite2D:
	func getNIcons() -> int: return 2


func _icon(frame: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ResMgr.getFrame(frame)
	s.scale = Vector2.ONE * 0.6
	return s


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	var fl := room.getFeatureLayout()
	# _initComponentsLayoutLeft order (JS): the offer container first, then the event icons, then the quest icon
	_check("offer container first, then the quest icon", fl != null and room.iconQuest != null
		and fl.getNodes()[0] == room._offerIconContainer and fl.getNodes().has(room.iconQuest))
	var offer := TallIcon.new()
	offer.texture = ResMgr.getFrame("offer_icon_002.png")
	offer.scale = Vector2.ONE * 0.6
	room.addFeatureNode(offer, true)
	var quest := _icon("lobby_quest.png")
	room.addFeatureNode(quest)
	var shop := _icon("icon_medal_shop.png")
	room.addFeatureNode(shop)
	await get_tree().create_timer(0.8).timeout
	_check("column shown and unfolded", fl.visible and fl.isShown() and quest.visible and shop.visible)
	var tracker := room._skinPuzzleIcon
	var tracker_height := GuiRoomLayoutFeature.ROW_H if is_instance_valid(tracker) else 0.0
	_check("rows from the top (the offer takes 2)", is_equal_approx(offer.position.y, 180 + tracker_height) and is_equal_approx(quest.position.y, 315 + tracker_height) \
		and is_equal_approx(shop.position.y, 405 + tracker_height))
	_check("toggle shown with more than 2 icons", fl.ui("_layoutToggle").visible)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("room_features.png"))
	fl._toggleVisible(true)
	_check("folded: only the preferred offer", not fl.isShown() and offer.visible and not quest.visible and not shop.visible 		and not room.iconQuest.visible)
	_check("album tracker stays visible when folded", tracker != null and tracker.visible)
	# the streak icon hooks (StreakManager): nothing without a claimable streak quest
	room.showFreemodeStreakIcon()
	_check("no streak icon without a claimable quest", room.getFreemodeStreakIcon() == null)
	room.queue_free()
	return _fail
