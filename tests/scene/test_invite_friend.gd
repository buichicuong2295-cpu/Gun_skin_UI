## Invite friend to board offline: friend statuses (online / in a room with a seat) -> online dots and the join button
## in the lobby friends list; CALL_TO -> invitation card (one at a time), decline answer; CALL_FROM -> call cooldown.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_invite_friend.gd [shot_dir]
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


static func _putFriend(p: OutPacket, id: int, n: String) -> void:
	p.putInt(id)
	p.putString(n)
	p.putString("")
	p.putInt(30)
	p.putDouble(1000)
	p.putInt(1)
	p.putInt(0)
	p.putByte(0)
	p.putByte(1)
	p.putByte(9)
	p.putShort(0)
	p.putInt(0)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	SystemModule.GAME_FUNCTION["FREEMODE_INGAME_INVITE"] = true
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var fm := FriendModule.getInstance()
	var inv := InviteFriendToBoardModule.getInstance()
	var l := _packet(PacketId.FRIEND_GET_FRIEND_LIST)
	l.putByte(0)
	l.putShort(3)
	l.putShort(3)
	_putFriend(l, 51, "Mai")
	_putFriend(l, 52, "Lan")
	_putFriend(l, 53, "Hoa")
	fm.onGameMessage(PacketId.FRIEND_GET_FRIEND_LIST, l.getData())
	var layer := fm.showFriendLayer(scene)
	await get_tree().create_timer(0.6).timeout
	# statuses: 51 in a room with a seat, 52 online in the lobby, 53 offline
	var s := _packet(PacketId.INGAME_INVITE_GET_FRIEND_STATUS)
	s.putShort(2)
	s.putInt(51)
	s.putBool(true)
	s.putInt(7)
	s.putBool(true)
	s.putString("127.0.0.1:1101")
	s.putString("")
	s.putInt(52)
	s.putBool(false)
	_check("GET_FRIEND_STATUS handled", inv.onGameMessage(PacketId.INGAME_INVITE_GET_FRIEND_STATUS, s.getData()))
	await get_tree().create_timer(0.4).timeout
	var mai: GuiFriendListLayout = layer.getItemByFriendId(51)
	var lan: GuiFriendListLayout = layer.getItemByFriendId(52)
	var hoa: GuiFriendListLayout = layer.getItemByFriendId(53)
	_check("online first", layer._items[2].getId() == 53)
	_check("online dots", mai.ui("imageOnlineDot").visible and lan.ui("imageOnlineDot").visible and not hoa.ui("imageOnlineDot").visible)
	_check("join only for the friend in a room", mai.ui("btnJoin").visible and not lan.ui("btnJoin").visible \
		and not hoa.ui("btnJoin").visible and not mai.ui("btnCall").visible)
	await _shot("invite_friend_list")
	# call state (as in a room): online friends can be called; a call answered starts the 10 s countdown
	layer.setStateCallJoinRoom(GuiFriendListLayer.STATE_CALL_JOIN_ROOM.CALLABLE)
	_check("call buttons", mai.ui("btnCall").visible and lan.ui("btnCall").visible and not hoa.ui("btnCall").visible)
	lan.onBtnCallClicked()
	var cf := _packet(PacketId.INGAME_INVITE_CALL_FROM)
	cf.putByte(1)
	cf.putInt(52)
	inv.onGameMessage(PacketId.INGAME_INVITE_CALL_FROM, cf.getData())
	await get_tree().create_timer(0.2).timeout
	_check("call cooldown shown", (lan.ui("btnCall") as BaseButton).disabled and (lan.ui("labelCall") as Label).visible \
		and int((lan.ui("labelCall") as Label).text) >= 8)
	layer._onBtnCloseClicked()
	await get_tree().create_timer(0.5).timeout
	# invitation to me
	inv.startPoolInvitations()
	var ct := _packet(PacketId.INGAME_INVITE_CALL_TO)
	ct.putInt(51)
	ct.putString("Mai")
	ct.putInt(30)
	ct.putInt(0)
	ct.putDouble(1000)
	ct.putInt(0)
	ct.putInt(0)
	ct.putString("")
	ct.putBool(true)
	ct.putDouble(0)
	ct.putInt(0)
	ct.putString("")
	ct.putInt(0)
	ct.putInt(0)
	ct.putString("")
	ct.putString("VN")
	ct.putDouble(0)
	inv.onGameMessage(PacketId.INGAME_INVITE_CALL_TO, ct.getData())
	inv.onGameMessage(PacketId.INGAME_INVITE_CALL_TO, ct.getData())
	await get_tree().create_timer(0.8).timeout
	var cards := scene.get_children().filter(func(n): return n is GuiInvitationToBoard)
	_check("one invitation card at a time", cards.size() == 1 and inv._poolInvitations.size() == 1 \
		and (cards[0].ui("_txtUserName") as Label).text == "Mai")
	await _shot("invitation")
	cards[0]._onBtnDeclineClick()
	var an := _packet(PacketId.INGAME_INVITE_ANSWER)
	an.putByte(InviteFriendToBoardModule.ANSWER_SUCCESS_DECLINE)
	an.putInt(51)
	an.putInt(0)
	an.putString("")
	an.putString("")
	inv.onGameMessage(PacketId.INGAME_INVITE_ANSWER, an.getData())
	await get_tree().create_timer(1.5).timeout
	cards = scene.get_children().filter(func(n): return n is GuiInvitationToBoard)
	_check("declined, the next invitation shows", cards.size() == 1 and inv._poolInvitations.is_empty())
	inv.stopPoolInvitations()
	return _fail
