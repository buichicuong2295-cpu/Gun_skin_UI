## NotificationLayer toasts from the modules, offline: QUEST_LIST (COMPLETED) -> notifyQuestComplete; streak quest
## done -> notifyStreakComplete (StreakNotifyItemWidget); Event23/24 action progress -> notifyEventActionAccumulateComplete;
## notifyBotWithHtmlText; Bầu Cua / Bingo / Lật Cá join / leave / gift packets -> notifyJoinRoom / notifyLeaveRoom /
## notifyFriendSendMeGift / notifyFriendSendFriendGift. Every NotifyUtil.call_layer method exists.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_notifications.gd [shot_dir]
extends Node

const S := QuestConstants.QUEST_STATUS
const A := QuestConstants.QUEST_ACTION
var _fail := 0
var _shots := ""
var nl: NotificationLayer


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## the cards an action queued (handlers are synchronous: nothing leaves the queue in between)
func _added(action: Callable) -> Array:
	var q0 := nl._queue.size()
	action.call()
	return nl._queue.slice(q0)


## every card gone (shown and back to the pool)
func _drain() -> void:
	await _waitFor(func(): return nl._queue.is_empty() and nl.getShowingItems().is_empty(), 15.0)


static func _msg(item: NotificationItem) -> String:
	return item.getMessage()


# ──────────────────────── packets ────────────────────────

func _packet(cmd: int, fn: Callable) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(cmd)
	b.put_8(0)
	fn.call(b)
	return b.data_array


func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	return _packet(cmd, func(b: StreamPeerBuffer):
		b.big_endian = false
		b.put_32(body.size())
		b.put_data(body))


func _str(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


## QUEST_LIST, quest: [id, status, action, item, total, current, [[itemId, amount]...]]
func _questList(status: int, quests: Array) -> PackedByteArray:
	return _packet(PacketId.QUEST_LIST, func(b: StreamPeerBuffer):
		b.put_8(status)
		b.put_16(quests.size())
		for q in quests:
			b.put_32(q[0]); b.put_8(q[1]); b.put_32(q[2]); b.put_32(q[3]); b.put_32(q[4]); b.put_32(q[5])
			b.put_8(q[6].size())
			for r in q[6]:
				b.put_32(r[0]); b.put_32(r[1])
		b.put_8(0)  # special ids
		b.put_32(20)  # ticket
		if status == QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL:
			b.put_32(0); b.put_32(10); b.put_32(20)
		b.put_8(0)  # gifts
		b.put_32(5); b.put_32(ItemConstants.ITEM_ID.GEM)
		b.put_8(1); b.put_8(3))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.3, 0.5)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	nl = NotificationLayer.getInstance()
	await get_tree().process_frame
	_check("not in a tutorial (the toasts skip it)", not TutorialData.getInstance().inTutorial())

	# ── every method the modules call through NotifyUtil.call_layer exists
	for m in [&"notify", &"notifyAchievementComplete", &"notifyPersonalRecordComplete", &"notifyPersonalRecord1stLogin",
			&"notifyStreakComplete", &"notifyQuestComplete", &"notifyEventActionAccumulateComplete", &"notifyBotWithHtmlText",
			&"notifyJoinRoom", &"notifyLeaveRoom", &"notifyFriendSendMeGift", &"notifyFriendSendFriendGift",
			&"notifyFriendThrowMeItem", &"notifyFriendThrowFriendItem", &"notifyItemCollected", &"notifyMapSagaProgress"]:
		_check("NotificationLayer.%s" % m, nl.has_method(m))

	await _testQuest()
	await _testStreak()
	await _testEventAction()
	_testBotHtml()
	await _drain()
	await _lookShot()
	await _drain()
	await _testBauCua()
	await _drain()
	await _testBingo()
	await _drain()
	await _testLatCa()
	return _fail


# ──────────────────────── quest ────────────────────────

