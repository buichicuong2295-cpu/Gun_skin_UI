## Friends offline: FRIEND_CONSTANTS / GET_FRIEND_LIST / INVITATION_LIST -> data, friends list layer (rows, gift
## buttons, request badge), take gift, send free gold, heart popup, friend card, search + add friend window,
## accept a request, delete notify, send message window.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_friend.gd [shot_dir]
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


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


## readFriendInfo layout
static func _putFriend(p: OutPacket, id: int, n: String, gold: float, toMe: int, freeGold: int, gift: int, online = null,
		streak: int = 0) -> void:
	p.putInt(id)
	p.putString(n)
	p.putString("")
	p.putInt(30)
	p.putDouble(gold)
	p.putInt(77)
	p.putInt(0)
	p.putByte(toMe)
	p.putByte(freeGold)
	p.putByte(gift)
	p.putShort(0)
	p.putInt(streak)
	if online != null:
		p.putBool(online)
		p.putInt(0)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var info := LobbyModule.getInstance().getMyUserInfo()
	info["userId"] = 999004
	info["gold"] = 1000.0
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var fm := FriendModule.getInstance()
	var d := fm.getData()
	# constants: 1 free gold / friend, 2 gifts / friend
	var c := _packet(PacketId.FRIEND_CONSTANTS)
	for v in [[c.putShort, 5], [c.putByte, 1], [c.putByte, 2], [c.putShort, 10], [c.putByte, 0], [c.putShort, 0],
			[c.putShort, 100], [c.putShort, 50], [c.putShort, 0], [c.putShort, 3], [c.putShort, 100]]:
		v[0].call(v[1])
	_check("FRIEND_CONSTANTS", fm.onGameMessage(PacketId.FRIEND_CONSTANTS, c.getData()) and d.getMaxFreeGoldCnt() == 1 \
		and d.getMaxGiftCntPerFriend() == 2 and d.getRewardPerRequest() == 100)
	# list: A has 3 gifts for me, B can get free gold, C got free gold already (gift button)
	var l := _packet(PacketId.FRIEND_GET_FRIEND_LIST)
	l.putByte(0)
	l.putShort(3)
	l.putShort(3)
	_putFriend(l, 11, "Alice", 5000, 0, 0, 0)
	_putFriend(l, 12, "Bob", 900000, 3, 0, 0)
	_putFriend(l, 13, "Carol", 1e9, 0, 1, 1, null, 12)
	_check("GET_FRIEND_LIST", fm.onGameMessage(PacketId.FRIEND_GET_FRIEND_LIST, l.getData()) and d.getNumberOfFriends() == 3 \
		and d.getTotalGift() == 3 and d.getFriend(13).getGold() == 1e9)
	var r := _packet(PacketId.FRIEND_INVITATION_LIST)
	r.putShort(2)
	for x in [[21, "Dave"], [22, "Eve"]]:
		r.putInt(x[0])
		r.putString(x[1])
		r.putString("")
		r.putInt(0)
	_check("INVITATION_LIST", fm.onGameMessage(PacketId.FRIEND_INVITATION_LIST, r.getData()) and d.getNumberOfRequests() == 2 \
		and fm.hasRedDot())

	var layer := fm.showFriendLayer(scene)
	await get_tree().create_timer(0.6).timeout
	_check("list: 3 rows, gifts first", layer != null and layer._items.size() == 3 and layer._items[0].getId() == 12)
	var bob: GuiFriendListLayout = layer.getItemByFriendId(12)
	var alice: GuiFriendListLayout = layer.getItemByFriendId(11)
	var carol: GuiFriendListLayout = layer.getItemByFriendId(13)
	_check("gift buttons", bob.ui("btnTakeGift").visible and (bob.ui("labelNumGifts") as Label).text == "3" \
		and alice.ui("btnSendFreeGold").visible and carol.ui("btnSendGift").visible \
		and not (carol.ui("btnSendGift") as BaseButton).disabled)
	if NotifyUtil.globalClass("StreakFireIcon"):
		_check("streak fire on Carol only", carol._streakIcon != null and carol._streakIcon.visible and str(carol._streakIcon.getNumber()) == "12" 			and (alice._streakIcon == null or not alice._streakIcon.visible))
	_check("request badge 2", layer.ui("imageRedDotFriendRequests").visible and (layer.ui("labelNumRequests") as Label).text == "2")
	await _shot("friend_list")
	# take Bob's gifts
	var t := _packet(PacketId.FRIEND_TAKE_GIFT)
	t.putByte(FriendModule.TAKE_GIFT_SUCCESS)
	t.putInt(12)
	t.putInt(300)
	t.putDouble(1300)
	t.putByte(0)
	fm.onGameMessage(PacketId.FRIEND_TAKE_GIFT, t.getData())
	await get_tree().process_frame
	_check("gifts taken, gold", not d.getFriend(12).hasGift() and info["gold"] == 1300.0 and bob.ui("btnSendFreeGold").visible)
	# free gold sent to Alice -> gift button
	var g := _packet(PacketId.FRIEND_SEND_GIFT)
	g.putByte(FriendModule.SEND_GIFT_SUCCESS)
	g.putInt(11)
	g.putInt(FriendModule.GIFT_FREE_GOLD)
	g.putByte(1)
	g.putShort(1)
	g.putInt(500)
	fm.onGameMessage(PacketId.FRIEND_SEND_GIFT, g.getData())
	await get_tree().process_frame
	_check("free gold sent", d.getFriend(11).getFreeGoldCnt() == 1 and alice.ui("btnSendGift").visible)
	# heart / ring popup
	layer.showGuiFriendGift(13)
	await get_tree().create_timer(0.5).timeout
	_check("gift popup", layer.guiFriendGift.visible and layer.guiFriendGift._id == 13)
	await _shot("friend_gift")
	layer.hideGuiFriendGift()
	# friend card
	layer.showGuiFriendInfo(13)
	await get_tree().create_timer(0.5).timeout
	var card := layer.guiFriendInfo
	_check("friend card", is_instance_valid(card) and card.getId() == 13 and (card.ui("labelId") as Label).text.contains("13"))
	await _shot("friend_info")
	# FRIEND_GET_FRIEND_INFO updates the card
	var fi := _packet(PacketId.FRIEND_GET_FRIEND_INFO)
	fi.putByte(1)
	_putFriend(fi, 13, "Caroline", 2e9, 0, 1, 1, true)
	fm.onGameMessage(PacketId.FRIEND_GET_FRIEND_INFO, fi.getData())
	await get_tree().process_frame
	_check("info updated, online", d.getFriend(13).getName() == "Caroline" and d.getFriend(13).isOnline() \
		and (card.ui("labelName") as Label).text.begins_with("Carol"))
	# delete notify closes the card
	var dn := _packet(PacketId.FRIEND_NOTIFY)
	dn.putByte(FriendModule.ACTION_DELETE_FRIEND)
	dn.putInt(13)
	fm.onGameMessage(PacketId.FRIEND_NOTIFY, dn.getData())
	await get_tree().create_timer(0.3).timeout
	_check("deleted by them", not d.hasFriend(13) and layer._items.size() == 2 and not is_instance_valid(layer.guiFriendInfo))

	# add friend window: requests, search
	fm.showAddFriendLayer(scene)
	await get_tree().create_timer(0.6).timeout
	var add := scene.get_node_or_null("AddFriendLayer") as GuiFriendRequestsLayer
	_check("add friend window: 2 requests, no result", add != null and add.guiListRequests.get_item_count() == 2 \
		and not add.guiFindResultLayout.visible)
	var s := _packet(PacketId.FRIEND_SEARCH)
	s.putByte(1)
	s.putString("Frank")
	s.putInt(31)
	s.putString("")
	s.putBool(false)
	s.putInt(0)
	s.putInt(10)
	s.putShort(0)
	fm.onGameMessage(PacketId.FRIEND_SEARCH, s.getData())
	await get_tree().create_timer(0.3).timeout
	_check("search result", add.guiFindResultLayout.visible and add.guiFindResultLayout.getId() == 31)
	await _shot("friend_add")
	# accept Dave
	var a := _packet(PacketId.FRIEND_ACTION)
	a.putByte(FriendModule.ACTION_ACCEPT_FRIEND)
	a.putByte(1)
	a.putInt(21)
	fm.onGameMessage(PacketId.FRIEND_ACTION, a.getData())
	await get_tree().create_timer(0.3).timeout
	_check("request accepted", d.hasFriend(21) and d.getNumberOfRequests() == 1 and add.guiListRequests.get_item_count() == 1 \
		and layer._items.size() == 3 and (layer.ui("labelNumRequests") as Label).text == "1")
	add.runActionDisappear()
	await get_tree().create_timer(0.5).timeout
	_check("search cleared on close", d.getNumberOfSearchedFriends() == 0)
	# message window
	fm.showGuiSendMessage(11)
	await get_tree().create_timer(0.5).timeout
	var msg := fm.guiSendMessage as GuiSendMessage
	_check("message window", is_instance_valid(msg) and msg.textFieldId.text == "11")
	await _shot("friend_message")
	var mr := _packet(PacketId.FRIEND_MESSAGE)
	mr.putByte(1)
	fm.onGameMessage(PacketId.FRIEND_MESSAGE, mr.getData())
	await get_tree().create_timer(0.6).timeout
	_check("sent message closes it", not is_instance_valid(msg))
	return _fail
