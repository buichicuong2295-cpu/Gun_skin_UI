## Offline: the EndlessBoss tutorial state comes from ENDLESS_BOSS_INFO (GeneralInfo.tutorial; ENDLESS_BOSS_ENTER doesn't
## carry it), asked on each lobby enter (MenuLayer.reqFeaturesInfo). Done -> entering shows no tutorial; a new player
## sees the introduction, skipping it sends a TUTORIAL_UPDATE per stage left and the next enter shows none; after a
## relogin (clearDataBeforeLogin wipes the state) the lobby asks the info again and the tutorial stays off.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_endless_boss_tutorial.gd
extends Node

const TS := EndlessBossData.TutorialStage

var _fail := 0
var _net: _FakeClient = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func _r(type: String, d: Dictionary) -> Dictionary:
	return Proto.decode("endless_boss." + type, Proto.encode("endless_boss." + type, d))


func _info(tutorial: Dictionary) -> Dictionary:
	return _r("ResponseInfo", {generalInfo = {
		scenarioInfo = {currentMapID = 1, currentScenarioID = 3, finishedScenarioID = 2, recommendedPower = 500},
		inventory = {energyInfo = {energy = 20, timeStart = 0, unitRegenTime = 60000, energyPerUnit = 1, capacity = 30,
			energyCostToPlay = 5}, pearl = 100},
		player = {attack = 100, hp = 1000, attackSpeed = 0.5, critChance = 0.1, critDamage = 1.5},
		shop = {gearPacks = [{packID = 1, itemID = 60101, itemAmount = 1, costItemID = 60003, costs = [10], limitPerDay = 3}]},
		tutorial = tutorial,
	}})


func _count(cmdId: int) -> int:
	return _net.sent.filter(func(p): return p.getCmdId() == cmdId).size()


## lobby enter: ENDLESS_BOSS_INFO (+ the purchase info) asked, the server's tutorial answered
func _enterLobby(tag: String, tutorial: Dictionary) -> void:
	var nInfo := _count(ProtoCmd.ENDLESS_BOSS_INFO)
	var nPurchase := _count(ProtoCmd.ENDLESS_BOSS_PURCHASE_INFO)
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	_check(tag + ": lobby asks ENDLESS_BOSS_INFO + PURCHASE_INFO", await _waitFor(func():
		return _count(ProtoCmd.ENDLESS_BOSS_INFO) == nInfo + 1 and _count(ProtoCmd.ENDLESS_BOSS_PURCHASE_INFO) == nPurchase + 1, 5.0))
	EndlessBossManager.getInstance().getNetwork().onInfoResponse(_info(tutorial))


## the EndlessBoss screen (the home tab plays the introduction once the boss shows)
func _enterEndlessBoss() -> void:
	var mgr := EndlessBossManager.getInstance()
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.ENDLESS_BOSS)
	await _waitFor(func(): return mgr.getLayer() != null, 3.0)
	await _waitFor(func(): return mgr.getTutorialLayer() != null, 4.0)


func run() -> int:
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 50
	me["level"] = 230
	UserData.currentUserId = 50
	var oldClient = Net._client
	_net = _FakeClient.new()
	Net._client = _net
	Net._isConnected = true
	Net.setIsLoggedIn(true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.ENDLESS_BOSS, func(): return EndlessBossLayer.new())
	var mgr := EndlessBossManager.getInstance()
	var data := mgr.getData()

	# ── done (the server's state of a player who has played): no tutorial
	await _enterLobby("done", {finished = true, steps = [1, 4]})
	_check("done: state from the info", data.isTutorialFinished() and mgr.stageIsFinished(TS.INTRODUCTION))
	await _enterEndlessBoss()
	_check("done: EndlessBoss shown", mgr.getLayer() != null)
	_check("done: no tutorial on enter", mgr.getTutorialLayer() == null)

	# ── new player: the introduction plays; skipping sends every stage left, the next enter shows none
	await _enterLobby("new", {finished = false, steps = [1]})
	_check("new: introduction not done", not mgr.stageIsFinished(TS.INTRODUCTION))
	await _enterEndlessBoss()
	_check("new: the introduction plays", mgr.getTutorialLayer() != null)
	var nUpdate := _count(ProtoCmd.ENDLESS_BOSS_TUTORIAL_UPDATE)
	mgr.skip(TS.INTRODUCTION)
	_check("new: skip sends TUTORIAL_UPDATE for stages 2..8",
		_count(ProtoCmd.ENDLESS_BOSS_TUTORIAL_UPDATE) == nUpdate + TS.END_GAME - TS.UNLOCK)
	for id in range(TS.INTRODUCTION, TS.END_GAME + 1):
		mgr.getNetwork().onTutorialUpdateResponse(_r("ResponseTutorialUpdate", {step = id}))
	_check("new: every stage finished", range(TS.UNLOCK, TS.END_GAME + 1).all(func(id): return mgr.stageIsFinished(id)))
	await get_tree().process_frame
	_check("new: tutorial layer removed", mgr.getTutorialLayer() == null)
	await _enterLobby("after skip", {finished = false, steps = [1, 2, 3, 4, 5, 6, 7, 8]})
	await _enterEndlessBoss()
	_check("after skip: no tutorial on the next enter", mgr.getTutorialLayer() == null)

	# ── relogin: clearDataBeforeLogin wipes the state, the lobby enter asks the info again
	LoginNetworkManager.getInstance().sendLoginRequest()
	LoginNetworkManager.getInstance().removeTimeout(PacketId.LOGIN)
	Net.setIsLoggedIn(true)
	_check("relogin: state cleared", not data.isTutorialFinished() and data.getStepsFinished().is_empty())
	await _enterLobby("relogin", {finished = true, steps = [1, 2, 3, 4, 5, 6, 7, 8]})
	await _enterEndlessBoss()
	_check("relogin: no tutorial on enter", mgr.getLayer() != null and mgr.getTutorialLayer() == null)

	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(0.5).timeout
	Net._client = oldClient
	Net._isConnected = false
	Net.setIsLoggedIn(false)
	return _fail


class _FakeClient extends GsnClient:
	var sent: Array = []  # OutPacket (putData done)

	func send(packet: OutPacket) -> void:
		sent.append(packet)

	func poll() -> void:
		pass

	func disconnectNow() -> void:
		pass
