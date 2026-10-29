## NotificationLayer offline, every kind of card the JS NotificationLayer shows (src/game/system/ui/NotificationLayer.js),
## three at a time with a screenshot of each group (windowed run: compare with the JS): plain notify, join / leave room,
## friend gifts, thrown items, item collected, quest / achievement / guild quest completed (left icons), event action,
## personal record (+ 1st login), streak, map saga, one image, the bot message (plain / html).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_notification_types.gd [shot_dir]
extends Node

const A := QuestConstants.QUEST_ACTION
var _fail := 0
var _shots := ""
var nl: NotificationLayer
var mapSagaTitle = null  # the map saga card's message when its group is on screen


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


## the cards an action queued
func _added(action: Callable) -> Array:
	var q0 := nl._queue.size()
	action.call()
	return nl._queue.slice(q0)


## the left picture is shown and has a texture somewhere (the icon is not missing)
static func _hasPicture(n: Node) -> bool:
	if n == null or not is_instance_valid(n) or not (n is CanvasItem and (n as CanvasItem).visible):
		return false
	if (n is TextureRect and (n as TextureRect).texture) or (n is Sprite2D and (n as Sprite2D).texture):
		return true
	for c in n.get_children():
		if _hasPicture(c):
			return true
	return false


## the three cards of a group dropped in, settled; the screenshot; then all gone
func _group(name: String, actions: Array) -> Array:
	var cards := []
	for a in actions:
		cards.append_array(_added(a))
	for it in cards:
		it.setLifeTime(5)
	await _waitFor(func(): return nl._queue.is_empty() and cards.all(func(c): return c in nl.getShowingItems()), 6.0)
	await _wait(0.9)
	for c in cards:
		if c._leftSprite is MapSagaQuestMilestone:
			mapSagaTitle = {"visible": c._message.is_visible_in_tree(), "text": c.getMessage()}
			mapSagaTitle["centreY"] = c._message.position.y + c._message.size.y * 0.5
	await _shot("notify_" + name)
	await _waitFor(func(): return nl._queue.is_empty() and nl.getShowingItems().is_empty(), 12.0)
	return cards


func _iconCard(c: NotificationItem, what: String, fontSize: int = 0) -> void:
	_check(what + ": left icon shown", c.getType() == NotificationItem.TYPE_ONE_IMAGE and _hasPicture(c._leftSprite))
	_check(what + ": text right of the icon", c._message.position.x >= c._leftImage.position.x + c._leftImage.size.x)
	if fontSize > 0:
		_check(what + ": font %d" % fontSize, c.getMessageFontSize() == fontSize)


