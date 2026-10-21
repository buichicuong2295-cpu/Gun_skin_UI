## Spine HUDs (+ the seat's inventory button): a VIP HUD seat gets a new Avatar with the VIP border playing the VIP spine; back to the plain avatar.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_spine_hud.gd [shot_dir]
extends Node

const ID := ItemConstants.ITEM_ID
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.BOTTOM_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	await get_tree().create_timer(0.5).timeout
	var me := room.myGun
	var bob := room.getUserById(2)
	me.updateHud(ID.VIP_GOLD_HUD)
	bob.updateHud(ID.VIP_DIAMOND_HUD)
	await get_tree().create_timer(0.5).timeout
	_check("vip gold spine avatar", me.avatar.spineAvatar != null and not me.avatar.border.visible)
	_check("vip diamond spine avatar", bob.avatar.spineAvatar != null and bob.avatar.hudId == ID.VIP_DIAMOND_HUD)
	_check("hud border hidden", not me.avatarBorder.visible)
	_check("one avatar node", me.imageAvatar.get_children().filter(func(c): return c is Avatar).size() == 1)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("spine_hud.png"))
	me.updateHud(ID.VIP_PLATINUM_HUD)
	_check("vip platinum spine avatar", me.avatar.hudId == ID.VIP_PLATINUM_HUD and me.avatar.spineAvatar != null)
	me.updateHud(-1)
	await get_tree().process_frame
	_check("plain avatar back", me.avatar.spineAvatar == null and me.avatar.border.visible and me.avatar.scale.is_equal_approx(Vector2(0.6, 0.6)))
	# btnInventory opens the quick inventory
	# (the runner has no current scene: popups go to the root's last child, like the running scene in game)
	if get_tree().current_scene == null:
		get_tree().current_scene = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
	me.onTouchEndEvent(me.ui("btnInventory"))
	await get_tree().create_timer(0.3).timeout
	var qi := get_tree().root.find_children("*", "", true, false).filter(func(n): return n is QuickInventoryPopup)
	_check("quick inventory open", qi.size() == 1)
	for n in qi:
		n.queue_free()
	room.queue_free()
	return _fail
