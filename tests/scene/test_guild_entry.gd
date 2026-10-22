## Guild entry views offline (fake common info / provinces / guild list / invitations fed as protobuf packets):
## the lobby guild button (bottom bar, red dot) + the introduction (no longer in the first-enter queue), the search popup
## (invitations on top, join / cancel, decline, province dropdown, kicked notice popup), the create / edit popups
## (badge chooser, required level, name error, edit lock countdown), the inform / reward / level-up / "get
## contribute" popups.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_guild_entry.gd [shot_dir]
extends Node

const C := preload("res://scripts/guild/guild_constants.gd")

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


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


static func _proto(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([1, cmd >> 8, cmd & 255, 0])
	var n := PackedByteArray()
	n.resize(4)
	n.encode_s32(0, body.size())
	return b + n + body


func _feed(cmd: int, type: String, msg: Dictionary) -> bool:
	return GuildManager.getInstance().getNetwork().onServiceResponse2(cmd, _proto(cmd, Proto.encode(type, msg)))


func _guild(id: int, name_: String, lv: int, cur: int, mx: int, loc: String, avatar: int = 2, status: int = 1) -> Dictionary:
	return {"guildID": id, "guildName": name_, "guildLevel": lv, "currentMember": cur, "maxMember": mx,
		"locationCode": loc, "guildAvatar": avatar, "guildStatus": status, "requireLevel": 10 * lv,
		"guildDescription": "Làng chài số %d" % id, "currentExp": 1200, "nextExp": 5000}


func _closeAll(scene: Node) -> void:
	for c in scene.get_children():
		if c is PopupBehavior or c is GuildRewardPopup or c is GuildIntroductionLayer:
			c.queue_free()
	await _wait(0.1)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	me["userId"] = 791000 + randi() % 1000
	me["level"] = 120
	me["gold"] = 5000000
	me["ticket"] = 900
	lm.getData()["timesEnterMenu"] = 0
	var gm := GuildManager.getInstance()
	gm.clearOnLogin()
	gm.setIsAvailable(true)
	# common info (no guild, feature open, my gift request done -> red dot), provinces, invitations
	_check("common info handled", _feed(ProtoCmd.GUILD_MINE_INFO, "guild.ResponseGuildCommonInfo", {
		"creationUnit": ItemConstants.ITEM_ID.GEM, "creationFee": 200, "editionFee": 100, "numOfHelping": 5,
		"numDayToUnlockFeature": 0, "rangeRequireLevel": [10, 50, 100, 500], "isRequestGift": false}))
	_check("provinces handled", _feed(ProtoCmd.GUILD_LOCATION_INFO, "location.ResponseLocationInfo", {"provinces": [
		{"code": "01", "name": "Hà Nội"}, {"code": "15", "name": "Hải Phòng"}, {"code": "37", "name": "Đà Nẵng"},
		{"code": "79", "name": "TP. Hồ Chí Minh"}, {"code": "92", "name": "Cần Thơ"}, {"code": "48", "name": "Huế"},
		{"code": "56", "name": "Khánh Hòa"}, {"code": "75", "name": "Đồng Nai"}, {"code": "74", "name": "Bình Dương"},
		{"code": "31", "name": "Hải Dương"}], "defaultProvinceCode": ""}))
	_check("invitations handled", _feed(ProtoCmd.GUILD_INVITATION_GET, "guild.ResponseGuildInvitationGet",
		{"guilds": [_guild(501, "Ngư Ông", 7, 18, 30, "15", 4)]}))
	_check("red dot: invitation / gift request", gm.hasRedDot())

	# ── the lobby: guild button in the bottom bar + the introduction
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await _wait(1.8)
	var lobby := get_tree().current_scene as LobbyLayer
	_check("lobby", lobby != null)
	if lobby == null:
		return _fail
	var btn := lobby.getBtnGuild()
	_check("guild button in the bottom bar", btn != null and btn.get_parent() == lobby.ui("_layoutBot"))
	_check("guild icon registered", gm.getGuildIcon() == btn)
	_check("guild button unlocked, red dot", btn != null and not btn.isLock() and btn.ui("_imgReddot").visible)
	_check("league score flies to the guild button", lobby._getItemDesNode(ItemConstants.ITEM_ID.GUILD_LEAGUE_SCORE) == btn)
	# the JS took the introduction out of the first-enter queue (MenuLayer.checkPopups): not shown, still pending
	var intro := get_tree().current_scene.get_node_or_null(GuildIntroductionLayer.NODE_NAME)
	_check("introduction not in the first-enter queue", intro == null and gm.hasIntroduction())
	lobby._popupGuildIntroduction()  # still callable on its own
	await _wait(0.4)
	intro = get_tree().current_scene.get_node_or_null(GuildIntroductionLayer.NODE_NAME)
	_check("introduction shown on demand", intro != null)
	await _shot("guild_intro")
	if intro:
		intro.hide_layer()
	await _wait(0.3)
	_check("introduction once per user", not gm.hasIntroduction())
	await _shot("guild_lobby_button")
	gm.getGuildCommonInfo().setNumDayToUnlockFeature(3)
	btn.reSyncData()
	_check("locked icon", btn.isLock())
	gm.getGuildCommonInfo().setNumDayToUnlockFeature(0)
	btn.reSyncData()
	var scene := get_tree().current_scene

	# ── the search popup: invitation (title + row), then the list (title + rows), load more
	var search := GuildSearchPopup.showPopupSearch()
	_check("search popup", search != null and gm.getGuildSearchPopup() == search)
	await _wait(0.5)
	_check("list handled", _feed(ProtoCmd.GUILD_LIST, "guild.ResponseGetListGuild", {"page": 0, "hasMore": true,
		"guilds": [_guild(501, "Ngư Ông", 7, 18, 30, "15", 4), _guild(502, "Biển Xanh", 12, 23, 31, "79", 1),
			_guild(503, "Thuyền Rồng Vàng", 3, 20, 20, "01", 6), _guild(504, "Sóng Bạc", 1, 1, 20, "37", 9),
			_guild(505, "Hải Âu", 5, 9, 25, "92", 3, C.STATUS.SENT_JOIN)]}))
	await _wait(0.6)
	var ms := search.getMilestones()
	_check("invitation + 4 guilds (the invited one once)", ms.size() == 5 and ms[0] is GuildInvitationToJoinMilestone)
	_check("list items: 2 titles + 5 rows", search.getScrollList().get_item_count() == 7)
	_check("load more shown", search.ui("_btnLoadMore").visible)
	var full: GuildInfoMilestone = search.getGuildMilestone(503)
	# (JS isFullMember counts the loaded members: none loaded in the list -> join shown)
	_check("guild 503 joinable", full != null and full.ui("_btnJoin").visible)
	var sent: GuildInfoMilestone = search.getGuildMilestone(505)
	_check("sent request: cancel", sent != null and sent.ui("_btnCancel").visible and not sent.ui("_btnJoin").visible)
	_check("province shown", (ms[1].ui("_txtLocation") as Label).text == "TP. Hồ Chí Minh")
	await _shot("guild_search")
	# join answered: cancel shows
	gm.getNetwork().onGuildJoinResponse({"guildID": 502, "action": C.JOIN_ACTION.JOIN})
	await _wait(0.4)
	var m502: GuildInfoMilestone = search.getGuildMilestone(502)
	_check("join -> cancel", m502.ui("_btnCancel").visible and gm.getGuildInfo(502).getStatus() == C.STATUS.SENT_JOIN)
	# the invitation declined: its row and title leave
	gm.getNetwork().onBrowseGuildInvitationsResponse({"guildID": 501, "action": C.INVITATION_PROCESS.DECLINE})
	await _wait(0.2)
	_check("invitation row removed", not search.getMilestones().any(func(m): return m is GuildInvitationToJoinMilestone))
	_check("invitation title removed", search.getScrollList().get_item_count() == 5)
	# the province dropdown
	var sel := search.getLocationSelectWidget()
	_check("province: -all- first", sel.getSelectedId() == C.LOCATION_CODE_ALL)
	sel.onPressed()
	await _wait(0.5)
	_check("dropdown open", sel.getDropdown().visible and sel.getDropdown().isShown())
	await _shot("guild_search_dropdown")
	var opt: GuildLocationOptionWidget = sel.getDropdown()._optionWidgets[3]
	opt.onPressed()
	await _wait(0.4)
	_check("province chosen", sel.getSelectedId() == "37" and not sel.getDropdown().visible)
	# kicked: the header callout, the notice popup
	var kicked := GuildData.create()
	kicked.setGuildID(777)
	kicked.setGuildName("\"Cá Mập\"")
	kicked.setGuildAvatar(8)
	gm.getGuildCommonInfo().setKickedNotifies([kicked])
	search._checkInvitations()
	var ip := GuildInvitationJoinPopup.showPopup(search)
	await _wait(0.5)
	_check("kick notice popup", ip != null and ip.getMilestones().size() == 1 and ip.getMilestones()[0] is GuildKickNotifyMilestone)
	await _shot("guild_kick_notice")
	if ip:
		ip.hide_popup()
	await _wait(0.4)
	search.hide_popup()
	await _wait(0.4)
	_check("search popup unregistered", gm.getGuildSearchPopup() == null)

	# ── create popup: fee, required level, name error, badge chooser
	var create := GuildInfoPopup.showPopup(GuildInfoPopup.TYPE.CREATION) as GuildCreatePopup
	await _wait(0.5)
	_check("create popup", create != null and gm.getGuildCreationPopup() == create)
	_check("required level 10, prev disabled", create.getRequireLevel() == 10 and create._btnGuildRequireLevelPrev.disabled)
	create._onBtnGuildRequireLevelNextClicked()
	_check("next level 50", create.getRequireLevel() == 50 and create._txtGuildRequireLevel.text == "50")
	create._onBtnCreateClicked()
	_check("empty name: error", create.isGuildNameError())
	await _wait(0.3)
	var nameBox := create.getNameEditBox()
	nameBox.setString("Làng Chài Vui Vẻ")
	create._guildNameEditBoxDelegate.editBoxReturn(nameBox)
	_check("name set, error cleared", create._txtGuildName.text == "Làng Chài Vui Vẻ" and not create.isGuildNameError())
	_check("province picker opens upward", create.getLocationSelectWidget().getDropdown().position.y < 0)
	await _shot("guild_create")
	create._onBtnChooseBadgeClicked()
	await _wait(0.5)
	var chooser = create._chooseBadgePopup
	_check("badge chooser: 10 badges", chooser != null and chooser.getBadges().size() == 10)
	await _shot("guild_choose_badge")
	if chooser:
		chooser.onChooseBadge(chooser.getBadges()[6])
	_check("badge 7 chosen", create.getBadge() == 7)
	if chooser:
		chooser.hide_popup()
	create.getLocationSelectWidget().onPressed()
	await _wait(0.5)
	await _shot("guild_create_dropdown")
	create.getLocationSelectWidget().getDropdown().hide_dropdown()
	await _wait(0.3)
	var info := create.getCreationInfo()
	_check("creation info", info.getGuildName() == "Làng Chài Vui Vẻ" and info.getGuildAvatar() == 7 \
		and info.getRequireLevel() == 50 and info.getLocationCode() == "01")
	gm.getNetwork().onErrorResponse({"errorCode": C.ERROR_CODE.GUILD_NAME_EXISTED})
	_check("name existed error", create.isGuildNameError())
	create.hide_popup()
	await _wait(0.4)

	# ── edit popup: my guild's info, name locked for a while
	var mine := GuildData.createFromProtobufObj(_guild(600, "Thủy Thủ", 9, 12, 30, "79", 5))
	mine.setRequireLevel(100)
	mine.setNextTimeToEditInfo(TimeUtil.now() + 3 * 3600)
	gm.setMyGuildInfo(mine)
	var edit := GuildInfoPopup.showPopup(GuildInfoPopup.TYPE.EDITION) as GuildEditPopup
	await _wait(0.6)
	_check("edit popup filled", edit != null and edit._txtGuildName.text == "Thủy Thủ" and edit.getRequireLevel() == 100 \
		and edit.getBadge() == 5 and edit.getLocationSelectWidget().getSelectedId() == "79")
	_check("name locked with countdown", edit.ui("_imgInputGuildNameDisable").visible and edit.ui("_txtGuildNameEditCooldown").visible)
	_check("nothing changed", not edit._checkEditionInfo())
	await _shot("guild_edit")
	edit.hide_popup()
	await _wait(0.4)
	gm.setMyGuildInfo(null)

	# ── inform popups (manager), reward popup, level up, get contribute
	gm.popupRemindClaimGift(Callable())
	await _wait(0.5)
	var remind := scene.get_node_or_null("popupRemindClaimGift") as GuildInformPopup
	_check("remind claim gift popup", remind != null)
	await _shot("guild_inform_remind")
	await _closeAll(scene)
	var inform := GuildInformPopup.new()
	scene.add_child(inform)
	inform.setGuildName("Thủy Thủ")
	inform.setTitle(Localization.text("txt_create_guild_successfully"))
	inform.setBadge(GuildUtils.getGuildBadgeFile(5))
	inform.show_popup()
	await _wait(0.5)
	await _shot("guild_inform_created")
	await _closeAll(scene)
	gm.showRewardPopup([ItemGiftData.create(ItemConstants.ITEM_ID.GOLD, 50000), ItemGiftData.create(ItemConstants.ITEM_ID.GEM, 20),
		ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT, 300), ItemGiftData.create(ItemConstants.ITEM_ID.FREEZE, 3)])
	var reward := scene.get_node_or_null("GuildRewardPopup") as GuildRewardPopup
	_check("reward popup", reward != null and reward.getItems().size() == 4)
	await _wait(2.3)
	_check("reward anim done", reward != null and reward.isDoneAnim())
	await _shot("guild_reward")
	if reward:
		reward._onBtnClaimClicked()
		await _wait(2.6)
	_check("reward popup closed", not is_instance_valid(reward))
	gm.setMyGuildInfo(mine)
	var up := GuildLevelUpPopup.showPopup()
	await _wait(1.8)
	_check("level up popup: 1 benefit", up != null and up._txtLevel.text == "9")
	await _shot("guild_level_up")
	await _closeAll(scene)
	var getc := PopupManager.showLayerClass(GuildGetContributeGuildPopup, "GuildGetContributeGuildPopup")
	await _wait(0.5)
	_check("get contribute popup", getc != null)
	await _shot("guild_get_contribute")
	await _closeAll(scene)
	var prog := GuildLevelProgressWidget.create()
	scene.add_child(prog)
	prog.position = Vector2(320, 300)
	prog.setData(9, 1200, 5000)
	_check("progress text", (prog.ui("_txtProgressLevel") as Label).text.begins_with("1,200/5,000"))
	await _shot("guild_progress")
	prog.queue_free()
	gm.setMyGuildInfo(null)
	return _fail