func _testQuest() -> void:
	SystemModule.GAME_FUNCTION["QUEST_WEEKLY"] = true
	QuestModuleData.getInstance().reset()
	var FT := RoomConstants.FishType
	var GOLD := ItemConstants.ITEM_ID.GOLD
	var qm := QuestModule.getInstance()
	# a FULL list with a finished quest: no toast (only COMPLETED notifies)
	var full := [[1, S.PROCESSING, A.FREEMODE_PLAY, 0, 10, 3, [[GOLD, 5000]]],
		[2, S.FINISHED, A.FISH_CATCH, FT.GOLDFISH, 20, 20, [[GOLD, 10000]]],
		[4, S.PROCESSING, A.GUN_CATCH, 100, 15, 7, [[GOLD, 100]]]]
	var cards := _added(func(): qm.onGameMessage(PacketId.QUEST_LIST, _questList(QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL, full)))
	_check("quest FULL list: no toast", cards.is_empty())
	# COMPLETED: the finished ones toast (quest 4 done, quest 1 still going)
	var done := [[1, S.PROCESSING, A.FREEMODE_PLAY, 0, 10, 4, [[GOLD, 5000]]],
		[4, S.FINISHED, A.GUN_CATCH, 100, 15, 15, [[GOLD, 100]]]]
	cards = _added(func(): qm.onGameMessage(PacketId.QUEST_LIST, _questList(QuestConstants.QUEST_LIST_RESPONSE_TYPE.COMPLETED, done)))
	var quest := QuestModuleData.getInstance().getQuest(4)
	_check("quest COMPLETED: one toast", cards.size() == 1 and quest != null and quest.isFinished())
	if cards.size() == 1:
		var c: NotificationItem = cards[0]
		var expect := Localization.text("room_notify_quest_complete").replace("@quest@", quest.getDescription())
		print("  quest toast: ", _msg(c))
		_check("quest toast text", _msg(c) == expect and not _msg(c).contains("@quest@"))
		var sprite := c._leftSprite as TextureRect
		var icon := sprite.get_node_or_null("icon") as TextureRect if sprite else null
		_check("quest toast icon: quest_n_icon_base + the quest icon (gun -45)", sprite != null \
			and sprite.texture == ResMgr.getFrame("quest_n_icon_base.png") and icon != null \
			and icon.texture == ResMgr.getFrame(quest.getIcon()) and is_equal_approx(icon.rotation_degrees, -45.0))
		_check("quest toast font 23", c.getMessageFontSize() == 23)


# ──────────────────────── streak ────────────────────────

