## HUD avatar frames (ItemHUDConfigData.get*AvatarFrame = the item's hud.squareAvatar) on square avatars, with the
## Avatar.setPadding picture area; the friend search result / request rows (initAvatarVIP / initAvatarHud: the url
## kept), Bầu Cua / Lật Cá players (updateHud), my Bầu Cua panel (my HUD).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_hud_avatar_frames.gd [shot_dir]
extends Node

const HUDS := [20001, 20602, 20850, 20851, 20852, 20853, 20854, 20202, 20203, 20204, 20901, 20902, 20903, 20911, 20926,
	20934, 20971]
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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.25, 0.35)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_check("friend frame = hud.squareAvatar", Avatar.getFriendAvatarFrame(20901) == "Avatar_VIP_Gold_Square.png" \
		and Avatar.getMinigameAvatarFrame(20202) == "Avatar_Vang.png" and Avatar.getEndlessBossAvatarFrame(20001) == "avatar_frame_friendlist.png")
	_check("no HUD: no frame", Avatar.getFriendAvatarFrame(0) == "" and Avatar.getFriendAvatarFrame(ItemConstants.ITEM_ID.GOLD) == "")
	# all the frames, 110 px
	var i := 0
	for id in HUDS:
		var a := Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, Avatar.getFriendAvatarFrame(id))
		root.add_child(a)
		a.position = Vector2(70 + (i % 4) * 150, 90 + (i / 4) * 150)
		a.adaptWithSize(110, 110)
		i += 1
	var vang := Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, "Avatar_Vang.png")
	_check("padding: Avatar_Vang 6 / 6 / 9 / 6", vang._holder.size.is_equal_approx(vang._borderSize - Vector2(8 + 12, 8 + 15)) \
		and vang._holder.position.is_equal_approx(-vang._holder.size * 0.5 + Vector2(0, -1.5)))
	vang.free()
	var gold := Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, Avatar.getFriendAvatarFrame(20901))
	_check("VIP gold frame plays its spine", gold.spineAvatar != null and not gold.border.visible)
	gold.free()
	await get_tree().create_timer(0.5).timeout
	await _shot("hud_avatar_frames")
	for c in root.get_children():
		if c is Avatar:
			c.queue_free()
	# friend search result: the HUD frame, the url kept
	var found := GuiFriendFoundLayout.new()
	root.add_child(found)
	found.position = Vector2(40, 200)
	var fs := DataFriendModule.FriendSearch.new()
	fs.setId(31)
	fs.setName("Frank")
	fs.setHudId(20204)
	found.setData(fs)
	_check("found row: Avatar_KimCuong frame", found.avatar.borderName == "Avatar_KimCuong.png" \
		and found.avatar.get_parent() == found.ui("imageAvatar"))
	var req := GuiFriendRequestLayout.new()
	root.add_child(req)
	req.position = Vector2(40, 400)
	var fr := DataFriendModule.FriendRequest.new()
	fr.setHudId(20902)
	req.setData(fr)
	_check("request row: VIP platinum frame", req.avatar.borderName == "Avatar_VIP_Platinum_Square.png")
	# Bầu Cua player: updateHud
	var p := GuiBCPlayer.new()
	root.add_child(p)
	p.position = Vector2(120, 650)
	p.updateHud(20850)
	_check("Bầu Cua player: the other frame", p.userAvatar.borderName == "Avatar_Fruit.png")
	var lp := GuiLatCaPlayer.new()
	root.add_child(lp)
	lp.position = Vector2(380, 650)
	lp.updateHud(20911)
	_check("Lật Cá player: the other frame", lp.userAvatar.borderName == "Avatar_Royal_Square.png")
	# my Bầu Cua panel: my HUD
	var mine := ItemSet.getMine()
	var oldHud := mine.getHUD()
	mine.setHUD(ItemData.create(20203, 1))
	if mine.getHUD():
		var u := GuiBCUser.new()
		root.add_child(u)
		u.position = Vector2(320, 950)
		_check("Bầu Cua me: my HUD frame", u.userAvatar.borderName == "Avatar_BachKim.png")
	mine.setHUD(oldHud)
	await get_tree().create_timer(0.4).timeout
	await _shot("hud_avatar_rows")
	root.queue_free()
	return _fail
