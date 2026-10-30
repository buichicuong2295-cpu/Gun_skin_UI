## Event36 (diving event) offline: protobuf INFO / ENTER / SELECT / DIVE / SURFACE / tools / RANKING packets ->
## Event36Data, lobby icon, Event36Popup (tier track, current tier, tools, grand prize), the dive result popups
## (fail / success), out of token, milestone / tutorial / ranking popups, the ranking-common embedded view.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event36.gd [shot_dir]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID
const EID := EventConstant.EVENT_ID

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


## protobuf response packet: controller 1, cmd (short), error 0, int32 LE length, message bytes
static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return Event36Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event36." + type, msg))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


static func _gift(id: int, amount: float) -> Dictionary:
	return {"itemId": id, "amount": amount}


static func _tiers() -> Array:
	var tiers := []
	for i in 6:
		tiers.append({"tierIndex": i, "safePercent": 95 - i * 10, "pouchValueGoldOnReach": 20000 * (i + 1),
			"buoyPriceDiamond": 5 + i, "itemRewards": [_gift(IID.GEM, 10 * (i + 1))] if i == 5 else []})
	return tiers


static func _content(now: int, currentDive = null, tools = null) -> Dictionary:
	var milestones := []
	for i in 5:
		milestones.append({"index": i + 1, "requireTokenSpent": 50 * (i + 1), "rewards": [_gift(IID.GOLD, 100000 * (i + 1))],
			"convertByResource": i < 2, "isMonetization": i == 2})
	var c := {
		"endTime": now + 86400, "token": 120, "selectedResourceItemId": IID.GOLD, "selectedBetLevelId": 2,
		"betLevels": [
			{"id": 1, "tokenPerTurn": 0, "mineDetectorPrice": 0, "tiers": _tiers()},
			{"id": 2, "tokenPerTurn": 10, "mineDetectorPrice": 5, "tiers": _tiers()},
			{"id": 3, "tokenPerTurn": 50, "mineDetectorPrice": 20, "tiers": _tiers()},
		],
		"resourcePrices": [{"itemId": IID.GOLD, "price": 1}, {"itemId": IID.GEM, "price": 1000},
			{"itemId": IID.MEDAL, "price": 100}],
		"tools": tools if tools else {"mineDetectorRemaining": 3, "buoyRemaining": 2, "mineDetectorLimitPerTurn": 1,
			"buoyLimitPerTurn": 1, "mineDetectorFreeRemaining": 0},
		"milestoneTrack": {"currentTokenSpent": 30, "milestones": milestones},
		"freeDiveRemaining": 1,
	}
	if currentDive:
		c["currentDive"] = currentDive
	return c


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var mgr := Event36Manager.getInstance()
	var data := mgr.getData()
	var now := int(TimeUtil.now())
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 777
	me["gold"] = 12345678.0
	me["ticket"] = 500
	me["medal"] = 4321.0
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.EVENT_36_INFO, "ResponseInfo",
		{"info": _content(now), "unitPrice": 1000.0, "hasRankingReward": false, "isRanking": false}))
	_check("info: enabled / token / bet levels", data.isEnabled() and data.getToken() == 120 and data.getBetLevels().size() == 3)
	_check("info: available, unit price", data.isAvailable() and data.getUnitPrice() == 1000)
	_check("free bet level = id 1", data.getFreeDiveBetLevelInfo() != null and data.getFreeDiveBetLevelInfo().getID() == 1)
	_check("min token per turn 10", data.getMinTokenPerTurn() == 10)
	_check("reddot (free dive)", data.hasReddot())
	_check("tiers sorted, 6", data.getTiers().size() == 6 and data.getTiers()[5].getTierIndex() == 5)
	_check("grand prize 5 milestones at 30", data.getGrandPrize().getMilestones().size() == 5
		and data.getGrandPrize().getCurrentAccumulate() == 30)
	_check("pouch -> gem amount", is_equal_approx(data.getDisplayAmountByPouchGold(20000, IID.GEM), 20))
	_check("not diving", not data.isDiving())

	# ── selected resource converts the milestone gifts ──
	_send(ProtoCmd.EVENT_36_SELECT_RESOURCE, "ResponseSelectResource", {"resultCode": 1, "resourceItemId": IID.GEM})
	var m1: Event36MilestoneData = data.getGrandPrize().getMilestones()[0]
	_check("milestone gifts converted to gem", m1.getGifts()[0].getID() == IID.GEM and is_equal_approx(m1.getGifts()[0].getAmount(), 100))
	_check("milestone base gifts kept", m1.getBaseGifts()[0].getID() == IID.GOLD)
	_send(ProtoCmd.EVENT_36_SELECT_RESOURCE, "ResponseSelectResource", {"resultCode": 1, "resourceItemId": IID.GOLD})
	_check("back to gold", data.getSelectedResourceItemId() == IID.GOLD and m1.getGifts()[0].getID() == IID.GOLD)

	# ── lobby ──
	var evs := EventManager.getInstance().getEvents()
	_check("lobby events: event36 listed", evs.any(func(e): return e["id"] == EID.EVENT_36))
	_check("token -> event data", EventManager.getInstance().getEventDataByTokenId(IID.EVENT_36_TOKEN) == data)
	var menu := EventMenu.new()
	add_child(menu)
	menu.position = Vector2(560, 300)
	menu.setType(EventMenu.Type.Event)
	menu.loadEvents(EventManager.getInstance().getIcons(EventMenu.Type.Event), true)
	var allItem := menu.getItem(EID.EVENT_ALL) as AllEventItem
	_check("all-events submenu has Event36Icon", allItem != null and allItem.getItem(EID.EVENT_36) is Event36Icon)
	var icon := EventItem.create(EID.EVENT_36)
	_check("EventItem.create(EVENT_36) is Event36Icon", icon is Event36Icon)
	scene.add_child(icon)
	icon.position = Vector2(400, 300)
	icon.setTime(3600)
	await _wait(0.6)
	_check("icon reddot", icon.getReddot().visible)
	await _shot("event36_lobby_menu")
	menu.queue_free()
	icon.queue_free()

	# ── ENTER -> popup ──
	_check("enter handled", _send(ProtoCmd.EVENT_36_ENTER, "ResponseEnter", {"info": _content(now)}))
	await get_tree().process_frame
	var popup := mgr.getPopup() as Event36Popup
	_check("popup shown", popup != null)
	if popup == null:
		return 1
	await _wait(1.0)
	_check("bet buttons (paid levels)", popup._nodeMode._btns.size() == 2 and popup._nodeMode.getCurrentBetLevelId() == 2)
	_check("tier track: 5 normal chests + final", popup._tierMiletones._normalChests.size() == 5
		and popup._tierMiletones._finalChest.visible)
	_check("free dive box shown", popup._imgPlayBoxFree.visible and not popup._imgPlayBoxProcess.visible)
	_check("token text", popup._txtToken.text == "120")
	_check("tools: detector available", popup._detectorTool.getState() == Event36Tool.State.AVAILABLE)
	_check("reward box: 3 resources", popup._tierRewardBox._btns.size() == 3)
	_check("grand prize gifts", popup._grandPrize._nodeGift1.visible and popup._grandPrize._nodeGift1.get_child_count() == 1)
	await _shot("event36_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event36")
		return _fail

	# ── DIVE (paid, continue to tier 1) ──
	_send(ProtoCmd.EVENT_36_SELECT_BET_LEVEL, "ResponseSelectBetLevel", {"resultCode": 1, "betLevelId": 2})
	data.setPendingDiveBetLevelId(2)
	_send(ProtoCmd.EVENT_36_DIVE, "ResponseDive", {"resultCode": 1, "outcome": 1, "token": 110,
		"dive": {"currentTier": 1, "pouchValue": 40000}})
	_check("dive: diving tier 1", data.isDiving() and data.getCurrentDive().getCurrentTier() == 1)
	_check("dive: bet level kept on the dive", data.getCurrentDive().getBetLevelId() == 2)
	_check("dive: token 110 (silent)", data.getToken() == 110)
	_check("dive: serial 1", data.getLastDiveResponseSerial() == 1)
	_check("dive: ui blocked while animating", popup._isDiveUiBlocked)
	await _wait(1.2)
	await _shot("event36_dive_open")
	await _wait(4.0)
	_check("dive: unblocked after the animations", not popup._isDiveUiBlocked)
	_check("dive: process box", popup._imgPlayBoxProcess.visible)
	await _shot("event36_diving")

	# ── tools ──
	_send(ProtoCmd.EVENT_36_USE_MINE_DETECTOR, "ResponseUseMineDetector", {"resultCode": 1, "token": 105,
		"tools": {"mineDetectorRemaining": 2, "buoyRemaining": 2, "mineDetectorLimitPerTurn": 1, "buoyLimitPerTurn": 1,
			"revealedNextTier": 1}})
	_check("detector: used count 1, token 105", data.getCurrentDive().getMineDetectorUsedCountThisTurn() == 1
		and data.getToken() == 105)
	_check("detector: revealed serial", data.getLastMineDetectorResponseSerial() == 1)
	_check("detector: surface disabled on a safe tier", not popup._canSurfaceAfterMineDetector(data))
	_check("detector tool: used, waiting for the dive", popup._detectorTool.getState() == Event36Tool.State.USED_BEFORE_DIVE)
	await _wait(3.5)
	await _shot("event36_detector")
	var gem0 := float(me["ticket"])
	_send(ProtoCmd.EVENT_36_USE_BUOY, "ResponseUseBuoy", {"resultCode": 1,
		"tools": {"mineDetectorRemaining": 2, "buoyRemaining": 1, "mineDetectorLimitPerTurn": 1, "buoyLimitPerTurn": 1,
			"revealedNextTier": 1, "buoyArmed": true}})
	_check("buoy: diamond spent (tier 1 price 6)", float(me["ticket"]) == gem0 - 6)
	_check("buoy: armed", data.getTools().isBuoyArmed() and popup._isShipShieldArmed)
	await _wait(1.0)

	# ── DIVE: bomb with the buoy -> surfaced, no reward -> fail popup ──
	_send(ProtoCmd.EVENT_36_DIVE, "ResponseDive", {"resultCode": 1, "outcome": 3, "token": 105})
	_check("bust: dive cleared", not data.isDiving())
	_check("bust: tool states cleared", data.getTools().getRevealedNextTier() == 0 and not data.getTools().isBuoyArmed())
	await _wait(5.0)
	var parent := PopupManager.getParentForPopup()
	var fail := parent.get_node_or_null("Event36FailPopup") as Event36FailPopup
	_check("bust: fail popup", fail != null)
	await _shot("event36_fail")
	if fail:
		fail.hide_popup()
	await _wait(0.8)

	# ── free dive, then surface with rewards -> success popup ──
	data.setPendingDiveBetLevelId(1)
	_send(ProtoCmd.EVENT_36_DIVE, "ResponseDive", {"resultCode": 1, "outcome": 1, "token": 105,
		"dive": {"currentTier": 2, "pouchValue": 60000}})
	_check("free dive: bet level 1, free dives 0", data.getCurrentDive().getBetLevelId() == 1
		and data.getFreeDiveRemaining() == 0)
	await _wait(5.0)
	_check("free dive: detector locked", popup._detectorTool.getState() == Event36Tool.State.LOCKED)
	await _shot("event36_free_dive")
	var surfaced := [false]
	mgr.requestSurface(func(_r, _p): surfaced[0] = true)
	_send(ProtoCmd.EVENT_36_SURFACE, "ResponseSurface", {"resultCode": 1,
		"rewards": [_gift(IID.GOLD, 60000), _gift(IID.GEM, 10)]})
	_check("surface: dive cleared, callback", not data.isDiving() and surfaced[0])
	await _wait(1.0)
	var success := popup.get_node_or_null("Event36SuccessPopup") as Event36SuccessPopup
	_check("surface: success popup on the event popup", success != null and success._items.size() == 2)
	await _shot("event36_success")
	if success:
		success._onBtnClaimClicked()
	await _wait(2.5)

	# ── out of token ──
	_send(ProtoCmd.EVENT_36_DIVE, "ResponseDive", {"resultCode": 4, "outcome": 0, "token": 5})
	await _wait(0.5)
	var oot := parent.get_node_or_null("PopupEvent36OutOfToken")
	_check("out of token popup", oot != null)
	await _shot("event36_out_of_token")
	if oot:
		oot.queue_free()
	await _wait(0.3)

	# ── ranking ──
	var users := []
	for i in 10:
		users.append({"userID": 777 if i == 4 else 100 + i, "userName": "Diver %d" % i, "score": (10 - i) * 30,
			"lastUpdated": now - i})
	_send(ProtoCmd.EVENT_36_RANKING_INFO, "ResponseRankingInfo", {"minUser": 5, "users": users,
		"rewards": [{"rankFrom": 1, "rankTo": 5, "rewards": [_gift(IID.GOLD, 1000000), _gift(IID.GEM, 50)]}]})
	_check("ranking sorted", data.getUsersRanking()[0].getUserScore() == 300 and data.hasRanking())
	_check("my rank 5", data.getMyRankIndex() == 5)
	_check("rewards by rank", data.getUsersRanking()[4].getRewards().size() == 2 and data.getUsersRanking()[5].getRewards().is_empty())
	await _wait(0.3)
	_check("popup ranking button + my rank", popup._btnRanking.visible and popup._txtRankIndex.text == "5")
	popup.showRankingPopup()
	await _wait(1.0)
	var ranking := mgr.getRankingPopup() as Event36RankingPopup
	_check("ranking popup", ranking != null)
	if ranking:
		_check("ranking: top 3 + 7 rows", ranking._userTop3.visible and ranking._list.get_item_count() == 7)
		_check("ranking: my row with rewards", ranking._myRank.visible and ranking._myRank.hasReward())
		data.setHasRankingReward(true)
		ranking.updateStateBtnClaimGift()
		_check("ranking: claim button", ranking._btnClaimGift.visible)
		await _shot("event36_ranking")
		_send(ProtoCmd.EVENT_36_RANKING_CLAIM, "ResponseRankingClaim", {"result": 1, "rewards": [_gift(IID.GOLD, 1000000)]})
		_check("ranking claim: reward gone", not data.hasRankingReward() and not ranking._btnClaimGift.visible)
		await _wait(0.5)
		for c in get_tree().root.find_children("*", "ClaimItemLayer", true, false):
			c.queue_free()
		ranking.hide_popup()
		await _wait(0.6)

	# ── milestones / tutorial ──
	popup.showMilestonesPopup()
	await _wait(1.2)
	var ms := popup.getMilestonesPopup() as Event36MilestonePopup
	_check("milestone popup: 4 rows + final", ms != null and ms._milestones.size() == 4 and ms._finalMilestone.visible)
	await _shot("event36_milestones")
	if ms:
		# the token badge is mirrored (scale.x < 0): its number is turned back
		var badge: Control = ms._imgCurrentToken
		var txt: Control = ms._nodes.get("_txtCurrentToken")
		_check("milestone popup: token number not mirrored", badge.get_global_transform().get_scale().x
			* txt.get_global_transform().x.x / absf(badge.get_global_transform().x.x) > 0)
		# a real drag that starts on a row scrolls the list and does not count as a tap on the row's gift
		var row: Control = ms._milestones[1]._nodes.get("_imgMilestone")
		var from := row.get_global_transform_with_canvas() * (row.size * 0.5)
		var hints := [0]
		ms._hintDelegate = _HintCounter.new(hints)
		var off0: float = ms._scrollList._scroll_offset
		await _drag(from, from + Vector2(0, -120))
		await _wait(0.1)
		_check("milestone popup: drag on a row scrolls (%.0f -> %.0f)" % [off0, ms._scrollList._scroll_offset],
			absf(ms._scrollList._scroll_offset - off0) > 40)
		_check("milestone popup: the drag is no tap (%d hints)" % hints[0], hints[0] == 0)
		await _wait(1.5)
		from = row.get_global_transform_with_canvas() * (row.size * 0.5)
		await _tapAt(from)
		_check("milestone popup: a tap on a row still shows its gift", hints[0] == 1)
		ms._onBtnCloseClicked()
	await _wait(0.7)
	popup.showTutorialPopup()
	await _wait(1.6)
	var tut := popup.get_node_or_null(Event36Popup.TUTORIAL_POPUP_NAME) as Event36TutorialPopup
	_check("tutorial: 3 steps shown", tut != null and tut.nodes.size() == 3 and tut.nodes[2].scale.x > 0.9)
	await _shot("event36_tutorial")
	if tut:
		tut._onBtnCloseClicked()
	await _wait(0.6)

	# ── grand prize: spent tokens fill the bar (first paid dive) ──
	popup.earnGrandPrizeScore(25, Callable(), popup._imgFrameToken)
	await _wait(0.4)
	await _shot("event36_grand_prize_tokens")
	await _wait(3.0)
	for c in get_tree().root.find_children("*", "ClaimItemLayer", true, false):
		c.queue_free()

	# ── ranking-common: the hub's Event T1 view is the Event36 ranking ──
	var T := ProtoEnum.ranking.RankingType
	RankingCommonCheat.eventT1EventId = 36
	RankingCommonCheat.setEnabled(true, T.EventT1)
	var rc := RankingCommonModule.getInstance()
	_check("ranking-common: event T1 = 36", rc.getCurrentEventT1RankingEventId() == 36)
	var view := rc.createRankingView(T.EventT1)
	_check("ranking-common: embeds Event36RankingPopup", view is Event36RankingPopup
		and (view as Event36RankingPopup)._rankingCommonEmbedded)
	if view:
		view.free()
	RankingCommonCheat.setEnabled(false)
	RankingCommonCheat.eventT1EventId = 0

	# ── ranking phase: icon ended, ranking popup opens itself ──
	popup._closeWithoutConfirm()
	await _wait(0.8)
	_check("popup closed", mgr.getPopup() == null)
	_send(ProtoCmd.EVENT_36_INFO, "ResponseInfo", {"info": _content(now - 90000), "unitPrice": 1000.0,
		"hasRankingReward": true, "isRanking": true})
	_check("ranking phase: still available, reddot = reward", data.isAvailable() and data.hasReddot())
	var icon2 := Event36Icon.new()
	scene.add_child(icon2)
	icon2.setTime(-1)
	_check("ranking phase: icon ended", icon2._timeText.text == Localization.text("TXT_ENDED"))
	icon2.queue_free()
	_send(ProtoCmd.EVENT_36_ENTER, "ResponseEnter", {"info": _content(now - 90000)})
	await _wait(1.2)
	var popup2 := mgr.getPopup() as Event36Popup
	_check("ranking phase: popup opens the ranking", popup2 != null and popup2.getRankingPopup() != null)
	await _shot("event36_ranking_phase")
	if popup2:
		popup2.queue_free()
	await _wait(0.3)

	mgr.clearLogin()
	_check("clearLogin", not data.isEnabled() and data.getBetLevels().is_empty())
	scene.queue_free()
	print("DONE fails=%d" % _fail)
	return _fail


## mouse drag through the viewport (positions in viewport space), a move every frame
func _drag(from: Vector2, to: Vector2) -> void:
	var vp := get_viewport()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	vp.push_input(press, true)
	for i in range(1, 11):
		await get_tree().process_frame
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, i / 10.0)
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(m, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.position = to
	vp.push_input(release, true)


func _tapAt(p: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = p
	get_viewport().push_input(press, true)
	await get_tree().process_frame
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	get_viewport().push_input(release, true)
	await get_tree().process_frame


## counts the gift hints a milestone popup shows
class _HintCounter extends ItemHintDelegate:
	var _count: Array

	func _init(count: Array) -> void:
		_count = count

	func showItemHintAtNode(_itemId: int, _autoHideSeconds: float, _node: CanvasItem, _offsetY: float = 0) -> void:
		_count[0] += 1

