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
	# ACHIEVEMENT_INFO: grand (2 milestones, finished), 3 achievements (one finished, one done all)
	var ai := _packet(PacketId.ACHIEVEMENT_INFO)
	var achs := [[100, -1, 0, [[5, 10, 0], [10, 20, 0]], 0, 1, 5],
		[1, 1, RoomConstants.FishType.FISH_NEMO, [[100, 5, 10], [500, 10, 20]], 0, 1, 120],
		[2, 2, 0, [[10, 5, 10]], 1, 1, 12],
		[3, 4, 0, [[1000000, 5, 10]], 0, 0, 250000]]
	ai.putShort(achs.size())
	for a in achs:
		ai.putInt(a[0])
		ai.putByte(a[1])
		ai.putInt(a[2])
		ai.putShort(a[3].size())
		for m in a[3]:
			ai.putLong(m[0])
			ai.putInt(m[1])
			ai.putInt(m[2])
		ai.putByte(a[4])
		ai.putByte(a[5])
		ai.putLong(a[6])
	ai.putBool(true)
	_check("ACHIEVEMENT_INFO handled", AchievementNetworkHandler.getInstance().onGameMessage(PacketId.ACHIEVEMENT_INFO, ai.getData()))
	var ad := AchievementData.getInstance()
	_check("achievements parsed, red dot", ad.isEnable() and ad.achievements.size() == 4 and ad.hasRedDot() and ad.getAchievementGrand().id == 100)
	_check("description", ad.getAchievementById(1).getDescription().contains("100"))
	layer._onBtnFeatureClicked(ProfileLayer.INDEX.ACHIEVEMENT)
	await get_tree().create_timer(0.5).timeout
	var ap := layer._achievementPanel
	_check("achievement tab: 3 rows, grand chest shaking", layer._index == ProfileLayer.INDEX.ACHIEVEMENT and ap._slots.size() == 3 		and ap._scroll.get_item_count() == 3 and ap._canClaimChest)
	_check("done-all achievement sorted last", ap._slots[2]._id == 2 and ap._slots[2].ui("_imgReceived").visible)
	_check("tab red dot", layer._btns[ProfileLayer.INDEX.ACHIEVEMENT].get_node("reddot_achievement").visible)
	await _shot("profile_achievement")
	layer._onBtnFeatureClicked(ProfileLayer.INDEX.RANKING)
	await get_tree().process_frame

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
	await _testReborn(scene, info)
	return _fail


static func _rebornInfo(v: Array) -> PackedByteArray:
	var p := _packet(PacketId.INFO_REBORN)
	for x in v:
		p.putInt(x)
	return p.getData()


