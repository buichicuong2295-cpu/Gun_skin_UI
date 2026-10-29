## The offer columns with the piggy bank (Event15) icon: the room's left feature column (GuiRoomLayoutFeature: the
## freemode offers head it, the piggy under them, its 120 x 140 content keeping the Cocos bottom-left layout) and the
## lobby's offer columns (MenuLayer LINEAR_VERTICAL: the ranking hub icon, piggy, main menu offers in column 1, the
## first pay icon in column 2), ranking icon shown / hidden, 0 / 1 / 2 offers, piggy full or not: nothing overlaps
## (labels and timers included).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_offer_columns.gd [shot_dir]
extends Node

const E15 = preload("res://tests/scene/test_event15.gd")
const OF = preload("res://tests/scene/test_offer_features.gd")
const TO = preload("res://tests/scene/test_offer.gd")
const RC = preload("res://tests/scene/test_ranking_common.gd")
const OFFERS := [["A", 2, "1", [[-2, 1, 369000.0]], 22000.0, 16, 5001], ["B", 2, "2", [[-2, 1, 100000.0]], 50000.0, 64, 5002]]

var _fail := 0
var _shots := ""
var _of = OF.new()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file + ".png"))


func _event15(full: bool) -> void:
	var now := int(TimeUtil.now())
	Event15Manager.getInstance().getNetwork().onGameMessage(PacketId.EVENT15_INFO,
		E15._packet(PacketId.EVENT15_INFO, func(b): E15._info(b, now, 1000 if full else 600, 2, [0, 0, 0, 0])))


func _offers(type: int, n: int) -> void:
	OfferData.getInstance().removeOffersByType(type)
	if n > 0:
		OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _of._packet(type, OFFERS.slice(0, n)))


## the piggy's drawn box (its button image, the FULL / % label above it, the time under it)
static func _piggyRect(icon: Event15Views.Icon) -> Rect2:
	var r: Rect2 = icon._imgPlay.get_global_rect()
	for n: Control in [icon._imgFrame, icon._txtTimeLeft]:
		if n.visible:
			r = r.merge(n.get_global_rect())
	return r.grow(-2)


## the ranking hub icon's drawn box (its button image, the time under it)
static func _rankingRect(icon: RankingCommonIcon) -> Rect2:
	var r: Rect2 = (icon.ui("_btnRanking") as Control).get_global_rect()
	var t := icon.ui("_labelTimeRemain") as Label
	if t.is_visible_in_tree() and t.text != "":
		r = r.merge(t.get_global_rect())
	return r.grow(-2)


## RANKING_INFO + the royal RANKING_DETAIL_INFO (test_ranking_common): the royal icon heads the column
static func _ranking() -> void:
	var T := ProtoEnum.ranking.RankingType
	var net := RankingCommonModule.getInstance().getNetwork()
	net.onGameMessage(ProtoCmd.RANKING_INFO, RC._proto(ProtoCmd.RANKING_INFO, "ranking.ResponseRankingInfo",
		{priorityType = T.Royal, types = [T.Royal]}))
	net.onGameMessage(ProtoCmd.RANKING_DETAIL_INFO, RC._proto(ProtoCmd.RANKING_DETAIL_INFO,
		"ranking.ResponseRankingDetailInfo", RC._detail(4)))


## an offer icon's box (zero-size node centred on its origin, SIZE scaled)
static func _iconRect(icon: Control) -> Rect2:
	var s: Vector2 = OfferIcon.SIZE * icon.get_global_transform().get_scale()
	return Rect2(icon.global_position - s * 0.5, s).grow(-2)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 990001, "gold": 123456, "avatar": "", "level": 120, "ticket": 0,
		"medal": 0}
	UserData.currentUserId = 990001
	for c in [[true, 2], [false, 2], [true, 1], [true, 0]]:
		await _testRoom(c[0], c[1])
	await _testLobby()
	OfferData.getInstance().clearOnLogin()
	return _fail


func _testRoom(full: bool, nOffer: int) -> void:
	var tag := "room piggy %s, %d offers: " % ["full" if full else "60%", nOffer]
	_event15(full)
	_offers(OfferConstant.TYPE.FREEMODE, nOffer)
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 990001, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	await get_tree().create_timer(1.0).timeout
	var piggy := room._iconEvent15 as Event15Views.Icon
	_check(tag + "piggy + offers in the column", piggy != null and piggy.visible and room._offerIconContainer.getNIcons() == nOffer)
	if piggy:
		# the layout at the bottom-left default rect of its 120 x 140 content (Cocos y up)
		_check(tag + "piggy layout at the content's bottom", is_equal_approx(piggy._iconView.position.y, 140 - 37.5))
		var pr := _piggyRect(piggy)
		var over := room._offerIconContainer.getIcons().filter(func(i): return _iconRect(i).intersects(pr))
		_check(tag + "the piggy overlaps no offer icon", over.is_empty())
		var icons: Array = room._offerIconContainer.getIcons()
		_check(tag + "the offers above the piggy", icons.all(func(i): return _iconRect(i).end.y <= pr.position.y))
		if room.iconQuest:
			_check(tag + "the quest icon under the piggy", room.iconQuest.get_global_rect().grow(-2).position.y >= pr.end.y)
	await _shot("offer_col_room_%s_%d" % ["full" if full else "60", nOffer])
	room.queue_free()
	await get_tree().process_frame


