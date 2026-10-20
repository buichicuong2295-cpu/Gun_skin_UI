## Profile offline: ProfileLayer (tabs, my avatar), PROFILE_ACHIEVEMENT medals in RankingPanel, LIST_AVATAR ->
## AvatarPopup (record avatars, locked ones), CHANGE_AVATAR -> my avatar changes and the profile closes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_profile.gd [shot_dir]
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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var info := LobbyModule.getInstance().getMyUserInfo()
	info["avatar"] = "custom_2_3"
	info["userId"] = 999002
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	var layer := ProfileLayer.showLayer()
	await get_tree().create_timer(0.6).timeout
	_check("profile shown on the profile tab", layer != null and layer._index == ProfileLayer.INDEX.RANKING \
		and layer._rankingPanel.visible and (layer.ui("_btnRanking") as BaseButton).disabled)
	_check("record avatar drawn", layer._avatar._objectAvatar != null and layer._avatar._objectAvatar.texture != null)
	_check("no medal note", layer._rankingPanel.ui("_layoutNoMedal").visible)
	# PROFILE_ACHIEVEMENT: 6 medals of type 1, no ranks, no fish
	var p := _packet(PacketId.PROFILE_ACHIEVEMENT)
	p.putByte(1)
	p.putShort(1)
	p.putShort(6)
	var medalIds := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEDAL, ItemConstants.ITEM_ID.EXP,
		ItemConstants.ITEM_ID.TRACKER, ItemConstants.ITEM_ID.FREEZE]
	for id in medalIds:
		p.putInt(id)
		p.putDouble(3)
	p.putShort(2)
	p.putInt(0)
	p.putInt(2)
	p.putInt(5)
	p.putInt(2)
	p.putByte(0)
	_check("PROFILE_ACHIEVEMENT handled", ProfileModule.getInstance().onGameMessage(PacketId.PROFILE_ACHIEVEMENT, p.getData()))
	await get_tree().create_timer(0.3).timeout
	_check("6 medals, note hidden", layer._rankingPanel._gridHolder.get_child_count() == 6 and not layer._rankingPanel.ui("_layoutNoMedal").visible)
	await _shot("profile")
	layer._onBtnFeatureClicked(ProfileLayer.INDEX.REBORN)
	await get_tree().process_frame
	_check("unported tab keeps the current one", layer._index == ProfileLayer.INDEX.RANKING)

	# LIST_AVATAR: 7 record avatars, 2 locked
	var la := _packet(PacketId.LIST_AVATAR)
	la.putShort(7)
	for i in 7:
		la.putString("custom_2_%d" % (i + 1))
		la.putBool(i < 5)
		la.putInt(ItemConstants.ITEM_ID.GEM)
		la.putInt(100)
	AvatarModule.getInstance().onGameMessage(PacketId.LIST_AVATAR, la.getData())
	await get_tree().create_timer(0.8).timeout
	var popup := scene.get_node_or_null("AvatarPopup") as AvatarPopup
	_check("avatar popup", popup != null and popup._avatarWidgets.size() == 7)
	if popup:
		var sel := popup.getSelectedAvatar()
		_check("my avatar selected first", sel != null and sel.getAvatarStr() == "custom_2_3" and popup._avatarWidgets[0] == sel)
		popup.onSelectAvatar("custom_2_7")
		_check("locked avatar shows the note", popup.getSelectedAvatar().isLocked() and popup.ui("_txtNote").visible)
		popup.onSelectAvatar("custom_2_2")
		await _shot("avatar_popup")
		popup._onBtnApplyClicked()
		await get_tree().create_timer(0.5).timeout
	# CHANGE_AVATAR
	var ca := _packet(PacketId.CHANGE_AVATAR)
	ca.putString("custom_2_2")
	AvatarModule.getInstance().onGameMessage(PacketId.CHANGE_AVATAR, ca.getData())
	await get_tree().create_timer(0.3).timeout
	_check("my avatar changed, profile closed", info["avatar"] == "custom_2_2" and not is_instance_valid(layer))

	# other users' avatars: cached per user id
	var pa := _packet(PacketId.PROFILE_AVATAR)
	pa.putInt(777)
	pa.putString("https://example.com/a.png")
	pa.putString("someone")
	pa.putInt(0)
	AvatarModule.getInstance().onGameMessage(PacketId.PROFILE_AVATAR, pa.getData())
	_check("avatar cached by user id", AvatarModule.getInstance().checkAndSendAvatarReq(777) == "https://example.com/a.png" \
		and AvatarModule.getInstance().getListStorageAvatar().has("https://example.com/a.png"))
	return _fail