func _testStreak() -> void:
	var sm := StreakManager.getInstance()
	sm._checkedLost = true  # no lost-streak popup
	sm.onStreakInfoResponse({"currentStreak": 4, "claimedDay": 4, "topPercent": 8, "useDiamondCnt": 0, "milestones": [],
		"dailyQuest": {"questType": A.FISH_CATCH, "current": 10, "required": 15, "isClaimed": false,
			"reward": {"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 1000}, "currentWeekDay": 2, "weekDays": []}})
	var cards := _added(func(): sm.onStreakQuestUpdateResponse({"currentStreak": 5, "progress": 12, "topPercent": 8}))
	_check("streak progress (not done): no toast", cards.is_empty())
	cards = _added(func(): sm.onStreakQuestUpdateResponse({"currentStreak": 5, "progress": 15, "topPercent": 8}))
	_check("streak quest done: one toast", cards.size() == 1)
	if cards.size() == 1:
		var c: NotificationItem = cards[0]
		var w := c.get_node_or_null("widget") as StreakNotifyItemWidget
		_check("streak toast: StreakNotifyItemWidget, no card bg", w != null and c.getType() == NotificationItem.TYPE_WIDGET \
			and not c._imgBg.visible)
		if w:
			var desc := Localization.text("txt_streak_quest_%d" % A.FISH_CATCH).replace("{num}", "15")
			var txt := (w.ui("_txtComplete") as Label).text
			print("  streak toast: ", txt, " | streak ", (w.ui("_txtStreakValue") as Label).text)
			_check("streak toast text", txt == Localization.text("txt_streak_complete_notify").replace("{quest}", desc))
			_check("streak toast value", (w.ui("_txtStreakValue") as Label).text == "5")
			_check("streak toast text fits two lines at 22 (refit in the tree)",
				(w.ui("_txtComplete") as Label).label_settings.font_size == 22)
			_check("streak toast size 445 x 115, widget centred", c.size == Vector2(445, 115) and w.size == Vector2(445, 115) \
				and w.position == Vector2.ZERO)


# ──────────────────────── event action / bot html ────────────────────────

func _testEventAction() -> void:
	var cards := _added(func(): EventActionUtils.notifyAccumulateComplete(1, 50, "TXT_EVENT24"))
	_check("event action toast", cards.size() == 1)
	if cards.size() == 1:
		var c: NotificationItem = cards[0]
		_check("event action toast: rich text + action icon, font 19", c._messageRichText != null \
			and c._leftSprite is Sprite2D and c.getMessageFontSize() == 19 and _msg(c).contains(Localization.text("TXT_EVENT24")))


func _testBotHtml() -> void:
	nl.notifyBotWithHtmlText("Limit <font color=#FCCE00> 3</font> times")
	var bot := nl.getBotItem()
	var ht := bot.getMessageHtmlText()
	_check("bot html text", ht != null and ht.visible and not bot._message.visible)
	nl.notifyBot("plain again")
	_check("bot plain again hides the html", not ht.visible and bot._message.visible)


## quest complete / streak complete / leave room cards together (windowed run: compare with the JS)
func _lookShot() -> void:
	var quest := Quest.new()
	quest.setActionId(A.FISH_CATCH)
	quest.setItemId(RoomConstants.FishType.GOLDFISH)
	quest.setTotalProcess(20)
	nl.notifyQuestComplete(quest)
	var q := StreakData.QuestInfo.new()
	q.setQuestAction(A.FISH_CATCH)
	q.setTargetValue(15)
	nl.notifyStreakComplete(q, 12)
	nl.notifyLeaveRoom("A Player With A Long Name", "")
	for it in nl._queue:
		it.setLifeTime(6)  # all three still up for the shot
	_check("three cards on screen", await _waitFor(func(): return nl.getShowingItems().size() == 3, 4.0))
	await _wait(0.8)  # the last one settled
	var inside := true
	for it in nl.getShowingItems():
		if it.getType() == NotificationItem.TYPE_ONE_IMAGE and it._message.size.y > it.size.y + 1:
			inside = false  # a pooled card kept the last (rich text) message's height: text under the card
	_check("reused cards: message inside the card", inside)
	await _shot("notifications_quest_streak_leave")


# ──────────────────────── mini-games ────────────────────────

func _me(id: int) -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = id
	me["userName"] = "Me"
	me["gold"] = 800000.0
	me["ticket"] = 50
	me["level"] = 30
	me["exp"] = 10
	UserData.currentUserId = id
	LevelInfo.getInstance().setListLevelData([{"level": 30, "exp": 100.0}, {"level": 31, "exp": 200.0}])


func _avatarCard(c: NotificationItem, text: String) -> bool:
	return c.getType() == NotificationItem.TYPE_ONE_IMAGE and c._leftSprite is Avatar and _msg(c) == text


func _testBauCua() -> void:
	_me(41)
	LobbyModule.getInstance()._data["MINIGAME2_DAILY_GOLD_SEND"] = 5
	UserData.setBoolFromKey(BCModule.CACHED_KEY_BC_TUTORIAL + "41", true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BAUCUA, func(): return BCScene.new())
	var bc := BCModule.getInstance()
	var T: Dictionary = ProtoEnum.minigame02.Minigame02Type
	bc.onGameMessage(ProtoCmd.MINIGAME2_ENTER_NEW, _proto(ProtoCmd.MINIGAME2_ENTER_NEW, "minigame02.ResponseMinigame02Enter",
		{"type": T.GOLD, "currencyValue": 500000, "betChannels": [1000, 5000, 10000], "giftCnt": 1,
		"players": [{"userId": 77, "userName": "Bob", "avatar": "", "currency": 90000, "avatarCountry": 0, "exp": 0, "level": 5}]}))
	_check("BC scene opened", await _waitFor(func(): return is_instance_valid(BCScene.instance), 3.0))
	await _wait(0.5)
	var longName := "Annabelle Longname"
	var cards := _added(func(): bc.onGameMessage(PacketId.MINIGAME2_JOIN, _packet(PacketId.MINIGAME2_JOIN, func(b):
		b.put_32(88); _str(b, longName); _str(b, ""); b.put_32(0); b.put_double(30000); b.put_16(0); b.put_double(0); b.put_32(3))))
	var short := MeowUtils.sortenString(longName, 12)
	_check("BC join toast (name shortened, avatar)", cards.size() == 1 \
		and _avatarCard(cards[0], Localization.text("notice_user_join_room").replace("@name@", short)))
	if cards.size() == 1:
		print("  BC join: ", _msg(cards[0]))
	var gift := BCUtils.getGiftNameByMode(BCUtils.BC_MODE.GOLD)
	cards = _added(func(): bc.onGameMessage(PacketId.MINIGAME2_GIFT_GOLD, _packet(PacketId.MINIGAME2_GIFT_GOLD, func(b):
		b.put_8(1); b.put_32(88); b.put_double(29000); b.put_32(41); b.put_double(501000); b.put_32(1))))
	_check("BC gift to me toast", cards.size() == 1 and _avatarCard(cards[0], Localization.text("txt_friend_send_you_gift")
		.replace("@name@", short).replace("@num@", "1").replace("@gift@", gift)))
	cards = _added(func(): bc.onGameMessage(PacketId.MINIGAME2_GIFT_GOLD, _packet(PacketId.MINIGAME2_GIFT_GOLD, func(b):
		b.put_8(1); b.put_32(88); b.put_double(28000); b.put_32(77); b.put_double(91000); b.put_32(1))))
	_check("BC gift player -> player toast", cards.size() == 1 and _avatarCard(cards[0], Localization.text("txt_friend_send_friend_gift")
		.replace("@fromName@", short).replace("@toName@", "Bob").replace("@numGift@", "1").replace("@giftName@", gift)))
	cards = _added(func(): bc.onGameMessage(PacketId.MINIGAME2_LEAVE, _packet(PacketId.MINIGAME2_LEAVE, func(b):
		b.put_32(88); _str(b, ""); b.put_32(0); b.put_double(0); b.put_double(0))))
	_check("BC leave toast", cards.size() == 1 \
		and _avatarCard(cards[0], Localization.text("notice_user_leave_room").replace("@name@", short)))
	cards = _added(func(): bc.onGameMessage(PacketId.MINIGAME2_LEAVE, _packet(PacketId.MINIGAME2_LEAVE, func(b):
		b.put_32(12345); _str(b, ""); b.put_32(0); b.put_double(0); b.put_double(0))))
	_check("BC leave of an unknown player: no toast", cards.is_empty())
	await _wait(2.3)
	await _shot("notifications_baucua")


func _testBingo() -> void:
	_me(50)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BINGO, func(): return BingoScene.new())
	BingoData.getInstance().reset()
	var h := BingoNetworkHandler.getInstance()
	h.onGameMessage(PacketId.BINGO_ENTER, _packet(PacketId.BINGO_ENTER, func(b: StreamPeerBuffer):
		b.put_double(800000)
		b.put_8(1)
		b.put_32(77); _str(b, "Bob"); _str(b, ""); b.put_16(0); b.put_double(0); b.put_32(9); b.put_8(0)
		b.put_8(1); b.put_8(0)))
	_check("Bingo scene opened", await _waitFor(func(): return is_instance_valid(BingoScene.instance), 3.0))
	await _wait(0.5)
	var cards := _added(func(): h.onGameMessage(PacketId.BINGO_JOIN, _packet(PacketId.BINGO_JOIN, func(b):
		b.put_32(88); _str(b, "Ann"); _str(b, ""); b.put_double(30000); b.put_16(0); b.put_double(0); b.put_32(3); b.put_8(0))))
	_check("Bingo join toast", cards.size() == 1 \
		and _avatarCard(cards[0], Localization.text("notice_user_join_room").replace("@name@", "Ann")))
	# the JS passes BingoConstant.MODE (1) as the gift name
	cards = _added(func(): h.onGameMessage(PacketId.BINGO_GIFT, _packet(PacketId.BINGO_GIFT, func(b):
		b.put_8(1); b.put_32(88); b.put_double(29000); b.put_32(50); b.put_double(801000); b.put_double(1))))
	_check("Bingo gift to me toast (amount 1.0 -> \"1\")", cards.size() == 1 and _avatarCard(cards[0],
		Localization.text("txt_friend_send_you_gift").replace("@name@", "Ann").replace("@num@", "1").replace("@gift@", "1")))
	cards = _added(func(): h.onGameMessage(PacketId.BINGO_GIFT, _packet(PacketId.BINGO_GIFT, func(b):
		b.put_8(1); b.put_32(88); b.put_double(28000); b.put_32(77); b.put_double(1000); b.put_double(1))))
	_check("Bingo gift player -> player toast", cards.size() == 1 and _avatarCard(cards[0], Localization.text("txt_friend_send_friend_gift")
		.replace("@fromName@", "Ann").replace("@toName@", "Bob").replace("@numGift@", "1").replace("@giftName@", "1")))
	cards = _added(func(): h.onGameMessage(PacketId.BINGO_LEAVE, _packet(PacketId.BINGO_LEAVE, func(b):
		b.put_32(88); _str(b, ""); b.put_double(0); b.put_double(0))))
	_check("Bingo leave toast", cards.size() == 1 \
		and _avatarCard(cards[0], Localization.text("notice_user_leave_room").replace("@name@", "Ann")))


func _testLatCa() -> void:
	_me(50)
	UserData.setBoolFromKey(LatCaModule.CACHED_KEY_LATCA_TUTORIAL + "50", true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LATCA, func(): return LatCaScene.new())
	var lc := LatCaModule.getInstance()
	lc.onGameMessage(PacketId.MINIGAME3_ENTER, _packet(PacketId.MINIGAME3_ENTER, func(b: StreamPeerBuffer):
		b.put_double(800000)
		b.put_8(3); b.put_double(10000); b.put_double(50000); b.put_double(100000)
		b.put_32(0); b.put_32(0)
		b.put_8(1)
		b.put_32(77); _str(b, "Bob"); _str(b, ""); b.put_16(0); b.put_double(0); b.put_32(9); b.put_8(1)))
	_check("Lat Ca scene opened", await _waitFor(func(): return is_instance_valid(LatCaScene.instance), 3.0))
	await _wait(0.5)
	var cards := _added(func(): lc.onGameMessage(PacketId.MINIGAME3_JOIN, _packet(PacketId.MINIGAME3_JOIN, func(b):
		b.put_32(88); _str(b, "Ann"); _str(b, ""); b.put_double(90000); b.put_16(0); b.put_double(0); b.put_32(3))))
	_check("Lat Ca join toast", cards.size() == 1 \
		and _avatarCard(cards[0], Localization.text("notice_user_join_room").replace("@name@", "Ann")))
	var gift := DataLatCa.getGiftNameByMode(lc.getData().getMode())
	cards = _added(func(): lc.onGameMessage(PacketId.MINIGAME3_GIFT, _packet(PacketId.MINIGAME3_GIFT, func(b):
		b.put_8(1); b.put_32(88); b.put_double(89000); b.put_32(50); b.put_double(801000); b.put_double(1))))
	_check("Lat Ca gift to me toast", cards.size() == 1 and _avatarCard(cards[0], Localization.text("txt_friend_send_you_gift")
		.replace("@name@", "Ann").replace("@num@", "1").replace("@gift@", gift)))
	cards = _added(func(): lc.onGameMessage(PacketId.MINIGAME3_GIFT, _packet(PacketId.MINIGAME3_GIFT, func(b):
		b.put_8(1); b.put_32(88); b.put_double(88000); b.put_32(77); b.put_double(1000); b.put_double(1))))
	_check("Lat Ca gift player -> player toast", cards.size() == 1 and _avatarCard(cards[0], Localization.text("txt_friend_send_friend_gift")
		.replace("@fromName@", "Ann").replace("@toName@", "Bob").replace("@numGift@", "1").replace("@giftName@", gift)))
	# as the JS: the seat is reset before the look-up, so no leave toast in Lat Ca
	cards = _added(func(): lc.onGameMessage(PacketId.MINIGAME3_LEAVE, _packet(PacketId.MINIGAME3_LEAVE, func(b):
		b.put_32(88); _str(b, ""); b.put_double(0); b.put_double(0))))
	_check("Lat Ca leave: no toast (as the JS)", cards.is_empty())