func _testLobby() -> void:
	_event15(true)
	_offers(OfferConstant.TYPE.MAIN_MENU, 2)
	_ranking()
	TO.new()._seedShop()
	for k in ["TIME", "CHANNEL_IDS", "CHANNEL", "DAY"]:
		UserData.setStringFromKey(OfferFistPayData.KEY + "_" + k + "_990001", "")
	if OfferFistPayData.peekInstance():
		OfferFistPayData.peekInstance().clearOnLogin()
	Net.setIsLoggedIn(true)  # getInstance initialises once logged in
	OfferFistPayData.getInstance()
	Net.setIsLoggedIn(false)
	LobbyModule.getInstance().getData()["timesEnterMenu"] = 1
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.5).timeout
	for p in get_tree().root.find_children("*", "PopupBehavior", true, false):
		p.queue_free()
	await get_tree().create_timer(0.6).timeout
	var lobbies := get_tree().root.find_children("*", "LobbyLayer", true, false)
	_check("lobby shown", lobbies.size() == 1)
	if lobbies.is_empty():
		return
	var lobby: LobbyLayer = lobbies[0]
	var firstPay := lobby.ui("_layoutOffer2").get_node_or_null("_iconOfferFirstPay") as Control
	if firstPay == null:
		for c in lobby.ui("_layoutOffer2").get_children():
			if c is OfferIcon:
				firstPay = c
	_check("lobby: the first pay icon", firstPay != null)
	# [piggy full, offers, ranking icon shown]
	for c in [[true, 2, true], [false, 2, true], [true, 1, true], [true, 0, true], [true, 2, false], [false, 1, false]]:
		await _checkLobbyColumn(lobby, firstPay, c[0], c[1], c[2])
	OfferFistPayData.getInstance().clearOnLogin()


func _checkLobbyColumn(lobby: LobbyLayer, firstPay: Control, full: bool, nOffer: int, ranking: bool) -> void:
	var tag := "lobby piggy %s, %d offers, ranking %s: " % ["full" if full else "60%", nOffer, "on" if ranking else "off"]
	_event15(full)
	_offers(OfferConstant.TYPE.MAIN_MENU, nOffer)
	if ranking:
		_ranking()
	else:
		RankingCommonModule.getInstance().clearLogin()
	lobby._refreshRankingCommonIcon()
	lobby._syncOfferData()  # (an OFFER_INFO response; removing the offers sends none)
	await get_tree().create_timer(0.3).timeout
	var piggy := lobby._iconFishyBank as Event15Views.Icon
	var icon := lobby._iconRankingCommon as RankingCommonIcon
	var offers: Array = lobby._offerIconContainer.getIcons()
	_check(tag + "piggy, offers, ranking icon", piggy != null and offers.size() == nOffer
		and (is_instance_valid(icon) and icon.visible) == ranking)
	if piggy == null:
		return
	var pr := _piggyRect(piggy)
	_check(tag + "piggy label: " + piggy._txtFull.text, piggy._txtFull.visible
		and (piggy._txtFull.text.ends_with("%") != full))
	var col1: Rect2 = (lobby.ui("_layoutOffer1") as Control).get_global_rect()
	_check(tag + "the piggy centred in column 1", absf(pr.get_center().x - col1.get_center().x) < 6)
	if ranking and is_instance_valid(icon):
		var rr := _rankingRect(icon)
		_check(tag + "the ranking time shown", (icon.ui("_labelTimeRemain") as Label).text != "")
		_check(tag + "the piggy (its label) under the ranking icon (its time) %s / %s" % [rr, pr], rr.end.y <= pr.position.y)
	else:
		_check(tag + "the piggy (its label) at the column top, inside it",
			pr.position.y >= col1.position.y and pr.position.y - col1.position.y < 40)
	if firstPay:
		_check(tag + "the piggy overlaps no offer / the first pay icon",
			(offers + [firstPay]).all(func(i): return not _iconRect(i).intersects(pr)))
	_check(tag + "the offers under the piggy", offers.all(func(i): return _iconRect(i).position.y >= pr.end.y))
	await _shot("offer_col_lobby_%s_%d_%s" % ["full" if full else "60", nOffer, "rank" if ranking else "norank"])
