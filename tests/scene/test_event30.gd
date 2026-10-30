## Event30 (cooking event) offline: protobuf INFO / ENTER / TURN / RANKING packets -> Event30Data, turn rewards,
## grand prize score wrap, lobby event menu entries, Event30Popup with the turn animation, reward layers
## (Event30RewardLayerSpecial, ClaimItemLayer, InboxRewardLayer) and item hints.
## Data mirrors Event30Manager.fakeData / genExchangeGifts / fakeTurn (JS dev helpers).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event30.gd [shot_dir]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID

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
	return Event30Manager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "event30." + type, msg))


static func _gift(id: int, amount: float) -> Dictionary:
	return {"itemId": id, "amount": amount}


## Event30Manager.genExchangeGifts(xValue)
static func _exchangeGifts(x: int) -> Array:
	return [
		{"id": 1, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_1, 3)], "rewards": [_gift(IID.GEM, 100 * x)]},
		{"id": 2, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_2, 3)], "rewards": [_gift(IID.GEM, 200 * x)]},
		{"id": 3, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_3, 3)], "rewards": [_gift(IID.GEM, 300 * x)]},
		{"id": 4, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_4, 3)], "rewards": [_gift(IID.GEM, 400 * x)]},
		{"id": 5, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_5, 1)], "rewards": [_gift(IID.MEDAL, 1000 * x)]},
		{"id": 6, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_5, 2)], "rewards": [_gift(IID.MEDAL, 10000 * x)]},
		{"id": 7, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_5, 3)], "rewards": [_gift(IID.MEDAL, 100000 * x)]},
		{"id": 8, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_6, 1)], "rewards": [_gift(IID.EVENT_30_SUB_TOKEN, 10 * x)]},
		{"id": 9, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_6, 3)], "rewards": [_gift(IID.GOLD, 10 * x)]},
		{"id": 10, "tokens": [_gift(IID.EVENT_30_PRIVATE_TOKEN_6, 3)], "rewards": [_gift(IID.EVENT_30_SUB_TOKEN, 10 * x)]},
	]


## EventGrandPrizeBehavior.updateProgress: _imgProgress.width = current / next * (_nodeGift1.x - _imgProgress.x)
## (Event30GrandPrize.getCurrentSize, the first gift node shown); the drawn fill (a 9-slice, caps 55 + 55) as wide
func _checkGrandPrizeFill(gp: Event30GrandPrize, current: float, next: float) -> void:
	var fill := gp._imgProgress as Control
	var want := current / next * (UIUtils.getCocosX(gp._nodeGift1) - UIUtils.getCocosX(fill))
	_check("grand prize fill %d/%d: %.1f px (JS %.1f), drawn %.1f" % [current, next, fill.size.x, want,
		fill.get_global_rect().size.x / fill.get_global_transform().get_scale().x],
		absf(fill.size.x - want) < 0.5 and absf(fill.get_global_rect().size.x / fill.get_global_transform().get_scale().x - want) < 0.5)


