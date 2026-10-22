## Lobby community submenu offline: no invite info -> the friend button opens the friends list; the invite info
## (H5_INVITATION_INFO) arriving in the lobby turns it into "community" with the submenu (friends / invite friend +
## their red dots), the button slides it up / down, a tap outside hides it, the items open their windows.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_friend_submenu.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID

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


## a binary InPacket: [controller][cmd:short][error] + body (big endian)
static func packet(cmd: int, write: Callable) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u8(1)
	b.put_16(cmd)
	b.put_u8(0)
	write.call(b)
	return b.data_array


static func putString(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_u16(u.size())
	b.put_data(u)


## H5_INVITATION_INFO: gold 50000 + 3 hearts per friend, level 10, my token, joined / rewarded friends
static func infoPacket(newUserCnt: int, receivedUserCnt: int) -> PackedByteArray:
	return packet(PacketId.H5_INVITATION_INFO, func(b: StreamPeerBuffer):
		b.put_8(1)
		b.put_8(2)
		b.put_32(IID.GOLD)
		b.put_32(50000)
		b.put_32(2)
		b.put_32(3)
		b.put_16(10)
		putString(b, "tok123")
		b.put_32(newUserCnt)
		b.put_32(receivedUserCnt))


func _pressAt(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		get_viewport().push_input(e)
		await get_tree().process_frame


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 781000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 80
	lm.getData()["timesEnterMenu"] = 3  # no first-enter popups
	var inv := InviteFriendModule.getInstance()
	inv.reset()
	# a friend request -> the friends item red dot
	var req := DataFriendModule.FriendRequest.new()
	FriendModule.getInstance().getData().addRequest(req)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.0).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	_check("no invite info: no submenu", lobby.getFriendMenu() == null)
	lobby.checkBtnFriendClicked()
	await get_tree().create_timer(0.3).timeout
	_check("no submenu: the button opens the friends list", lobby.get_node_or_null("GuiFriendListLayer") != null)
	var fl := lobby.get_node_or_null("GuiFriendListLayer")
	if fl:
		fl.free()
	# the info comes in the lobby
	_check("info handled", inv.onGameMessage(PacketId.H5_INVITATION_INFO, infoPacket(3, 1)))
	var data := inv.getDataInfo()
	_check("info read", data != null and data.rewards.size() == 2 and data.unlockLevel == 10 and data.token == "tok123"
		and inv.getNumReddot() == 2)
	var menu := lobby.getFriendMenu()
	_check("info -> submenu", menu != null)
	if menu == null:
		return _fail
	_check("community title", (lobby.ui("_txtFriend") as Label).text == Localization.text("TXT_COMMUNITY"))
	var items := menu.getItems()
	_check("friends + invite items", items.size() == 2 and items[0] is SubFriendsMenu.MenuFriends
		and items[1] is SubFriendsMenu.MenuInviteFriends)
	_check("hidden at first", not menu.isShowing)
	await _shot("friend_submenu_hidden")
	lobby.checkBtnFriendClicked()
	await get_tree().create_timer(0.9).timeout
	_check("button shows it", menu.isShowing)
	_check("red dots: 1 request, 2 friends joined", items[0].imageReddot.visible and items[1].imageReddot.visible
		and (items[1].imageReddot.get_node("num_reddot") as Label).text == "2")
	var r: Rect2 = items[1].getButton().get_global_rect()
	_check("invite item above the button", r.end.y <= (lobby.ui("_btnFriend") as Control).get_global_rect().position.y + 1)
	await _shot("friend_submenu_shown")
	lobby.checkBtnFriendClicked()
	await get_tree().create_timer(0.1).timeout
	_check("button hides it again", not menu.isShowing)
	lobby.checkBtnFriendClicked()
	await get_tree().create_timer(0.8).timeout
	await _pressAt(Vector2(100, 300))
	_check("tap outside hides it", not menu.isShowing)
	# the items
	lobby.checkBtnFriendClicked()
	await get_tree().create_timer(0.8).timeout
	items[1].onButton()
	await get_tree().create_timer(0.6).timeout
	_check("invite item -> invite window, menu hidden", lobby.get_node_or_null("GuiInviteFriend") != null and not menu.isShowing)
	var gui := lobby.get_node_or_null("GuiInviteFriend")
	if gui:
		gui.free()
	inv.guiAccumulate = null
	lobby.checkBtnFriendClicked()
	await get_tree().create_timer(0.8).timeout
	items[0].onButton()
	await get_tree().create_timer(0.3).timeout
	_check("friends item -> friends list", lobby.get_node_or_null("GuiFriendListLayer") != null and not menu.isShowing)
	# a later lobby with the info: the submenu right away
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(0.8).timeout
	lobby = get_tree().current_scene as LobbyLayer
	_check("later lobby: submenu at once", lobby.getFriendMenu() != null)
	FriendModule.getInstance().getData()._listRequests.erase(req)
	return _fail
