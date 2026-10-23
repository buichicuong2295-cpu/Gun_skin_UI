## The room's guild, tutorial and battery saver parts offline:
## - guild: a seat takes its guild from GuildManager (cache on join, EVENT_USERS_INFO_UPDATE after), the interact
##   profile tab shows it (badge / medal / name / join), a league fish wears the league token mark, league score
##   (EVENT_LEAGUE_SCORE_EARNED) is collected + flies to my avatar, a guild buff without a guild asks to quick join;
## - tutorial: setDistractionVisible, guiSkillItemList.startTutorial, Fish.chat, RoomModule.sendNewbieBuffRequest /
##   checkFishAlive, BotFreemodeManager.checkAddBotForTut, the FINISHED_HAND_TIPS / UPDATE_HAND_TIPS /
##   TUT_VERSION_2_CAN_CHANGE_GUN events;
## - battery saver: FPS.FREE_MODE_FPS 30 caps Engine.max_fps in the room, restored when it goes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_guild_tutorial.gd [shot_dir]
extends Node

const T := RoomConstants.FishType
const ID := ItemConstants.ITEM_ID

var _fail := 0
var _shots := ""
var _horde := 9000
var _events: Array = []  # [event name, data]


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				return id
	return 107


func _fishData(fishId: int, orbitId: int, along: float) -> Dictionary:
	_horde += 1
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var now: float = RoomScene.instance.fishManager.currentTime if RoomScene.instance else 0.0
	return {"hordeId": _horde, "fishId": fishId, "orbitId": orbitId, "appearSecond": now - n / FishMover.LOOP_PER_SECOND * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}


