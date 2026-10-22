## Invite friend offline: H5_INVITATION_INFO (2 friends joined) -> the invite window (gold per friend, note, link);
## H5_INVITATION_CLAIM -> the congratulation popup with the claimed gold; the help (3 pages, arrows); closing the
## window clears the joined count (red dot); the request packets' bytes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_invite_friend_h5.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID
const T := preload("res://tests/scene/test_friend_submenu.gd")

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


static func _body(p: OutPacket) -> PackedByteArray:
	p.putData()
	return p.getData().slice(6)  # header: [flag][size:2][controller][cmd:2]


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 782000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 80
	lm.getData()["timesEnterMenu"] = 3
	var inv := InviteFriendModule.getInstance()
	inv.reset()
	_check("info handled", inv.onGameMessage(PacketId.H5_INVITATION_INFO, T.infoPacket(2, 0)))
	_check("2 joined -> red dot 2", inv.getNumReddot() == 2)
	# a failed info: no feature
	var bad := InviteFriendModule.InviteInfoResponse.new(T.packet(PacketId.H5_INVITATION_INFO, func(b): b.put_8(0)))
	_check("result != 1: nothing read", bad.result == 0 and bad.rewardCnt == 0)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.0).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	inv.showguiInviteFriend(lobby)
	await get_tree().create_timer(0.5).timeout
	var gui := lobby.get_node_or_null("GuiInviteFriend") as GuiInviteFriend
	_check("invite window", gui != null)
	if gui == null:
		return _fail
	_check("gold per friend", (gui.ui("labelGold") as Label).text == "50,000")
	_check("note with the game name", (gui.ui("labelNote") as Label).text.contains(Localization.text("GAME_NAME")))
	_check("copy link", gui.getLink("copylink") == "https://ica.net.vn/invite?token=tok123&source=copylink&packname="
		+ str(GC.MARKET["packageName"]) + "&lang=vn")
	await _shot("invite_friend")
	# the claim answer -> congratulation
	var claim := T.packet(PacketId.H5_INVITATION_CLAIM, func(b: StreamPeerBuffer):
		b.put_8(1)
		b.put_32(2)
		b.put_32(2)
		b.put_8(1)
		b.put_32(IID.GOLD)
		b.put_32(100000))
	_check("claim handled", inv.onGameMessage(PacketId.H5_INVITATION_CLAIM, claim))
	await get_tree().create_timer(0.8).timeout
	var cg := gui.get_node_or_null("guiCongrate") as GuiInviteFriendGift
	_check("congratulation popup", cg != null and gui.haveClaim)
	if cg:
		_check("claimed gold", (cg.ui("labelGold") as Label).text == "100,000")
		_check("description", (cg.ui("labelDescription") as Label).text.contains("2"))
		await _shot("invite_friend_gift")
		cg.onTouchEndEvent(cg.ui("btnReceive"))
		await get_tree().create_timer(0.3).timeout
		_check("OK closes it", not is_instance_valid(cg) or not cg.is_inside_tree())
	# help
	gui.onTouchEndEvent(gui.ui("btnHelp"))
	await get_tree().create_timer(0.6).timeout
	var help := gui.get_node_or_null("guiTutorial") as InviteHelp
	_check("help", help != null)
	if help:
		_check("level in page 2", (help.ui("labelContentPage10") as Label).text.contains("10"))
		await _shot("invite_help_page0")
		help.onTouchEndEvent(help.ui("btnNextPage"))
		await get_tree().create_timer(0.5).timeout
		_check("next page", help.currentPage == 1 and is_equal_approx((help.ui("imagePage1") as Control).scale.x, 0.8))
		await _shot("invite_help_page1")
		help.onTouchEndEvent(help.ui("btnNextPage"))
		help.onTouchEndEvent(help.ui("btnNextPage"))
		_check("wraps to page 0", help.currentPage == 0)
		help.onTouchEndEvent(help.ui("btnPrevPage"))
		_check("prev from 0 -> page 1 (JS)", help.currentPage == 1)
		help.onBtnCloseClicked()
		await get_tree().create_timer(0.6).timeout
		_check("help closed", not is_instance_valid(help) or not help.is_inside_tree())
	# close: joined count cleared
	gui.onBtnCloseClicked()
	await get_tree().create_timer(0.3).timeout
	_check("window closed", not is_instance_valid(gui) or not gui.is_inside_tree())
	_check("joined cleared -> no red dot", inv.getNumReddot() == 0)
	# request bytes
	var share := InviteFriendModule.StringsRequest.new(PacketId.H5_INVITATION_SHARE_REQUEST, ["copylink"])
	_check("share request: one string", _body(share) == PackedByteArray([0, 8]) + "copylink".to_utf8_buffer())
	var tok := InviteFriendModule.StringsRequest.new(PacketId.H5_INVITATION_TOKEN_REQUEST, ["ab", "fb"])
	_check("token request: token, source", _body(tok) == PackedByteArray([0, 2, 97, 98, 0, 2, 102, 98])
		and tok.getCmdId() == PacketId.H5_INVITATION_TOKEN_REQUEST)
	return _fail
