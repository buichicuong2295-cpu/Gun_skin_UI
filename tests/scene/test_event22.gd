## Event22 (break the boxes) offline: binary INFO / ENTER / TURN / RANKING packets -> Event22Data, turn rewards,
## Event22Popup (map, milestones, modes, vertical grand prize), turn animation + special reward layer, quick-play bomb
## effect + claim layer, ranking slide, milestone popup, tutorial. Data mirrors Event22Module.fakeData.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event22.gd [shot_dir]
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


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _send(p: OutPacket) -> bool:
	var data := p.getData()
	return Event22NetworkHandler.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)


static func _gifts(p: OutPacket, list: Array) -> void:
	p.putByte(list.size())
	for g in list:
		p.putInt(g[0])
		p.putInt(g[1])


## Event22Module.genExchangeGifts(x)
static func _exchangeGifts(x: int) -> Array:
	return [
		[1, [[IID.EVENT_22_PRIVATE_TOKEN_1, 3]], [[IID.GEM, 100 * x]]],
		[2, [[IID.EVENT_22_PRIVATE_TOKEN_2, 3]], [[IID.GEM, 200 * x]]],
		[3, [[IID.EVENT_22_PRIVATE_TOKEN_3, 3]], [[IID.GEM, 300 * x]]],
		[4, [[IID.EVENT_22_PRIVATE_TOKEN_4, 3]], [[IID.GEM, 400 * x]]],
		[5, [[IID.EVENT_22_PRIVATE_TOKEN_5, 1]], [[IID.MEDAL, 1000 * x]]],
		[6, [[IID.EVENT_22_PRIVATE_TOKEN_5, 2]], [[IID.MEDAL, 10000 * x]]],
		[7, [[IID.EVENT_22_PRIVATE_TOKEN_5, 3]], [[IID.MEDAL, 100000 * x]]],
		[8, [[IID.EVENT_22_PRIVATE_TOKEN_6, 1]], [[IID.EVENT_22_SUB_TOKEN, 10 * x]]],
	]


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var data := Event22Data.getInstance()
	var module := Event22Module.getInstance()
	var now := int(TimeUtil.now())
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	var p := _packet(PacketId.EVENT22_INFO)
	p.putDouble(now + 30000).putDouble(1000).putInt(1).putInt(11).putBool(false).putBool(false).putInt(5)
	_check("info handled", _send(p))
	_check("info", data.isEnabled() and data.getToken() == 11 and data.getUnitPrice() == 1000 and data.getCost() == 5)
	_check("lobby lists event 22", EventManager.getInstance().getEvents().any(func(e): return e["id"] == EventConstant.EVENT_ID.EVENT_22))

	# ── ENTER ──
	p = _packet(PacketId.EVENT22_ENTER)
	p.putInt(11).putInt(1)
	p.putInt(3)  # grand prize accumulate
	p.putByte(5)
	for i in 5:
		p.putInt(i + 1).putInt((i + 1) * 10).putByte(1).putInt(IID.GEM).putLong((i + 1) * 100)
	p.putByte(3).putByte(3)  # map
	p.putByte(4)
	for m in range(1, 5):
		p.putInt(m).putInt(m * 5)
		var gifts := _exchangeGifts(m)
		p.putByte(gifts.size())
		for g in gifts:
			p.putInt(g[0])
			_gifts(p, g[1])
			_gifts(p, g[2])
	_check("enter handled", _send(p))
	await get_tree().create_timer(0.8).timeout
	var popup := module.getPopup() as Event22Popup
	_check("popup shown", popup != null)
	if popup == null:
		return 1
	_check("modes / map / milestones", data.getModes().size() == 4 and popup._map._cells.size() == 9
		and popup._milestoneContainer._milestones.size() == 8)
	_check("normal 4 / special 4", data.getNormalExchangeGifts(data.getMode(1)).size() == 4
		and data.getSpecialExchangeGifts(data.getMode(1)).size() == 4)
	await _shot("event22_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event22")
		return _fail

	# ── ranking ──
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	p = _packet(PacketId.EVENT22_RANKING_INFO)
	p.putByte(3).putByte(6)
	for i in 6:
		p.putInt(me if i == 1 else 200 + i).putString("Player %d" % i).putInt((6 - i) * 100).putLong(now - i)
	p.putByte(3)
	for i in 3:
		_gifts(p, [[IID.GOLD, 1000000 * (3 - i)], [IID.GEM, 100]])
	_send(p)
	_check("ranking sorted + my rank", data.getUsersRanking()[0].getUserScore() == 600 and data.getMyRankIndex() == 2)
	popup.showRankingPopup()
	await get_tree().create_timer(1.0).timeout
	var rk := module.getRankingPopup() as Event22RankingPopup
	_check("ranking popup slid in", rk != null and rk.visible and rk._list.get_item_count() == 3 and rk._myRank.hasReward())
	await _shot("event22_ranking")
	popup.showFeature()
	await get_tree().create_timer(0.8).timeout

	# ── TURN (normal) ──
	var turnTokens := [IID.EVENT_22_PRIVATE_TOKEN_1, IID.EVENT_22_PRIVATE_TOKEN_1, IID.EVENT_22_PRIVATE_TOKEN_1,
		IID.EVENT_22_PRIVATE_TOKEN_6, IID.EVENT_22_PRIVATE_TOKEN_5, IID.EVENT_22_PRIVATE_TOKEN_2]
	p = _packet(PacketId.EVENT22_TURN)
	p.putByte(1).putByte(1).putInt(6)
	p.putByte(3).putByte(1).putInt(1).putByte(8).putInt(2).putByte(5).putInt(1)
	p.putByte(1).putByte(turnTokens.size())
	for t in turnTokens:
		p.putInt(t)
	_send(p)
	_check("turn: token", data.getToken() == 6)
	await get_tree().create_timer(1.2).timeout
	_check("turn: boxes opened", popup._map._cells.filter(func(c): return c._isOpened).size() == 6)
	await _shot("event22_turn")
	await get_tree().create_timer(4.5).timeout
	var special = PopupManager.getParentForPopup().get_node_or_null("Event22RewardLayer")
	_check("special reward layer + history", special is Event22RewardLayerSpecial and special._items.size() == 3
		and special._histories.size() == 3)
	await get_tree().create_timer(0.6).timeout
	await _shot("event22_reward_special")
	if special:
		special._onBtnClaimClicked()
		await get_tree().create_timer(3.5).timeout

	# ── milestone popup / tutorial ──
	popup.showMilestonesPopup()
	await get_tree().create_timer(1.0).timeout
	var ms := popup.getMilestonesPopup() as Event22MilestonePopup
	_check("milestone popup", ms != null and ms._milestones.size() == 4)
	await _shot("event22_milestones")
	if ms:
		ms._onBtnCloseClicked()
		await get_tree().create_timer(0.7).timeout
	popup._onBtnHelpClicked()
	await get_tree().create_timer(2.0).timeout
	_check("tutorial", popup.get_node_or_null("tutorialPopup") is Event22TutorialPopup)
	await _shot("event22_tutorial")
	popup.get_node("tutorialPopup")._onBtnCloseClicked()
	await get_tree().create_timer(0.6).timeout

	# ── quick play: sub tokens > 100 -> bomb effect then claim layer ──
	p = _packet(PacketId.EVENT22_TURN)
	p.putByte(1).putByte(1).putInt(1)
	p.putByte(1).putByte(8).putInt(15)  # 15 x 10 sub tokens
	p.putByte(0)
	_send(p)
	await get_tree().create_timer(0.5).timeout
	_check("bomb effect", popup.get_children().any(func(c): return c is Event22EffectBoom))
	await _shot("event22_bomb")
	popup.queue_free()
	await get_tree().process_frame
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
