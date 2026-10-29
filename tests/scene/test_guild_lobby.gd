## Guild lobby offline: a fake guild (leader = me, a deputy, members, an inactive one), common info, weekly goal +
## members' weekly points, league info, 3 application forms -> GuildManager.showPopupFeature opens GuildLobby (5
## buildings, red dots, mail count, weekly widget); the main building opens my guild's detail (members list), the
## member cards (leader's: promote / demote / remove; a member's own view); packets through the handler: members
## (MEMBERS), kick, promote; another guild's detail (join / cancel); the mail popup (applications: decline fades one
## out; invite: search results, invited); the weekly popups (members' points, warning, failed / disbanded).
## Run: godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_guild_lobby.gd [shot_dir]
extends Node

const C := preload("res://scripts/guild/guild_constants.gd")
const P := GuildConstants.MEMBER_POSITION
const ME := 900101
const GUILD_ID := 778
const OTHER_GUILD_ID := 779

var _fail := 0
var _shots := ""
var _now := 0.0
var _scene: Control = null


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


func _net() -> GuildNetworkHandler:
	return GuildManager.getInstance().getNetwork()


func _memberDict(id: int, name_: String, pos: int, online: bool, lastOnlineAgo: float, point: int, reborn: int = 0) -> Dictionary:
	return {"guildID": GUILD_ID, "userID": id, "userName": name_, "userLevel": 80, "userLevelReborn": reborn,
		"userHudID": 0, "userGold": 1234567 + id % 1000 * 1000, "userPosition": pos, "joined": int(_now - 86400 * 40),
		"lastOnline": int(_now - lastOnlineAgo), "isOnline": online, "score": 100, "medal": 1, "contributePoint": point}


func _members() -> Array:
	return [
		_memberDict(ME, "Tôi Là Trưởng Làng", P.LEADER, true, 0, 54321, 3),
		_memberDict(900102, "Phó Làng Cá Mập", P.DEPUTY_LEADER, false, 3600 * 5, 12000),
		_memberDict(900103, "Ngư Dân Chăm Chỉ", P.MEMBER, true, 0, 8800, 1),
		_memberDict(900104, "Thuyền Trưởng Già Nhưng Tên Rất Dài", P.MEMBER, false, 86400 * 2, 300),
		_memberDict(900105, "Lười Biếng", P.MEMBER, false, 86400 * 12, 0),
	]


func _setupGuild() -> GuildData:
	var gm := GuildManager.getInstance()
	var common := GuildCommonInfo.create()
	common.setMaxDeputyLeader(2)
	common.setIsRequestedGift(false)
	common.setHasDailyRewardGift(false)
	common.setNumDayToUnlockFeature(0)
	gm.setGuildCommonInfo(common)
	var g := GuildData.create()
	g.setGuildID(GUILD_ID)
	g.setGuildName("Làng Chài Vui Vẻ")
	g.setGuildDescription("Cùng nhau câu cá, cùng nhau lên cấp. Online mỗi ngày nhé!")
	g.setGuildAvatar(4)
	g.setLevel(5)
	g.setCreated(_now - 86400 * 90)
	g.setStatus(C.STATUS.JOINED)
	g.setGuildNumMember({"max": 30, "current": 5, "nextMax": 35})
	g.setGuildExpInfo({"currentExp": 12500.0, "nextExp": 30000.0})
	g.setGuildMembers(_members().map(func(m): return GuildMemberData.createFromProtoObj(m)))
	var forms := []
	for i in 3:
		var f := GuildUserApplicationForm.create()
		f.setFormID(500 + i)
		f.setGuildID(GUILD_ID)
		f.setUserID(901000 + i)
		f.setUserName(["Cá Heo Nhỏ", "", "Người Mới Vào Nghề"][i])
		f.setUserGold([150000.0, 2500000.0, 999999999.0][i])
		forms.append(f)
	g.setGuildApplicationForms(forms)
	gm.setMyGuildInfo(g)
	# weekly goal 4,200 / 10,000, 1 warning of 3, reset in 2 days; members' weekly points
	gm.setContributeConfigData(GuildContributeConfigData.parseFromFlatObj({
		"dailyCount": 0, "limitPerDay": 3,
		"contribType": [{"id": 1, "itemId": 1, "cost": 0, "point": 100}], "free": [{"id": 1, "count": 1}],
		"guildWeeklyContrib": {"exp": {"current": 4200, "max": 10000}, "warning": {"current": 1, "max": 3},
			"resetTimeMs": (_now + 86400 * 2) * 1000},
		"lastExp": {"current": 6000, "max": 10000},
		"topWeeklyContribute": [{"userID": ME, "point": 2500}, {"userID": 900102, "point": 1200},
			{"userID": 900103, "point": 500}]}))
	var league := GuildLeagueInfo.create()
	league.setTier(3)
	league.setLeagueIndex(1)
	gm.setMyGuildLeagueInfo(league)
	# no automatic warning popups when the lobby opens (tested on their own below)
	UserData.setNumberFromKey(gm.getKeyCacheLastWeeklyWarningCount(), 1)
	gm.setHasWarningWeeklyLastDay(true)
	return g