## a stand-in tutorial layer: records the RoomScene.onFishAppear calls
class FakeTutLayer extends Node:
	var appeared: Array = []
	func onFishAppear(_t: int) -> void: pass
	func fishAppear(fish) -> void: appeared.append(fish)
	func onFishCaught(_t: int) -> void: pass
	func onPlayerFire() -> void: pass


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	for e in ["FINISHED_HAND_TIPS", "UPDATE_HAND_TIPS"]:
		var ev: String = e
		EventBus.addListenerToNode(self, ev, func(d): _events.append([ev, d]))
	var td := TutorialData.getInstance()
	td.clearLogin()
	var gm := GuildManager.getInstance()
	var savedFps := FPS.FREE_MODE_FPS
	var engineFps := Engine.max_fps

	# ── battery saver: 30 fps in the room
	FPS.setFreemodeFPS(30)
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 500000, "avatar": "", "level": 12}
	gm.addUserFreemodeInfo(3, 501, 4, "Late Joiners", 2)  # known before user 3 sits down
	var room := RoomScene.new()
	get_tree().root.add_child.call_deferred(room)
	await get_tree().process_frame
	get_tree().current_scene = room  # popups go on the room
	_check("battery saver: Engine.max_fps 30 in the room", Engine.max_fps == 30)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 500000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	room.myGun.isMine = true
	await get_tree().create_timer(0.5).timeout
	var bob := room.getUserById(2)

	# ── guild: EVENT_USERS_INFO_UPDATE -> chair.updateGuildInfo
	_check("no guild before the answer", not bob.hasGuild())
	EventBus.dispatchCustomEvent(GuildConstants.EVENT_USERS_INFO_UPDATE,
		{2: {"guildId": 77, "guildName": "Lang Chai Vui", "guildMedal": 5, "guildAvatar": 3}, 99: {"guildId": 1}})
	_check("bob's seat keeps his guild", bob.hasGuild() and bob.userInfo["guildId"] == 77
		and bob.userInfo["guildName"] == "Lang Chai Vui" and bob.userInfo["guildBadge"] == 3 and bob.userInfo["guildMedal"] == 5)
	_check("my seat untouched", not room.myGun.hasGuild())
	# a user joining takes the guild GuildManager already knows (_getAndUpdateInfoGuild)
	var jz := RoomPackets.CmdReceiveIngameJoinZone.new()
	jz.result = RoomModule.RETURN_CODE_SUCCESS
	jz.newUser = {"userId": 3, "seat": RoomUtil.CHAIR.TOP_LEFT, "gold": 7000, "gunPower": 1, "level": 5}
	room.onJoinZone(jz)
	var carol := room.getUserById(3)
	_check("joining seat: guild from the cache", carol != null and carol.hasGuild() and carol.userInfo["guildName"] == "Late Joiners"
		and carol.userInfo["guildBadge"] == 4)
	# the interact popup's profile tab shows it (I have no guild: join)
	gm.setIsAvailable(true)
	RoomModule.getInstance().onPlayerProfileResponse({"userId": 2, "permanentSkins": [], "rankingMedal": {}})
	bob.onBtnAvatarTouched()
	await get_tree().create_timer(0.6).timeout
	var pop = RoomModule.getInstance().guiUseItem
	var tab: InteractProfileTab = pop.getProfileTab() if pop else null
	_check("profile tab: bob's guild", tab != null and tab.getGuildId() == 77 and (tab.ui("_txtGuild") as Label).text == "Lang Chai Vui")
	_check("profile tab: badge 3 + medal 5", tab != null and (tab.ui("_imgGuildBadge") as TextureRect).texture == ResMgr.getTexture("guild_badge_3.png")
		and (tab.ui("_imgGuildRank") as TextureRect).texture == ResMgr.getTexture("guild_medal_5.png"))
	_check("profile tab: join shown (I have no guild), not grey", tab != null and (tab.ui("_btnJoinGuild") as Control).visible
		and not (tab.ui("_btnInviteGuild") as Control).visible and (tab.ui("_imgGuildBadge") as CanvasItem).material == null)
	await _shot("room_guild_profile")
	if pop:
		pop.queue_free()
		RoomModule.getInstance().guiUseItem = null
	await get_tree().create_timer(0.4).timeout

	# ── guild league: the mark on league fish, tokens collected
	var league := GuildLeagueInfo.create()
	league.setFishIds([T.FISH_CAXANH])
	gm.setMyGuildLeagueInfo(league)
	var orbitId := _orbitAcrossTable()
	room.addFishToWave(_fishData(T.FISH_CAXANH, orbitId, 0.5))
	room.addFishToWave(_fishData(T.FISH_NEMO, orbitId, 0.45))
	await get_tree().process_frame
	var leagueFish: Fish = room.fishManager.getAliveFish(T.FISH_CAXANH)
	var nemo: Fish = room.fishManager.getAliveFish(T.FISH_NEMO)
	_check("league fish wears the token mark", leagueFish != null and leagueFish.getWantedMark() != null
		and (leagueFish.getWantedMark().get_child(0) as Sprite2D).texture == ResMgr.getFrame("icon_guild_league_score.png"))
	_check("other fish: no mark", nemo != null and nemo.getWantedMark() == null)
	GuildManager.POS_SPAWN_TOKEN_LEAGUE = []
	room._checkCollectGuildLeagueToken(T.FISH_CAXANH, Vector2(100, 200))
	room._checkCollectGuildLeagueToken(T.FISH_NEMO, Vector2(1, 1))
	_check("league fish caught: its place kept", GuildManager.POS_SPAWN_TOKEN_LEAGUE == [Vector2(100, 200)])
	FreemodeData.getInstance().resetSessionData()
	EventBus.dispatchCustomEvent(GuildConstants.EVENT_LEAGUE_SCORE_EARNED, 7.0)
	var collected = FreemodeData.getInstance().getCollectedItem(ID.GUILD_LEAGUE_SCORE)
	_check("league score collected (FreemodeData)", collected != null and is_equal_approx(float(collected["amount"]), 7.0))
	await get_tree().create_timer(0.3).timeout
	var leagueTex := ResMgr.getFrame("icon_guild_league_score.png")
	var nTokens := 0
	for c in room.get_children():
		if c is Sprite2D and (c as Sprite2D).texture == leagueTex:
			nTokens += 1
	_check("league tokens fly to my avatar (7 icons)", nTokens == 7)
	await _shot("room_guild_league_tokens")

	# ── a guild buff without a guild: quick join first
	var w := ItemBuffWidget.create()
	room.add_child(w)
	w.setData(ID.BUFF_GUILD_SCORE, 3)
	w.useItem(false)
	var ask := room.get_node_or_null("txt_guild_quick_join_to_use_buff") as PopupInformWithEmo
	_check("guild buff without a guild: quick join popup", ask != null and ask.labelOk.text == Localization.text("txt_guild_quick_join"))
	if ask:
		ask.queue_free()
	w.queue_free()
	gm.setIsAvailable(false)

	# ── tutorial APIs (version 2 running)
	td._versionTut = TutorialData.VERSION_2
	td._isTutorial = true
	td._isFinished = false
	_check("in the tutorial", td.inTutorialV2())
	room.setDistractionVisible(false)
	_check("setDistractionVisible(false): bar / quit / chat / collector hidden", not room.guiSkillItemList.visible
		and not room.btnQuit.visible and not room.btnChat.visible and not room._itemCollecter.visible)
	_check("seats untouchable", room.listPlayers.all(func(p): return not p.isTouchEnabled()))
	room.UpdateChangGun(false)
	_check("gun list closing keeps the buttons hidden (_lockDistraction)", not room.btnQuit.visible)
	EventBus.dispatchCustomEvent(CustomEvent.TUT_VERSION_2_CAN_CHANGE_GUN)
	_check("TUT_VERSION_2_CAN_CHANGE_GUN: my avatar touchable, bob's not", room.myGun.isTouchEnabled() and not bob.isTouchEnabled())
	# guiSkillItemList.startTutorial: no panel / tab / quick buy, no empty shortcuts
	var bar := room.guiSkillItemList
	_events.clear()
	bar.initItemSkillListInRoom([ItemData.create(ID.SPEED_UP, 2), ItemData.create(ID.TRACKER, 0)])
	_check("tutorial items: the empty shortcuts left out", bar.getSkillById(ID.SPEED_UP) != null and bar.getSkillById(ID.TRACKER) == null
		and bar.getSkillById(ID.FREEZE) == null)
	_check("UPDATE_HAND_TIPS for each laid out item", _events.any(func(e): return e[0] == "UPDATE_HAND_TIPS" and e[1] == bar.getSkillById(ID.SPEED_UP)))
	bar.btnQuickBuy.visible = true
	bar.startTutorial()
	_check("startTutorial: no quick buy / show-hide tab / panel", not bar.btnQuickBuy.visible and not bar.showAndHide.visible
		and is_zero_approx(bar.imageBg.self_modulate.a))
	_events.clear()
	var su := bar.getSkillById(ID.SPEED_UP)
	bar._removeSkillWidget(su)
	_check("FINISHED_HAND_TIPS for the removed item and the bar", _events.any(func(e): return e[0] == "FINISHED_HAND_TIPS" and e[1] == su)
		and _events.any(func(e): return e[0] == "FINISHED_HAND_TIPS" and e[1] == bar))
	_events.clear()
	room.myGun.onBtnAvatarTouched()
	_check("my avatar tapped: FINISHED_HAND_TIPS(avatar)", _events.any(func(e): return e[0] == "FINISHED_HAND_TIPS" and e[1] == room.myGun.avatar))
	room.myGun.setShowSelectGun(false)
	# a gun change in the tutorial highlights my avatar
	room.myGun.changeGun(2)
	_check("highlightChangeGun in the tutorial", room.myGun.get_node_or_null("highlightIn") != null)
	await get_tree().create_timer(0.5).timeout
	# Fish.chat: the room's call-out at the fish
	leagueFish.chat(Localization.text("TXT_CATCH_ME_TUT"), 10)
	await get_tree().create_timer(0.3).timeout
	_check("fish.chat: the hint shows at the fish", room._hint != null and room._hint.visible and room._hintFish == leagueFish
		and room._hint.global_position.distance_to(leagueFish.global_position) < 10.0)  # it follows a frame behind
	await _shot("room_fish_chat")
	# checkFishAlive: the fish already swimming -> onFishAppear (the layer's fishAppear)
	var fake := FakeTutLayer.new()
	add_child(fake)
	TutorialManager.getInstance().setLayerTut(fake)
	RoomModule.getInstance().checkFishAlive(T.FISH_CAXANH)
	RoomModule.getInstance().checkFishAlive(T.FISH_RUA)  # none swimming
	_check("checkFishAlive -> onFishAppear of the swimming fish only", fake.appeared == [leagueFish])
	TutorialManager.getInstance().setLayerTut(null)
	fake.queue_free()
	# sendNewbieBuffRequest: INGAME_BUFF_NEWBIE with the fish type
	var nb := RoomPackets.NewbieBuffRequest.new()
	nb.fishType = T.FISH_TIENCAVANG
	nb.putData()
	var data := nb.getData()
	_check("NewbieBuffRequest: INGAME_BUFF_NEWBIE + int fish type", nb.getId() == PacketId.INGAME_BUFF_NEWBIE
		and data.size() >= 4 and data.slice(data.size() - 4).decode_s32(0) == _beInt(T.FISH_TIENCAVANG))
	RoomModule.getInstance().sendNewbieBuffRequest(T.FISH_TIENCAVANG)  # offline: no crash
	_check("RoomModule.sendNewbieBuffRequest / checkFishAlive exist (the tutorial's has_method guards)",
		RoomModule.getInstance().has_method(&"sendNewbieBuffRequest") and RoomModule.getInstance().has_method(&"checkFishAlive")
		and leagueFish.has_method(&"chat") and room.has_method(&"setDistractionVisible"))
	# checkAddBotForTut: MAX_BOT_NUM bot requests 0.5 s then 1 s apart
	var bots := BotFreemodeManager.getInstance()
	bots.tutBotRequests = 0
	bots.checkAddBotForTut()
	await get_tree().create_timer(0.7).timeout
	_check("checkAddBotForTut: the first bot asked after 0.5 s", bots.tutBotRequests == 1)
	await get_tree().create_timer(1.0 * (BotConstants.MAX_BOT_NUM - 1) + 0.1).timeout
	_check("checkAddBotForTut: MAX_BOT_NUM asked", bots.tutBotRequests == BotConstants.MAX_BOT_NUM)
	room.setDistractionVisible(true)
	_check("setDistractionVisible(true): buttons + seats back", room.btnQuit.visible and room.btnChat.visible
		and room.guiSkillItemList.visible and bob.isTouchEnabled())
	td.clearLogin()
	bots.tutBotRequests = 0
	bots.checkAddBotForTut()
	await get_tree().create_timer(0.7).timeout
	_check("checkAddBotForTut: nothing outside the tutorial", bots.tutBotRequests == 0)

	# ── the room goes: the frame rate is back
	gm.setMyGuildLeagueInfo(null)
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("battery saver: Engine.max_fps restored on leaving", Engine.max_fps == engineFps)
	FPS.setFreemodeFPS(60)
	var room60 := RoomScene.new()
	add_child(room60)
	_check("60 fps setting: Engine.max_fps untouched", Engine.max_fps == engineFps)
	room60.queue_free()
	await get_tree().process_frame
	FPS.setFreemodeFPS(savedFps)
	return _fail


## the packets are big endian (putInt)
static func _beInt(v: int) -> int:
	var b := PackedByteArray([(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255])
	return b.decode_s32(0)