func _testReborn(scene: Control, info: Dictionary) -> void:
	info["level"] = 60
	# INFO_REBORN: level 0, require 50, next 1, exp 0 -> 5, reward 0 -> 2, boss 0 -> 3
	var rn := RebornNetworkHandler.getInstance()
	_check("INFO_REBORN handled", rn.onGameMessage(PacketId.INFO_REBORN, _rebornInfo([0, 50, 1, 0, 5, 0, 2, 0, 3])))
	var rd := RebornData.getInstance()
	_check("reborn data, red dot", rd.nextLevel == 1 and rd.requireLevel == 50 and rd.hasRedDot() and info["levelReborn"] == 0)
	var layer := ProfileLayer.showLayer(ProfileLayer.INDEX.REBORN)
	await get_tree().create_timer(0.6).timeout
	var rp := layer._rebornPanel
	_check("reborn tab shown", layer._index == ProfileLayer.INDEX.REBORN and rp.visible 		and layer._btns[ProfileLayer.INDEX.REBORN].get_node("reddot_reborn").visible)
	_check("first rank shown, next badge hidden, note", rp._rank._level == 1 and not rp._nextRank.visible 		and is_instance_valid(rp._txtNote) and (rp.ui("_labelName") as Label).text == RebornUtils.getRebornName(1, true))
	_check("level reached: arrow, glow", rp.ui("_imgAnchor").visible and rp.ui("_nodeBright").visible 		and (rp.ui("_labelProgress") as Label).text == "60/50")
	await _shot("reborn_panel")
	# reborn 7 -> next 8, require 100: not reached
	rn.onGameMessage(PacketId.INFO_REBORN, _rebornInfo([7, 100, 8, 35, 5, 14, 2, 21, 3]))
	await get_tree().process_frame
	_check("rank 7, next badge, no glow", rp._rank._level == 7 and rp._nextRank.visible and rp._nextRank._level == 8 		and not rp.ui("_nodeBright").visible and not is_instance_valid(rp._txtNote) and info["levelReborn"] == 7 		and not layer._btns[ProfileLayer.INDEX.REBORN].get_node("reddot_reborn").visible)
	_check("armorial frames and digits", rp._rank._imgMain.texture != null and rp._rank._imgNumber.get_child_count() == 1 		and rp._rank._imgNumber.get_child(0).texture != null and rp._nextRank._imgMain.texture != null)
	var big := RebornArmorial.new(123, RebornArmorial.TYPE_NORMAL)
	_check("3-digit badge", big._imgNumber.get_child_count() == 3 and RebornUtils.getRebornImage(123) == "Wuxia_4.png" 		and RebornUtils.getRebornNumberImage(123) == "Challenger")
	big.free()
	# info layer
	rp._onShowLayerInfo()
	await get_tree().create_timer(0.5).timeout
	var il := layer.get_node_or_null("info_layer") as RebornInfoLayer
	_check("info layer with the rank list", il != null and il._scroll.get_item_count() == 1 and il._txtNote != null)
	await _shot("reborn_info")
	if il:
		il.hide_popup()
		await get_tree().create_timer(0.5).timeout
	# reborn confirmation
	rp._onReborn()
	await get_tree().create_timer(0.5).timeout
	var rl := layer.get_node_or_null("reborn_layer") as RebornLayer
	_check("reborn layer: next rank", rl != null and rl._imgRank._level == 8)
	await _shot("reborn_layer")
	if rl:
		rl._onBtnOKClicked()
	await get_tree().create_timer(0.6).timeout
	_check("OK closes the profile", not is_instance_valid(layer))
	# DO_REBORN success -> result layer, tap -> profile on the reborn tab
	var dr := _packet(PacketId.DO_REBORN)
	dr.putByte(RebornNetworkHandler.RESULT_SUCCESS)
	dr.putInt(8)
	dr.putInt(9)
	rn.onGameMessage(PacketId.DO_REBORN, dr.getData())
	await get_tree().create_timer(1.5).timeout
	var res := scene.get_node_or_null("popup_reborn_success") as RebornResultLayer
	_check("result layer", res != null and res._imgRank._level == 8 and res._imgRank.visible)
	# scaleBgrToFull(cc.winSize) in ctor, before the tree: the background covers the whole visible rect (tall phones)
	var win := get_tree().root.get_visible_rect().size
	var bg: Rect2 = (res.ui("_imgPopup") as Control).get_global_rect() if res else Rect2()
	_check("result background full screen %s in %s" % [bg, win], bg.position.y <= 0.5 and bg.end.y >= win.y - 0.5 \
		and bg.position.x <= 0.5 and bg.end.x >= win.x - 0.5)
	await _shot("reborn_result")
	if res:
		res._onBtnCloseClicked()
	await get_tree().create_timer(0.8).timeout
	var again := scene.get_node_or_null("ProfileLayer") as ProfileLayer
	_check("profile reopened on the reborn tab", not is_instance_valid(res) and again != null 		and again._index == ProfileLayer.INDEX.REBORN)
	# DO_REBORN failed -> not enough level
	var df := _packet(PacketId.DO_REBORN)
	df.putByte(RebornNetworkHandler.RESULT_FAILED)
	df.putInt(0)
	df.putInt(0)
	rn.onGameMessage(PacketId.DO_REBORN, df.getData())
	await get_tree().process_frame
	_check("failed popup", scene.get_node_or_null("popup_reborn_failed") != null)