func _popups(type) -> Array:
	var out := []
	var stack: Array = [_scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if is_instance_of(n, type) and not n.is_queued_for_deletion():
			out.append(n)
		stack.append_array(n.get_children())
	return out


func _closeAll(type) -> void:
	for p in _popups(type):
		p.queue_free()
	await _wait(0.1)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	_now = TimeUtil.now()
	LobbyModule.getInstance().getMyUserInfo()["userId"] = ME
	_scene = Control.new()
	_scene.name = "TestScene"
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	var g := _setupGuild()
	var gm := GuildManager.getInstance()

	# ── the lobby ──
	gm.showPopupFeature()
	var lobby := _scene.get_node_or_null("GuildLobby") as GuildLobby
	_check("lobby opened by showPopupFeature", lobby != null)
	if lobby == null:
		return _fail
	await _wait(0.6)
	_check("registered as the main popup", gm.getGuildMainPopup() == lobby)
	_check("guild id", lobby.getGuildID() == GUILD_ID)
	_check("5 buildings", lobby._mapBtns.size() == 5)
	_check("mail / invite buttons for the leader", (lobby.ui("_btnMail") as Control).visible and (lobby.ui("_btnInvite") as Control).visible)
	_check("mail count 3", (lobby.ui("_txtNumMail") as Label).text == "3" and (lobby.ui("_imgRedDotMail") as Control).visible)
	_check("request red dot (no gift requested today)", lobby.getBtnByType(GuildLobby.BUTTON_TYPE.REQUEST).isReddotEnabled())
	_check("contribute red dot (a free contribution)", lobby.getBtnByType(GuildLobby.BUTTON_TYPE.CONTRIBUTE).isReddotEnabled())
	_check("contribute button shown", (lobby.ui("_btnMainContribute") as Control).visible)
	_check("weekly widget shown: 4,200/10,000", lobby.getWeeklyWidget().visible
		and (lobby.ui("_txtProgress") as Label).text == "4,200/10,000")
	_check("weekly countdown shown", (lobby.ui("_txtTimeLeft") as Label).visible and (lobby.ui("_txtTimeLeft") as Label).text != "")
	# league rank on the league building (UPDATE_GUILD_LEAGUE_RANKING_INFO)
	EventBus.dispatchCustomEvent(CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, {"guilds": []})
	var btnLeague := lobby.getBtnByType(GuildLobby.BUTTON_TYPE.LEAGUE)
	_check("league rank tag 2", btnLeague.getTxtRank() != null and btnLeague.getTxtRank().text == "2")
	await _shot("guild_lobby")

	# ── my guild's detail (main building) ──
	gm._isGuideToContribute = true  # guided to contribute: a hint hand on the contribute button
	lobby.gotoButtonType(GuildLobby.BUTTON_TYPE.MAIN)
	var detail := lobby.get_node_or_null("GuildDetailPopup") as GuildDetailPopup
	_check("main building -> my guild detail", detail is GuildMineDetailPopup)
	if detail == null:
		return _fail
	await _wait(0.6)
	_check("registered as the detail popup", gm.getGuildDetailPopup() == detail)
	_check("guided: hint hand on contribute (turned 190), guide reset", is_instance_valid(detail._nodeHintHand) 		and is_equal_approx(detail._nodeHintHand.rotation_degrees, 190) and not gm.isGuideToContribute())
	_check("5 members listed", detail.getItems().size() == 5)
	var first: GuildMemberMilestone = detail.getItems()[0]
	_check("leader first (me)", first.getUserID() == ME)
	_check("edit info for the leader", (detail.ui("_btnEditInfo") as Control).visible)
	_check("members 5/30", (detail.ui("_txtMember") as Label).text == "5/30")
	_check("level progress 12,500/30,000", (detail.ui("_txtProgressLevel") as Label).text == "12,500/30,000")
	await _shot("guild_detail_mine")

	# members answer (MEMBERS protobuf) refreshes the list
	var body := Proto.encode("guild.ResponseGetGuildMembers", {"guildId": GUILD_ID, "members": _members()})
	_net().onServiceResponse2(ProtoCmd.MEMBERS, _proto(ProtoCmd.MEMBERS, body))
	await _wait(0.2)
	_check("MEMBERS -> list refreshed (5)", detail.getItems().size() == 5)
	g = gm.getMyGuildInfo()

	# the deputy's card seen by me (leader)
	var deputyItem: GuildMemberMilestone = null
	var memberItem: GuildMemberMilestone = null
	for it in detail.getItems():
		if it.getUserID() == 900102:
			deputyItem = it
		if it.getUserID() == 900103:
			memberItem = it
	detail._onItemClicked(deputyItem)
	await _wait(0.5)
	var card = detail.getMemberDetailPopup()
	_check("leader card", card is GuildMemberDetailLeader)
	if card:
		_check("deputy: demote on, promote off, remove shown", not (card.ui("_btnDemote") as BaseButton).disabled
			and (card.ui("_btnPromote") as BaseButton).disabled and (card.ui("_btnRemove") as Control).visible)
	await _shot("guild_member_card_leader")
	# promote answer for the member: the event updates an open card of that member
	detail.hideUserDetail()
	await _wait(0.4)
	detail._onItemClicked(memberItem)
	await _wait(0.5)
	card = detail.getMemberDetailPopup()
	if card:
		_check("member: promote on, demote off", not (card.ui("_btnPromote") as BaseButton).disabled
			and (card.ui("_btnDemote") as BaseButton).disabled)
	_net().onGuildPromoteResponse({"userID": 900103, "guildID": GUILD_ID, "position": P.DEPUTY_LEADER})
	await _wait(0.1)
	if card:
		_check("promoted: demote on now", not (card.ui("_btnDemote") as BaseButton).disabled
			and (card.ui("_txtUserPosition") as Label).text == GuildUtils.getGuildPositionString(P.DEPUTY_LEADER))
	await _shot("guild_member_card_promoted")
	# kick the lazy one: the list and the counts follow
	_net().onGuildKickMemberResponse({"guildID": GUILD_ID, "userID": 900105, "result": C.KICK_RESULT.KICK_SUCCESS})
	await _wait(0.3)
	_check("kicked: 4 members, card closed", detail.getItems().size() == 4 and g.getMemberByUserID(900105) == null
		and not GuildLobbyUtils.isValid(detail.getMemberDetailPopup()))
	detail.hide_popup()
	await _wait(0.5)
	_check("detail closed -> unregistered", gm.getGuildDetailPopup() == null)

	# ── a plain member's view: the card without promote / demote ──
	g.getMe().setPosition(P.MEMBER)
	lobby.setInfo(g, false)
	_check("member: no mail / invite", not (lobby.ui("_btnMail") as Control).visible)
	lobby.gotoButtonType(GuildLobby.BUTTON_TYPE.MAIN)
	detail = lobby.get_node_or_null("GuildDetailPopup") as GuildDetailPopup
	await _wait(0.6)
	_check("member: no edit info", detail != null and not (detail.ui("_btnEditInfo") as Control).visible)
	if detail:
		for it in detail.getItems():
			if it.getUserID() == 900102:
				detail._onItemClicked(it)
		await _wait(0.5)
		card = detail.getMemberDetailPopup()
		_check("member card (not leader's)", card is GuildMemberDetail and not (card is GuildMemberDetailLeader))
		if card:
			_check("member card: no remove", not (card.ui("_btnRemove") as Control).visible)
		await _shot("guild_member_card")
		detail.hide_popup()
		await _wait(0.5)
	g.getMe().setPosition(P.LEADER)
	lobby.setInfo(g, false)

	# ── another guild's detail ──
	var other := GuildData.create()
	other.setGuildID(OTHER_GUILD_ID)
	other.setGuildName("Hội Câu Đêm")
	other.setGuildDescription("Chỉ nhận người chơi trên cấp 100.")
	other.setGuildAvatar(7)
	other.setLevel(9)
	other.setCreated(_now - 86400 * 400)
	other.setStatus(C.STATUS.CAN_JOIN)
	other.setGuildNumMember({"max": 40, "current": 2, "nextMax": 40})
	other.setGuildExpInfo({"currentExp": 90000.0, "nextExp": 0.0})
	var om := []
	for d in [_memberDict(910001, "Chủ Hội Câu", P.LEADER, true, 0, 99999), _memberDict(910002, "Cá Voi", P.MEMBER, false, 7200, 10)]:
		d["guildID"] = OTHER_GUILD_ID
		om.append(GuildMemberData.createFromProtoObj(d))
	other.setGuildMembers(om)
	gm.setListGuild([other])
	var otherPopup := GuildDetailPopup.showPopup(null, other)
	_check("other guild -> GuildOtherDetailPopup", otherPopup is GuildOtherDetailPopup)
	await _wait(0.6)
	if otherPopup:
		_check("other: join hidden (I have a guild)", not (otherPopup.ui("_btnJoin") as Control).visible)
		_check("other: gold mode, total gold", (otherPopup.ui("_txtWeekContribute") as Label).text
			== GuildUtils.formatNumber(om[0].getUserGold() + om[1].getUserGold()))
		_check("other: level MAX", (otherPopup.ui("_txtProgressLevel") as Label).text == "90,000 (MAX)")
		await _shot("guild_detail_other")
		# join / cancel answers (as if I had no guild)
		(otherPopup.ui("_btnJoin") as Control).visible = true
		_net().onGuildJoinResponse({"guildID": OTHER_GUILD_ID, "action": C.JOIN_ACTION.JOIN})
		await _wait(0.5)
		_check("join request -> cancel shown", (otherPopup.ui("_btnCancel") as Control).visible
			and not (otherPopup.ui("_btnJoin") as Control).visible)
		otherPopup.hide_popup()
		await _wait(0.5)

	# ── mail popup: applications ──
	var mail := GuildMailPopup.showPopup(lobby, GUILD_ID, GuildMailPopup.TAB.MAIL)
	_check("mail popup", mail != null)
	await _wait(0.6)
	if mail:
		_check("3 applications", mail.getFormMilestones().size() == 3)
		_check("mail tab active", (mail.ui("_pnlMail") as Control).visible and not (mail.ui("_pnlInvite") as Control).visible)
		await _shot("guild_mail_forms")
		_net().onBrowseGuildApplicationForm({"action": C.APPLICATION_PROCESS.DECLINE, "formID": 501, "guildID": GUILD_ID})
		await _wait(0.5)
		_check("declined form removed (2 left)", mail.getFormMilestones().size() == 2 and g.getGuildApplicationForms().size() == 2)
		_check("lobby mail count 2", (lobby.ui("_txtNumMail") as Label).text == "2")
		# invite tab: search results
		mail.setTab(GuildMailPopup.TAB.INVITE)
		_check("invite tab active", (mail.ui("_pnlInvite") as Control).visible and not (mail.ui("_pnlMail") as Control).visible)
		_net().onGuildSearchUserResponse({"users": [
			{"guildID": 0, "userID": 920001, "userName": "Ngư Phủ Tự Do", "userGold": 5000000},
			{"guildID": 345, "userID": 920002, "userName": "Đã Có Làng", "userGold": 12000},
			{"guildID": 0, "userID": 920003, "userName": "Tân Thủ", "userGold": 800}]})
		await _wait(0.3)
		_check("3 search results", mail.getSearchMilestones().size() == 3)
		_check("user with a guild: invite off", not mail.getInviteMilestone(920002).isBtnInviteEnabled()
			and mail.getInviteMilestone(920001).isBtnInviteEnabled())
		_net().onGuildInviteUserResponse({"user": {"userID": 920001, "userName": "Ngư Phủ Tự Do"}})
		_check("invited -> invite off", not mail.getInviteMilestone(920001).isBtnInviteEnabled())
		await _shot("guild_mail_invite")
		_net().onGuildSearchUserResponse({"users": []})
		await _wait(0.2)
		_check("no result -> not found panel", (mail.ui("_pnlNoneInvite") as Control).visible)
		mail.hide_popup()
		await _wait(0.5)

	# ── weekly popups ──
	var weekly := GuildWeeklyMemberContributePopup.showPopup()
	_check("weekly members popup", weekly != null)
	await _wait(0.6)
	if weekly:
		var items := weekly.getItems()
		_check("4 members by weekly points (me first)", items.size() == 4 and items[0].getInfo().getUserID() == ME)
		await _shot("guild_weekly_members")
		weekly._onItemClicked(items[1])
		await _wait(0.5)
		_check("weekly: member card", weekly.getMemberDetailPopup() is GuildMemberDetailLeader)
		await _shot("guild_weekly_member_card")
		weekly.hide_popup()
		await _wait(0.5)
	var warning := GuildWarningWeeklyContributePopup.showPopup()
	_check("warning popup", warning != null)
	await _wait(0.6)
	if warning:
		_check("warning: progress 4,200/10,000 + time left", (warning.ui("_txtProgress") as Label).text == "4,200/10,000"
			and (warning.ui("_txtTimeLeft") as Label).visible)
		_check("warning: free contribution red dot", (warning.ui("_imgContributeRedDot") as Control).visible)
		await _shot("guild_weekly_warning")
		warning.hide_popup()
		await _wait(0.5)
	var weeklyData = gm.getContributeConfigData().getGuildWeeklyContrib()
	weeklyData.setWarningCnt(2)
	_check("2nd warning -> failed warning", gm.isWarningWeeklyFailed())
	lobby.checkWarningWeekly()
	await _wait(0.6)
	var fails := _popups(GuildFailWeeklyContributePopup)
	_check("lobby shows the failed popup", fails.size() == 1)
	if fails.size() == 1:
		_check("failed: last week 6,000/10,000, no quick join", (fails[0].ui("_txtProgress") as Label).text == "6,000/10,000"
			and not (fails[0].ui("_btnQuickJoin") as Control).visible)
		await _shot("guild_weekly_failed")
		fails[0].hide_popup()
		await _wait(0.5)
	_check("failed warning seen (cached)", not gm.isWarningWeeklyFailed())
	weeklyData.setWarningCnt(3)
	var destroyed := GuildFailWeeklyContributePopup.showPopup()
	await _wait(0.6)
	if destroyed:
		_check("disbanded: quick join", (destroyed.ui("_btnQuickJoin") as Control).visible)
		await _shot("guild_weekly_destroyed")
		destroyed.hide_popup()
		await _wait(0.5)

	# ── core calls on the main popup ──
	lobby.checkSuggestKick()
	lobby.refreshReddot()
	lobby.setMemberInfo(GUILD_ID, g.getGuildMembers())
	lobby.setCommonInfo(g)
	lobby.hideShop()
	_check("core calls on the lobby ok", is_instance_valid(lobby))
	gm.hideMainLayer()
	await _wait(0.2)
	_check("hidden -> unregistered", gm.getGuildMainPopup() == null)
	return _fail