static func _content() -> Dictionary:
	var modes := []
	for i in range(1, 5):
		modes.append({"id": i, "cost": i * 5, "gifts": _exchangeGifts(i)})
	var milestones := []
	for i in 5:
		milestones.append({"id": i + 1, "accumulate": (i + 1) * 10, "rewards": [_gift(IID.GEM, (i + 1) * 100)]})
	return {"map": {"nRow": 3, "nColumn": 3}, "grandPrize": {"currentAccumulate": 3, "milestones": milestones},
		"modes": modes}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var mgr := Event30Manager.getInstance()
	var data := mgr.getData()
	var now := int(TimeUtil.now())
	# popups live on the running scene
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.EVENT_30_INFO, "ResponseInfo",
		{"endTime": now + 30000, "token": 11, "unitPrice": 1000.0, "isRanking": false, "hasRankingReward": false,
			"info": _content()}))
	_check("info: enabled / token / modes", data.isEnabled() and data.getToken() == 11 and data.getModes().size() == 4)
	_check("info: available", data.isAvailable())
	_check("info: grand prize sorted", data.getGrandPrize().getMilestones().size() == 5
		and data.getGrandPrize().getCurrentAccumulate() == 3)
	_check("reddot: token >= lowest mode cost", data.hasReddot())
	_check("exchange split normal / special", data.getNormalExchangeGifts(data.getMode(1)).size() == 4
		and data.getSpecialExchangeGifts(data.getMode(1)).size() == 6)

	# ── EventManager (lobby) ──
	var evs := EventManager.getInstance().getEvents()
	_check("lobby events: event30 listed", evs.size() == 1 and evs[0]["id"] == EventConstant.EVENT_ID.EVENT_30)
	var last = EventManager.getInstance().getLastEventInfo()
	# Array.reduce over one event never runs the callback: the red dot stays false (JS behaviour)
	_check("lobby EVENT_ALL info", last != null and last["id"] == EventConstant.EVENT_ID.EVENT_ALL and not last["reddot"])
	_check("token -> event data", EventManager.getInstance().getEventDataByTokenId(IID.EVENT_30_TOKEN) == data)

	# ── grand prize logic ──
	var gp := EventGrandPrizeData.clone(data.getGrandPrize())
	var earned := gp.earnScore(60)  # 3 + 60: 10..50 (5 gifts), wraps at 50 to 0, 10 again (6th), ends at 13
	_check("grand prize earnScore wraps", earned.size() == 6 and gp.getCurrentAccumulate() == 13)
	_check("clone leaves data", data.getGrandPrize().getCurrentAccumulate() == 3)
	_check("showing milestones", data.getGrandPrize().getShowingMilestones().size() == 3)

	# ── active list ──
	var al := EventActiveListNetworkHandler.getInstance()
	var payload := _proto(ProtoCmd.EVENT_ACTIVE_LIST_INFO, "event_active_list.ResponseActiveEventListInfo",
		{"activeEventIds": [1, 16, 30], "visibleEventIds": [1, 16, 30], "nextRefreshAt": now + 3600})
	_check("active list handled", al.onGameMessage(ProtoCmd.EVENT_ACTIVE_LIST_INFO, payload))
	_check("active list ids", al.getActiveEventIds() == [1, 16, 30])

	# ── lobby icons ──
	var menu := EventMenu.new()
	add_child(menu)
	menu.position = Vector2(560, 300)
	menu.setType(EventMenu.Type.Event)
	menu.loadEvents(EventManager.getInstance().getIcons(EventMenu.Type.Event), true)
	var allItem := menu.getItem(EventConstant.EVENT_ID.EVENT_ALL) as AllEventItem
	_check("event menu: all-events icon", allItem != null)
	_check("all-events submenu has Event30Icon", allItem and allItem.getItem(EventConstant.EVENT_ID.EVENT_30) is Event30Icon)
	_check("lobby getEventIcon(EVENT_30)", EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_30) is Event30Icon)
	await get_tree().create_timer(0.6).timeout
	await _shot("event30_lobby_menu")
	menu.queue_free()

	# ── ENTER -> popup ──
	_check("enter handled", _send(ProtoCmd.EVENT_30_ENTER, "ResponseEnter", {"token": 11, "currentModeId": 1, "info": _content()}))
	await get_tree().process_frame
	await get_tree().process_frame
	var popup := mgr.getPopup() as Event30Popup
	_check("popup shown", popup != null)
	if popup == null:
		return 1
	await get_tree().create_timer(0.5).timeout
	_check("map 3x3 cells", popup._map._cells.size() == 9)
	_check("milestones of mode 1", popup._milestoneContainer._milestones.size() == 10)
	_check("mode buttons", popup._nodeMode._btns.size() == 4 and popup._nodeMode.getCurrentModeId() == 1)
	_check("token text", (popup._txtTokenAmount as Label).text == "11")
	_checkGrandPrizeFill(popup._grandPrize, 3, 10)
	await _shot("event30_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event30")
		return _fail
	# the bug report (bugs/assets/loi_milestone_pho.png): 2640 / 3654, shell x880K, bag x2, gold x2,800,000,000
	var gpBug := EventGrandPrizeData.fromProtobuf({"currentAccumulate": 2640, "milestones": [
		{"id": 1, "accumulate": 1000, "rewards": [_gift(IID.MEDAL, 100000)]},
		{"id": 2, "accumulate": 2000, "rewards": [_gift(IID.MEDAL, 300000)]},
		{"id": 3, "accumulate": 3654, "rewards": [_gift(IID.MEDAL, 880000)]},
		{"id": 4, "accumulate": 6000, "rewards": [_gift(IID.GEM, 2)]},
		{"id": 5, "accumulate": 9000, "rewards": [_gift(IID.GOLD, 2800000000)]}]})
	popup._grandPrize.setInfo(gpBug)
	await get_tree().process_frame
	_checkGrandPrizeFill(popup._grandPrize, 2640, 3654)
	await _shot("event30_grand_prize_2640")
	# past the caps (55 + 55): sliced again
	gpBug.setCurrentAccumulate(3500)
	popup._grandPrize.updateProgress()
	await get_tree().process_frame
	_checkGrandPrizeFill(popup._grandPrize, 3500, 3654)
	await _shot("event30_grand_prize_3500")
	popup._grandPrize.setInfo(data.getGrandPrize())

	# ── ranking info ──
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	var users := []
	for i in 10:
		users.append({"userID": me if i == 2 else i + 100, "userName": "Player %d" % i, "score": (10 - i) * 50,
			"lastUpdated": now - (10 - i) * 10000})
	_send(ProtoCmd.EVENT_30_RANKING_INFO, "ResponseRankingInfo", {"minUser": 3, "users": users,
		"rewards": [{"rankFrom": 1, "rankTo": 3, "rewards": [_gift(IID.GOLD, 30000000)]}]})
	_check("ranking sorted by score", data.getUsersRanking()[0].getUserScore() == 500)
	_check("ranking rewards by rank", data.getUsersRanking()[2].getRewards().size() == 1
		and data.getUsersRanking()[3].getRewards().is_empty())
	_check("my rank index", data.getMyRankIndex() == 3)

	# ── ranking / milestone / tutorial popups ──
	popup.showRankingPopup()
	await get_tree().create_timer(0.8).timeout
	var ranking := mgr.getRankingPopup() as Event30RankingPopup
	_check("ranking popup", ranking != null)
	if ranking:
		_check("ranking: top 3 + list of 7", ranking._userTop3.visible and ranking._list.get_item_count() == 7)
		_check("ranking: my row", ranking._myRank.visible and ranking._myRank.hasReward())
		await _shot("event30_ranking")
		ranking.hide_popup()
		await get_tree().create_timer(0.6).timeout
	popup.showMilestonesPopup()
	await get_tree().create_timer(1.0).timeout
	var msPopup := popup.getMilestonesPopup() as Event30MilestonePopup
	_check("milestone popup: 4 rows + final", msPopup != null and msPopup._milestones.size() == 4
		and msPopup._finalMilestone != null)
	await _shot("event30_milestones")
	if msPopup:
		msPopup._onBtnCloseClicked()
		await get_tree().create_timer(0.7).timeout
	popup._onBtnHelpClicked()
	await get_tree().create_timer(2.0).timeout
	var tut := popup.get_node_or_null("tutorialPopup") as Event30TutorialPopup
	_check("tutorial popup, steps shown", tut != null and tut.nodes[3].scale.x > 0.9)
	await _shot("event30_tutorial")
	if tut:
		tut._onBtnCloseClicked()
		await get_tree().create_timer(0.6).timeout

	# ── TURN (Event30Manager.fakeTurn) ──
	var exchanged := []
	for i in 10:
		exchanged.append({"exchangedGiftId": i + 1, "multiplier": (i % 3) + 1})
	var tokens := [IID.EVENT_30_PRIVATE_TOKEN_1, IID.EVENT_30_PRIVATE_TOKEN_2, IID.EVENT_30_PRIVATE_TOKEN_3,
		IID.EVENT_30_PRIVATE_TOKEN_4, IID.EVENT_30_PRIVATE_TOKEN_5, IID.EVENT_30_PRIVATE_TOKEN_6,
		IID.EVENT_30_PRIVATE_TOKEN_6, IID.EVENT_30_PRIVATE_TOKEN_6, IID.EVENT_30_PRIVATE_TOKEN_3]
	var rewards := Event30Utils.getTurnRewards(2, exchanged)
	_check("turn rewards merged per item", rewards.size() == 4)
	_check("sub token amount", Event30Utils.getSubTokenAmount(rewards) == 20 * 2 + 20 * 1)  # gift 8 x2, gift 10 x1
	_send(ProtoCmd.EVENT_30_TURN, "ResponseTurn", {"result": 1, "modeId": 2, "token": 7, "exchangedGifts": exchanged,
		"listTokens": [{"tokenIds": tokens}]})
	_check("turn: token updated", data.getToken() == 7)
	await get_tree().create_timer(2.5).timeout
	var opened := popup._map._cells.filter(func(c): return c._isOpened).size()
	_check("turn: 9 plates opened", opened == 9)
	var lit := popup._map._cells.filter(func(c): return c._isHighLight).size()
	_check("turn: 3 x token 6 + 1 x token 5 dishes highlighted", lit == 4)
	await _shot("event30_turn")
	await get_tree().create_timer(3.0).timeout
	var special := PopupManager.getParentForPopup().get_node_or_null("Event30RewardLayerSpecial") as Event30RewardLayerSpecial
	_check("special reward layer", special != null and special._items.size() == 4)
	_check("history entries", special != null and special._histories.size() == 10)
	await get_tree().create_timer(1.0).timeout
	await _shot("event30_reward_special")
	if special:
		special._onBtnClaimClicked()
		await get_tree().create_timer(2.5).timeout
		_check("special reward layer closed", not is_instance_valid(special) or special.is_queued_for_deletion())

	# ── generic reward layers ──
	var items := [RewardItemData.createWithData(IID.GOLD, 120000), RewardItemData.createWithData(IID.GEM, 50),
		RewardItemData.createWithData(IID.EVENT_30_TOKEN, 5)]
	var claim := RewardManager.showClaimItemLayer(items)
	await get_tree().create_timer(1.0).timeout
	_check("claim layer cells", claim != null and claim.getItems().size() == 3)
	await _shot("claim_item_layer")
	if claim:
		var cell: ItemCell = claim.getItems()[0]
		claim._hintDelegate.showItemHintAtNode(cell.getID(), 5, cell.getImgItem(), 50)
		await get_tree().create_timer(0.5).timeout
		_check("item hint shown", claim._hintDelegate.getHint().visible)
		await _shot("item_hint")
		claim._onBtnClaimClicked()
		await get_tree().create_timer(3.0).timeout
		_check("claim layer closed", not is_instance_valid(claim))
	var inbox := InboxRewardLayer.showLayer([{"id": IID.GOLD, "amount": 36000}, {"id": IID.GEM, "amount": 10}])
	await get_tree().create_timer(0.8).timeout
	_check("inbox reward layer (mail dict items)", inbox != null and inbox._items.size() == 2)
	await _shot("inbox_reward_layer")
	if inbox:
		inbox.queue_free()
	# the milestone reward layer: its own ribbon + "txt_congrat", "TXT_TITLE_REWARD" once under it (not the base
	# ChucMung.png ribbon with a second "TXT_TITLE_REWARD" on it)
	# (one is already open from the milestone claims above: that one, else a new one)
	var msLayer = PopupManager.getParentForPopup().get_node_or_null("Event30RewardLayer")
	if msLayer == null:
		msLayer = Event30RewardLayer.showLayer(items, popup)
	await get_tree().create_timer(1.0).timeout
	_check("milestone reward layer: congrat title, one 'you got'", msLayer != null
		and msLayer._txtTitle.text == Localization.text("txt_congrat")
		and msLayer._txtGot.text == Localization.text("TXT_TITLE_REWARD"))
	await _shot("event30_reward_milestone")
	if msLayer:
		msLayer.queue_free()

	popup.queue_free()
	await get_tree().process_frame
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
