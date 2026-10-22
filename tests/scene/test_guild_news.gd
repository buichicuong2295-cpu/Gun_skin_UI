## Guild messages screen offline: a fake guild (members, common info) with chats (text / emo, mine / others),
## notifies (join / leave / kick / create / promote / demote), daily gift requests (helpable / helped by me / mine /
## expired), league tier messages and the daily news (GUILD_DAILY_NEWS: top members daily + weekly, rank change,
## inactive members); then packets through the handler (CHATS / NOTIFIES / REQUESTS / LEAGUE_RESULT_MESSAGES / CHAT /
## UPDATE_CHAT / REQUEST_DAILY_GIFT / HELP_DAILY_GIFT / CLAIM_DAILY_GIFT), the chat edit box + cooldown, the emo panel.
## Run: godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_guild_news.gd [shot_dir]
extends Node

const C := preload("res://scripts/guild/guild_constants.gd")
const T := GuildConstants.MESSAGE_TYPE
const ME := 900001
const GUILD_ID := 777

var _fail := 0
var _shots := ""
var _now := 0.0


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


static func _flat(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	return _proto(cmd, FlatBuf.encode("guild." + type, msg))


func _net() -> GuildNetworkHandler:
	return GuildManager.getInstance().getNetwork()


func _member(id: int, name_: String, pos: int, online: bool, lastOnlineAgo: float) -> GuildMemberData:
	var m := GuildMemberData.create()
	m.setGuildID(GUILD_ID)
	m.setUserID(id)
	m.setUserName(name_)
	m.setPosition(pos)
	m.setIsOnline(online)
	m.setLastOnline(_now - lastOnlineAgo)
	m.setUserLevel(50)
	return m


func _chat(id: String, userId: int, name_: String, ago: float, type: int, content: String) -> Dictionary:
	return {"chatID": id, "userID": userId, "userName": name_, "time": int(_now - ago), "type": type, "content": content}


func _setupGuild() -> GuildData:
	var gm := GuildManager.getInstance()
	var common := GuildCommonInfo.create()
	common.setNumberEachRequestGift(3)
	common.setIsRequestedGift(false)
	common.setHasDailyRewardGift(false)
	gm.setGuildCommonInfo(common)
	var g := GuildData.create()
	g.setGuildID(GUILD_ID)
	g.setGuildName("Làng Chài Vui")
	g.setGuildAvatar(3)
	g.setGuildScore(1234567)
	g.setLevel(4)
	g.setGuildMembers([
		_member(ME, "Tôi Đây", C.MEMBER_POSITION.LEADER, true, 0),
		_member(900002, "Cá Mập Con", C.MEMBER_POSITION.MEMBER, true, 0),
		_member(900003, "Ngư Dân Già", C.MEMBER_POSITION.DEPUTY_LEADER, false, 3600),
		_member(900004, "Thuyền Trưởng", C.MEMBER_POSITION.MEMBER, false, 86400 * 4),
		_member(900005, "Lưới Rách", C.MEMBER_POSITION.MEMBER, false, 86400 * 9),
	])
	gm.setMyGuildInfo(g)
	return g


func _fillGuild(g: GuildData) -> void:
	g.setChats([
		GuildChatContent.createFromFlatBuffer(_chat("c1", 900002, "Cá Mập Con", 7000, T.CHAT_TEXT, "Chào cả làng! Hôm nay săn boss không?")),
		GuildChatContent.createFromFlatBuffer(_chat("c2", ME, "Tôi Đây", 6800, T.CHAT_TEXT, "Có chứ, 8h tối nhé")),
		GuildChatContent.createFromFlatBuffer(_chat("c3", 900003, "Ngư Dân Già", 6500, T.CHAT_EMO, "emo_3.png")),
		GuildChatContent.createFromFlatBuffer(_chat("c4", ME, "Tôi Đây", 6400, T.CHAT_EMO, "emo_7.png")),
		GuildChatContent.createFromFlatBuffer(_chat("c5", 900002, "Cá Mập Con", 3000, T.CHAT_TEXT,
			"Một tin nhắn thật dài để xem chữ có xuống dòng đúng trong khung không, nhiều chữ lắm luôn")),
	])
	g.setNotifies([
		GuildMessage.create("n1", ME, "Tôi Đây", _now - 90000, T.CREATE),
		GuildMessage.create("n2", 900004, "Thuyền Trưởng", _now - 8000, T.JOIN),
		GuildMessage.create("n3", 900006, "Khách Lạ", _now - 7900, T.LEAVE),
		GuildMessage.create("n4", 900007, "Phá Làng", _now - 7800, T.KICK),
		GuildMessage.create("n5", 900003, "Ngư Dân Già", _now - 7700, T.PROMOTE),
		GuildMessage.create("n6", 900004, "Thuyền Trưởng", _now - 7600, T.DEMOTE),
	])
	# requests expire at local midnight: shrink their ages right after midnight so r1..r3 stay today's (same order)
	var secsToday := fmod(_now + float(Time.get_time_zone_from_system()["bias"]) * 60, 86400.0)
	var k := clampf((secsToday - 120) / 5000.0, 0.01, 1.0)
	g.setRequests([
		GuildRequestGift.createRequest("r1", 900002, "Cá Mập Con", _now - 5000 * k, T.REQUEST,
			[GuildRequestGift.createHelper(900003, "Ngư Dân Già")]),
		GuildRequestGift.createRequest("r2", 900003, "Ngư Dân Già", _now - 4500 * k, T.REQUEST,
			[GuildRequestGift.createHelper(ME, "Tôi Đây")]),
		GuildRequestGift.createRequest("r3", ME, "Tôi Đây", _now - 4000 * k, T.REQUEST,
			[GuildRequestGift.createHelper(900002, "Cá Mập Con"), GuildRequestGift.createHelper(900003, "Ngư Dân Già")]),
		GuildRequestGift.createRequest("r4", 900004, "Thuyền Trưởng", _now - 86400 * 2, T.REQUEST, []),
	])
	g.setGuildLeagueNotifies([
		GuildLeagueTierMessage.createTier("l1", C.RANK_STATUS.UP, 3, _now - 9000, T.LEAGUE_NOTIFY_RESULT),
		GuildLeagueTierMessage.createTier("l2", C.RANK_STATUS.DOWN, 2, _now - 2000, T.LEAGUE_NOTIFY_RESULT),
		GuildLeagueTierMessage.createTier("l3", C.RANK_STATUS.STAND_BY, 4, _now - 1500, T.LEAGUE_NOTIFY_RESULT),
	])


func _countType(popup: GuildNewsPopup, script: Script) -> int:
	var n := 0
	for w in popup.getMessageWidgets():
		if is_instance_valid(w) and w.get_script() == script:
			n += 1
	return n


func _findWidget(popup: GuildNewsPopup, id: String) -> GuildMessageMilestone:
	for w in popup.getMessageWidgets():
		if is_instance_valid(w) and w.getMessageID() == id:
			return w
	return null


## scroll so the widget's slot is at the list's top
func _scrollTo(popup: GuildNewsPopup, w: Control) -> void:
	var sl := popup.getScrollList()
	sl._relayout()
	var slot := w.get_parent() as Control
	sl.scroll_to(slot.position.y, 0)
	await _wait(0.1)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	_now = TimeUtil.now()
	LobbyModule.getInstance().getMyUserInfo()["userId"] = ME
	GuildManager.TIME_TO_UPDATE_CHAT = 5
	GuildManager.TIME_TO_UPDATE_CHAT_ORIGINAL = 5
	GuildManager.ENABLE_CHAT_TIME = 0
	var g := _setupGuild()
	_fillGuild(g)
	_check("requests: 4 kept (none done)", g.getRequests().size() == 4)

	# daily news (protobuf GUILD_DAILY_NEWS) before the popup opens: it reads the news on enter
	var news := Proto.encode("guild.ResponseGuildNotification", {
		"createdAt": int(_now - 1000),
		"rankChange": {"changeType": ProtoEnum.guild.LeagueRankChangeType.PROMOTED, "previousPosition": 5, "currentPosition": 2},
		"dailyTopMembers": {"topMembers": [
			{"userId": 900002, "userName": "Cá Mập Con", "score": 98765, "rank": 1},
			{"userId": ME, "userName": "Tôi Đây", "score": 54321, "rank": 2},
			{"userId": 900003, "userName": "Ngư Dân Già", "score": 12000, "rank": 3},
			{"userId": 900004, "userName": "Thuyền Trưởng", "score": 800, "rank": 4}]},
		"weeklyTopMembers": {"topMembers": [
			{"userId": ME, "userName": "Tôi Đây", "score": 1500000, "rank": 1},
			{"userId": 900002, "userName": "Cá Mập Con", "score": 900000, "rank": 2}]},
		"userIdInactive": [900004, 900005, 123456],
		"inactiveWarnDay": 3})
	_check("GUILD_DAILY_NEWS handled", _net().onServiceResponse2(ProtoCmd.GUILD_DAILY_NEWS, _proto(ProtoCmd.GUILD_DAILY_NEWS, news)))
	var notis := g.getNotifications()
	_check("news parsed: 4 daily / 2 weekly / rank 5->2 / 3 inactive ids", notis.size() == 1
		and notis[0].getDailyTopMembers().size() == 4 and notis[0].getWeeklyTopMembers().size() == 2
		and notis[0].getLeagueRankChangeInfo().currentPosition == 2 and notis[0].getUserIdsInactive().size() == 3)

	var popup := GuildNewsPopup.showPopup(self)
	_check("popup shown", popup != null)
	if popup == null:
		return _fail
	await _wait(0.8)
	var gm := GuildManager.getInstance()
	_check("registered as the news popup", gm.getGuildNewsPopup() == popup)
	_check("guild id", popup.getGuildID() == GUILD_ID)
	# 5 chats + 6 notifies + 4 requests + 3 league + news (date, daily top, weekly top, rank change, inactive)
	var nInfo := popup.getMessagesInfo().size()
	_check("messages: 23 (%d)" % nInfo, nInfo == 23)
	_check("widgets = messages", popup.getMessageWidgets().size() == nInfo)
	_check("2 text / 2 emo + 1 text", _countType(popup, GuildChatTextMessage) == 3 and _countType(popup, GuildChatEmoMessage) == 2)
	_check("6 notifies", _countType(popup, GuildNotifyMessage) == 6)
	_check("requests: 1 mine, 3 others", _countType(popup, GuildRequestMessageMine) == 1 and _countType(popup, GuildRequestMessageOther) == 3)
	_check("3 league messages", _countType(popup, GuildLeagueNotifyMilestone) == 3)
	_check("news: date, 2 top panels, rank change, inactive", _countType(popup, GuildNewsDateWidget) == 1
		and _countType(popup, GuildTopMemberPanel) == 2 and _countType(popup, GuildRankChangeMessageWidget) == 1
		and _countType(popup, GuildInactiveMemberPanel) == 1)
	var infos := popup.getMessagesInfo()
	var sorted := true
	for i in range(1, infos.size()):
		if infos[i].getTime() < infos[i - 1].getTime():
			sorted = false
	_check("sorted by time", sorted)
	_check("news date first of its group", infos.find(infos.filter(func(m): return m.getType() == T.NEWS_DATE)[0])
		< infos.find(infos.filter(func(m): return m.getType() == T.TOP_MEMBERS_DAILY)[0]))
	var r1 := _findWidget(popup, "r1") as GuildRequestMessageOther
	var r2 := _findWidget(popup, "r2") as GuildRequestMessageOther
	var r3 := _findWidget(popup, "r3") as GuildRequestMessageMine
	var r4 := _findWidget(popup, "r4") as GuildRequestMessageOther
	_check("r1 helpable: help enabled, 1/3", r1 and not r1._btnHelp.disabled and r1._txtProgress.text == "1/3")
	_check("r2 helped by me: help disabled", r2 and r2._btnHelp.disabled)
	# the JS end-of-day formula (UTC day end + timezone offset) is already past from local 00:00 to the zone's offset
	# hour (00-07 in UTC+7): the time left is hidden then, as in JS
	var r3Time: float = g.getRequest("r3").getTime()
	var r3End := r3Time - fmod(r3Time, 86400.0) + 86400 - float(Time.get_time_zone_from_system()["bias"]) * 60
	_check("r3 mine: 2/3, time left shown (until the JS end of day)", r3 and r3._txtProgress.text == "2/3"
		and r3._txtRemainTime.visible == (r3End > TimeUtil.now()))
	_check("r4 expired: stamp, no help", r4 and r4._imgExpired.visible and not r4._btnHelp.visible)
	_check("quick help visible (r1)", popup._btnQuickHelp.visible and popup.getRequestCanHelpIds() == ["r1"])
	_check("request gift button enabled", not popup._btnRequestGift.disabled and popup._btnRequestGift.visible
		and not popup._btnClaimGift.visible)
	var inactive := popup.getMessageWidgets().filter(func(w): return w is GuildInactiveMemberPanel)[0] as GuildInactiveMemberPanel
	_check("inactive panel: 2 members of my guild", inactive._layoutUsers.get_child_count() == 2)
	var top := popup.getMessageWidgets().filter(func(w): return w is GuildTopMemberPanel)
	_check("top panels: 4 + 2 rows", top[0]._topMemberWidgets.size() + top[1]._topMemberWidgets.size() == 6)
	_check("chat bar hidden, request bar shown, chat button there", not popup._layoutChatBar.visible
		and popup._layoutRequest.visible and popup._layoutChat.visible and popup._btnChat.visible)
	var sl := popup.getScrollList()
	_check("list at the bottom", sl.has_overflow() and absf(sl._scroll_offset - sl._max_scroll) < 1)
	await _shot("guild_news_bottom")
	await _scrollTo(popup, popup.getMessageWidgets()[0])
	await _shot("guild_news_top")
	await _scrollTo(popup, _findWidget(popup, "c1"))
	await _shot("guild_news_chats")
	await _scrollTo(popup, _findWidget(popup, "r1"))
	await _shot("guild_news_requests")
	var dateW := popup.getMessageWidgets().filter(func(w): return w is GuildNewsDateWidget)[0] as Control
	await _scrollTo(popup, dateW)
	await _shot("guild_news_daily")
	await _scrollTo(popup, popup.getMessageWidgets().filter(func(w): return w is GuildRankChangeMessageWidget)[0])
	await _shot("guild_news_daily2")

	# ── packets through the handler ──
	var net := _net()
	var CMD := GuildConstants.CMD
	# CHATS (2 new chats) -> updateChats + updateMessages
	net.onServiceResponse(CMD.CHATS, _flat(CMD.CHATS, "GuildGetChatsResponse", {"guildID": GUILD_ID, "time": int(_now),
		"chats": [_chat("c6", 900003, "Ngư Dân Già", 900, T.CHAT_TEXT, "Gửi từ CHATS"),
			_chat("c7", 900002, "Cá Mập Con", 800, T.CHAT_EMO, "emo_12.png")]}))
	await _wait(0.2)
	_check("CHATS: +2 rows", popup.getMessageWidgets().size() == 25 and _findWidget(popup, "c7") is GuildChatEmoMessage)
	# NOTIFIES
	net.onServiceResponse(CMD.NOTIFIES, _flat(CMD.NOTIFIES, "GuildGetNotifiesResponse", {"guildID": GUILD_ID,
		"notifies": [{"notifyID": "n7", "userID": 900005, "userName": "Lưới Rách", "time": int(_now - 700), "type": T.JOIN}]}))
	await _wait(0.2)
	_check("NOTIFIES: +1 join", _findWidget(popup, "n7") is GuildNotifyMessage and popup.getMessageWidgets().size() == 26)
	# REQUESTS
	net.onServiceResponse(CMD.REQUESTS, _flat(CMD.REQUESTS, "GuildGetDailyRequestsResponse", {"guildID": GUILD_ID,
		"requests": [{"requestID": "r5", "userID": 900005, "userName": "Lưới Rách", "time": int(_now - 600), "type": T.REQUEST,
			"helpers": []}]}))
	await _wait(0.2)
	_check("REQUESTS: +1, 2 helpable", _findWidget(popup, "r5") is GuildRequestMessageOther
		and popup.getRequestCanHelpIds().size() == 2)
	# LEAGUE_RESULT_MESSAGES
	net.onServiceResponse(CMD.LEAGUE_RESULT_MESSAGES, _flat(CMD.LEAGUE_RESULT_MESSAGES, "GuildGetLeagueResultMessagesResponse",
		{"guildID": GUILD_ID, "messages": [{"messageID": "l4", "rankStatus": C.RANK_STATUS.UP, "tier": 5, "time": int(_now - 500),
			"type": T.LEAGUE_NOTIFY_RESULT}]}))
	await _wait(0.2)
	_check("LEAGUE_RESULT_MESSAGES: +1", _findWidget(popup, "l4") is GuildLeagueNotifyMilestone)
	# scroll up, then a CHAT: the arrow shows (not at the bottom)
	await _scrollTo(popup, popup.getMessageWidgets()[0])
	var before := popup.getMessageWidgets().size()
	net.onServiceResponse(CMD.CHAT, _flat(CMD.CHAT, "GuildChatResponse", {"chat": _chat("c8", 900002, "Cá Mập Con", 0, T.CHAT_TEXT, "Tin mới!")}))
	await _wait(0.2)
	_check("CHAT: appended at the end", popup.getMessageWidgets().size() == before + 1
		and popup.getMessageWidgets().back().getMessageID() == "c8")
	_check("CHAT while scrolled up: scroll-to-bottom arrow", popup._btnScrollToBottom.visible)
	await _shot("guild_news_arrow")
	popup._onBtnScrollToBottomClicked()
	await _wait(0.3)
	_check("arrow: back at the bottom", absf(sl._scroll_offset - sl._max_scroll) < 2 and not popup._btnScrollToBottom.visible)
	# UPDATE_CHAT (poll answer): appended, poll period back to the original; empty -> slower
	net.onServiceResponse(CMD.UPDATE_CHAT, _flat(CMD.UPDATE_CHAT, "GuildUpdateChatsResponse", {"guildID": GUILD_ID,
		"chats": [_chat("c9", 900003, "Ngư Dân Già", 0, T.CHAT_EMO, "emo_5.png")]}))
	await _wait(0.3)
	_check("UPDATE_CHAT: appended, follows the bottom", popup.getMessageWidgets().back().getMessageID() == "c9"
		and absf(sl._scroll_offset - sl._max_scroll) < 2)
	net.onServiceResponse(CMD.UPDATE_CHAT, _flat(CMD.UPDATE_CHAT, "GuildUpdateChatsResponse", {"guildID": GUILD_ID, "chats": []}))
	_check("UPDATE_CHAT empty: poll slower (10 s)", GuildManager.TIME_TO_UPDATE_CHAT == 10
		and GuildMessageMilestone.isScheduledOn(popup, "requestToUpdateChat"))
	await _shot("guild_news_after_packets")
	# HELP_DAILY_GIFT: I help r1 (1 -> 2 helpers, stays), someone completes r5? (r5: 0 -> 1)
	r1 = _findWidget(popup, "r1") as GuildRequestMessageOther
	r1._onBtnHelpClicked()
	_check("help pressed: button disabled", r1._btnHelp.disabled)
	net.onServiceResponse(CMD.HELP_DAILY_GIFT, _flat(CMD.HELP_DAILY_GIFT, "GuildHelpDailyResponse",
		{"result": C.HELP_RESULT.SUCCESS, "userID": ME, "requestId": "r1"}))
	await _wait(0.1)
	r1 = _findWidget(popup, "r1") as GuildRequestMessageOther
	_check("HELP success: r1 2/3, my avatar added", r1 and r1._txtProgress.text == "2/3" and r1._helperAvatars.size() == 2)
	# r3 (mine) completed by 900005: the row goes, the claim is asked (not connected: no answer)
	net.onServiceResponse(CMD.HELP_DAILY_GIFT, _flat(CMD.HELP_DAILY_GIFT, "GuildHelpDailyResponse",
		{"result": C.HELP_RESULT.SUCCESS, "userID": 900005, "requestId": "r3"}))
	await _wait(0.5)
	_check("HELP completes my request: row removed", _findWidget(popup, "r3") == null and g.getRequest("r3") == null)
	# ALREADY_DONE removes r4
	net.onServiceResponse(CMD.HELP_DAILY_GIFT, _flat(CMD.HELP_DAILY_GIFT, "GuildHelpDailyResponse",
		{"result": C.HELP_RESULT.ALREADY_DONE, "userID": ME, "requestId": "r4"}))
	await _wait(0.5)
	_check("HELP already done: r4 removed", _findWidget(popup, "r4") == null)
	# REQUEST_DAILY_GIFT (mine): row added, button -> countdown
	net.onServiceResponse(CMD.REQUEST_DAILY_GIFT, _flat(CMD.REQUEST_DAILY_GIFT, "GuildSendDailyResponse",
		{"requestId": "r6", "userID": ME, "userName": "Tôi Đây", "time": int(TimeUtil.now()), "type": T.REQUEST, "helpers": []}))
	await _wait(0.3)
	_check("REQUEST_DAILY_GIFT: my row, request button disabled with a countdown", _findWidget(popup, "r6") is GuildRequestMessageMine
		and popup._btnRequestGift.disabled and popup._txtRequestGift.text.contains(":") and not popup._imgReddot.visible)
	await _shot("guild_news_requested")
	# CLAIM_DAILY_GIFT: rewards fly from the claim button, the claim button goes
	gm.getGuildCommonInfo().setHasDailyRewardGift(true)
	popup.updateRequestGift()
	_check("claim button shown", popup._btnClaimGift.visible and not popup._btnRequestGift.visible)
	await _shot("guild_news_claim")
	net.onServiceResponse(CMD.CLAIM_DAILY_GIFT, _flat(CMD.CLAIM_DAILY_GIFT, "GuildClaimDailyResponse",
		{"rewards": [{"itemID": ItemConstants.ITEM_ID.GOLD, "itemAmount": 50000}, {"itemID": ItemConstants.ITEM_ID.GUILD_XP, "itemAmount": 20}]}))
	await _wait(0.3)
	_check("CLAIM: claim button hidden", not popup._btnClaimGift.visible)
	await _shot("guild_news_claimed")

	# ── chat bar: edit box, max length, send -> cooldown ──
	await _wait(1.5)
	popup._onBtnChatClicked()
	_check("chat button: chat bar shown, request bar hidden", popup._layoutChatBar.visible and not popup._layoutRequest.visible)
	var eb := popup.getChatEditBox()
	_check("edit box max length 49", eb.max_length == C.MAX_CHAT_LENGTH - 1)
	await _shot("guild_news_chatbar")
	eb.grab_focus()
	await _wait(0.1)
	_check("editing: hint hidden", not popup.getTxtTouchToChat().visible)
	eb.text = "xin chào làng"
	await _shot("guild_news_typing")
	eb.text_submitted.emit(eb.text)
	await _wait(0.1)
	_check("sent: chat cooldown (5 s), chat bar closed, chat button disabled", GuildManager.ENABLE_CHAT_TIME > TimeUtil.now() + 3
		and popup._txtCooldownChat.visible and popup._btnChat.disabled and not popup._layoutChatBar.visible)
	_check("editing ended: hint back, text cleared", popup.getTxtTouchToChat().visible and eb.text == "")
	await _shot("guild_news_cooldown")
	# ── emo panel ──
	GuildManager.ENABLE_CHAT_TIME = 0
	popup._endTimeCooldownChat = 0  # (skip the 5 s)
	popup.updateCooldownChat()
	_check("cooldown over: chat button enabled", not popup._btnChat.disabled and not popup._txtCooldownChat.visible)
	popup._onBtnChatClicked()
	popup._onBtnChatEmoClicked()
	await _wait(0.5)
	var emoPanel := popup.getPanelChatEmo()
	_check("emo panel: 16 emos", emoPanel != null and emoPanel.getEmoes().size() == 16)
	await _shot("guild_news_emo_panel")
	if emoPanel:
		var icon: GuildChatEmoIcon = emoPanel.getEmoes()[5]
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = icon._emo.size * 0.5
		icon._onEmoTouched(down)
		var up := down.duplicate() as InputEventMouseButton
		up.pressed = false
		icon._onEmoTouched(up)
		await _wait(0.5)
		_check("emo tapped: panel gone, cooldown started", popup.getPanelChatEmo() == null and popup._btnChat.disabled)

	# ── 120 messages: still one rebuild, capped by the data ──
	var many := []
	for i in 60:
		many.append(_chat("m%d" % i, 900002 if i % 2 else ME, "Cá Mập Con", 400 - i, T.CHAT_TEXT if i % 3 else T.CHAT_EMO,
			"emo_2.png" if i % 3 == 0 else "Tin số %d" % i))
	var t0 := Time.get_ticks_msec()
	net.onServiceResponse(CMD.CHATS, _flat(CMD.CHATS, "GuildGetChatsResponse", {"guildID": GUILD_ID, "chats": many}))
	var dt := Time.get_ticks_msec() - t0
	await _wait(0.3)
	_check("chats capped at MAX_CHAT_HISTORY (40)", g.getChats().size() == C.MAX_CHAT_HISTORY)
	_check("rebuild of %d rows (40 new) in %d ms" % [popup.getMessageWidgets().size(), dt], dt < 3000)
	t0 = Time.get_ticks_msec()
	popup.updateMessages()
	dt = Time.get_ticks_msec() - t0
	_check("rebuild with nothing new reuses the rows: %d ms" % dt, dt < 150)

	# ── close ──
	popup._onBtnCloseClicked()
	await _wait(0.2)
	_check("closed: unregistered", gm.getGuildNewsPopup() == null and not is_instance_valid(popup))
	_check("poll period reset", GuildManager.TIME_TO_UPDATE_CHAT == GuildManager.TIME_TO_UPDATE_CHAT_ORIGINAL)
	return _fail