static func _achievement(id: int, type: int, param: int, req: float) -> AchievementData.Item:
	var it := AchievementData.Item.new()
	it.id = id
	it.achievementType = type
	it.param = param
	var m := AchievementData.Milestone.new()
	m.requiredAccumulate = req
	it.milestones.append(m)
	it.updateData(0, 1, req)
	return it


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

	# ── plain / join / leave
	var cards := await _group("plain_join_leave", [func(): nl.notify("Plain message: kết nối lại máy chủ"),
		func(): nl.notifyJoinRoom("Player With A Long Name", ""), func(): nl.notifyLeaveRoom("Bob", "")])
	if cards.size() == 3:
		_check("plain: message only, centred", cards[0].getType() == NotificationItem.TYPE_MESSAGE_ONLY \
			and cards[0]._message.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER)
		_check("join: avatar", cards[1]._leftSprite is Avatar and _hasPicture(cards[1]._leftSprite))
		_check("leave: avatar", cards[2]._leftSprite is Avatar)

	# ── friend gifts / thrown item
	cards = await _group("gift_throw", [func(): nl.notifyFriendSendMeGift("Ann", "", "Hoa hồng", 2),
		func(): nl.notifyFriendSendFriendGift("", "Ann", "Bob", "Hoa hồng", 1.0),
		func(): nl.notifyFriendThrowMeItem("Ann", "", "Cà chua")])
	if cards.size() == 3:
		_check("gift to me: avatar + amount", cards[0]._leftSprite is Avatar and not cards[0].getMessage().contains("@"))
		_check("gift player -> player: 1.0 -> 1", cards[1].getMessage().contains("1") and not cards[1].getMessage().contains("1.0"))

	# ── thrown to a friend / item collected / quest completed
	var quest := Quest.new()
	quest.setActionId(A.GUN_CATCH)
	quest.setItemId(100)
	quest.setTotalProcess(15)
	cards = await _group("throw_item_quest", [func(): nl.notifyFriendThrowFriendItem("", "Ann", "Bob", "Cà chua"),
		func(): nl.notifyItemCollected(ItemConstants.ITEM_ID.FREEZE, 3), func(): nl.notifyQuestComplete(quest)])
	if cards.size() == 3:
		_iconCard(cards[1], "item collected")
		_iconCard(cards[2], "quest completed", 23)

	# ── achievements (the bug: no icon): catch fish / gold won in a mini-game / reach level
	var achs := [_achievement(1, AchievementData.CATCH_FISH, RoomConstants.FishType.FISH_NEMO, 1000),
		_achievement(2, AchievementData.GOLD_WIN_MINIGAME, AchievementData.MINIGAME_BAU_CUA, 500000),
		_achievement(3, AchievementData.REACH_LEVEL, 0, 30)]
	for a in achs:
		_check("achievement %d icon frame %s" % [a.id, a.getIcon()], ResMgr.getFrame(a.getIcon()) != null)
	cards = await _group("achievements", achs.map(func(a): return func(): nl.notifyAchievementComplete(a)))
	_check("three achievement cards", cards.size() == 3)
	for i in cards.size():
		var c: NotificationItem = cards[i]
		_iconCard(c, "achievement %d" % (i + 1))
		var s := c._leftSprite as TextureRect
		var icon := s.get_node_or_null("icon") as TextureRect if s else null
		_check("achievement %d: quest_n_icon_base + its icon" % (i + 1), s != null and s.texture == ResMgr.getFrame("quest_n_icon_base.png") \
			and icon != null and icon.texture == ResMgr.getFrame(achs[i].getIcon()))
		_check("achievement %d text" % (i + 1), c.getMessage() == Localization.text("txt_room_notify_achievement_complete") \
			.replace("@achievement@", achs[i].getFinishedDescription()))

	# ── event action / personal record / guild quest
	var gq := GuildQuestItemData.create()
	gq.setType(GuildConstants.QUEST_TYPE.GUN_CATCH)
	gq.setTargetValue(50)
	gq.setCurrentProgress(50)
	cards = await _group("event_record_guild", [func(): EventActionUtils.notifyAccumulateComplete(1, 50, "TXT_EVENT24"),
		func(): nl.notifyPersonalRecordComplete(1, 2), func(): GuildManager.getInstance().notifyQuestCompleted(gq)])
	if cards.size() == 3:
		_iconCard(cards[0], "event action", 19)
		_check("event action: rich text", cards[0]._messageRichText != null)
		_iconCard(cards[1], "personal record", 22)
		_check("personal record: medal 0.65", cards[1]._leftSprite is PersonalRecordIcon \
			and is_equal_approx(cards[1]._leftSprite.scale.x, 0.65))
		_iconCard(cards[2], "guild quest")
		_check("guild quest: GuildQuestTypeIcon", cards[2]._leftSprite is GuildQuestTypeIcon)

	# ── streak / personal record 1st login / map saga
	var sq := StreakData.QuestInfo.new()
	sq.setQuestAction(A.FISH_CATCH)
	sq.setTargetValue(15)
	var pm := PersonalRecordData.Milestone.new()
	pm.setID(1)
	pm.setLevel(2)
	pm.setMaxLevel(5)
	pm.setCurrentAccumulate(30)
	pm.setNextAccumulate(50)
	var ms := MapSagaModule.getInstance()
	ms.reset()
	var cond := MapSagaCondition.new()
	cond.setCondition(MapSagaConstants.CONDITION.CATCH_DRAGON)
	cond.setCurrentValue(2)
	cond.setUnlockValue(5)
	cond.setUnlockCurrency(MapSagaCondition.UnlockCurrency.new())
	cards = await _group("streak_mapsaga_image", [func(): nl.notifyStreakComplete(sq, 12),
		func(): nl.notifyMapSagaProgress(RoomConstants.ROOM_TYPE.DRAGON_PALACE, cond),
		func(): nl.notifyWithOneImage("One image card", "quest_n_icon_base.png", "")])
	if cards.size() == 3:
		_check("streak: widget, no card bg", cards[0].getType() == NotificationItem.TYPE_WIDGET and not cards[0]._imgBg.visible)
		_check("map saga: milestone row in the middle", cards[1]._leftSprite is MapSagaQuestMilestone)
		_check("map saga: yellow title at the top left", mapSagaTitle != null and mapSagaTitle["visible"] \
			and mapSagaTitle["text"] == Localization.text("map_saga") + ": " + MapSagaUtils.getMapName(RoomConstants.ROOM_TYPE.DRAGON_PALACE))
		_check("map saga: title centre at 85 % of the card (y up), the reused card too", mapSagaTitle != null 			and absf(mapSagaTitle["centreY"] - cards[1].size.y * 0.15) < 1.0)
		_check("one image: left image", cards[2]._leftImage.visible and cards[2]._leftImage.texture != null)
	# the 1st login record card is taller (445 x 189): alone
	cards = await _group("record_1st_login", [func(): nl.notifyPersonalRecord1stLogin(pm)])
	if cards.size() == 1:
		_check("record 1st login: 445 x 189 widget", cards[0].size == NotificationItem.PERSONAL_RECORD_SIZE \
			and cards[0].get_node_or_null("widget") is PersonalRecordMilestone)
	ms.reset()

	# ── bot (plain, then html)
	nl.notifyBot("Bot message in the middle")
	await _wait(0.5)
	_check("bot shown", nl.getBotItem().visible and nl.getBotItem().modulate.a > 0.5)
	await _shot("notify_bot")
	await _wait(1.2)
	nl.notifyBotWithHtmlText("Còn <font color=#FCCE00>3</font> lượt")
	await _wait(0.5)
	_check("bot html", nl.getBotItem().getMessageHtmlText().visible)
	await _shot("notify_bot_html")
	return _fail
