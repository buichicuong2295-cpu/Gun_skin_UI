## Quest "go" (GameUtils.goToByQuestAction), offline: buy-item opens the medal shop (outside a room), the friend actions
## open the friend list, a rose / heart / ring quest in a room opens the interact popup of another player, the actions
## this client has not got (poker, Facebook authorize) say "unavailable".
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_quest_goto.gd
extends Node

const A := QuestConstants.QUEST_ACTION

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 500000, "avatar": "", "level": 40}

	QuestUtils.goToByQuestAction(A.BUY_ITEM, ItemConstants.ITEM_ID.HEART)
	await get_tree().create_timer(0.5).timeout
	var shop := get_tree().root.find_children("*", "MedalShopUI", true, false)
	_check("buy item: the medal shop (%d)" % shop.size(), shop.size() == 1)
	for n in shop:
		n.queue_free()

	QuestUtils.goToByQuestAction(A.FRIEND_GIFT, 0)
	await get_tree().create_timer(0.5).timeout
	var friends := get_tree().root.find_children("*", "GuiFriendListLayer", true, false)
	_check("friend gift: the friend list (%d)" % friends.size(), friends.size() >= 1)
	for n in friends:
		n.queue_free()

	# a room with another player: the rose / heart / ring quest opens the interact popup on him
	var room := RoomScene.new()
	get_tree().root.add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 500000, "gunPower": 1, "level": 40},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 900000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	await get_tree().create_timer(0.5).timeout
	var rm := RoomModule.getInstance()
	rm.guiUseItem = null
	QuestUtils.showInteractPopupForQuestGift(ItemConstants.ITEM_ID.HEART)
	await get_tree().create_timer(0.5).timeout
	_check("heart quest in a room: the interact popup", rm.guiUseItem != null and is_instance_valid(rm.guiUseItem))
	var before = rm.guiUseItem
	rm.guiUseItem = null
	QuestUtils.showInteractPopupForQuestGift(ItemConstants.ITEM_ID.BRICK)
	_check("another item: no popup", rm.guiUseItem == null)
	if is_instance_valid(before):
		before.queue_free()
	room.queue_free()
	await get_tree().create_timer(0.3).timeout

	QuestUtils.goToByQuestAction(A.MG6_BET, 0)
	await get_tree().process_frame
	_check("poker: unavailable", scene.get_children().any(func(c): return c is PopupInformWithEmo))
	get_tree().current_scene = null
	scene.queue_free()
	return _fail
