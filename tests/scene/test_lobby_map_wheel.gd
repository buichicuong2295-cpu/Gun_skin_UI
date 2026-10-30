## Lobby map carousel offline (4 maps): quick drags / taps must always leave the carousel on a step with the current
## map in the middle. A drag started while the carousel still turned (a change in progress) used to start from that
## mid rotation, and the carousel stopped off a step for good (JS MenuLayer does the same).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_lobby_map_wheel.gd [shot_dir]
extends Node

const RT := RoomConstants.ROOM_TYPE
const C := MapSagaConstants.CONDITION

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


static func _condition(id: int, current: float, unlock: float) -> MapSagaCondition:
	var c := MapSagaCondition.new()
	c.setCondition(id)
	c.setCurrentValue(current)
	c.setUnlockValue(unlock)
	c.setUnlockCurrency(MapSagaCondition.UnlockCurrency.new())
	return c


## off the nearest step, in degrees
static func _offStep(lobby: LobbyLayer) -> float:
	var step := rad_to_deg(lobby._mapAngleDistance)
	var r: float = lobby._layoutMap.rotation_degrees
	return absf(r - roundf(r / step) * step)


## the angle of the current map around the carousel centre, from straight up (the same after every change when they
## stay in step)
static func _currentOffset(lobby: LobbyLayer) -> float:
	var b: MapSagaButton = lobby._getMap(lobby._currentMapId)
	var c: Vector2 = lobby._layoutMap.get_global_transform() * lobby._layoutMap.pivot_offset
	var d: Vector2 = b.get_global_transform() * (b.size * 0.5) - c
	return rad_to_deg(atan2(d.x, -d.y))


func _settle(lobby: LobbyLayer) -> void:
	await get_tree().create_timer(0.5).timeout
	while lobby._isChangingMap:
		await get_tree().process_frame


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var module := MapSagaModule.getInstance()
	module.reset()
	FishConfigManager.getInstance().loadConfig()
	module.getMapData(RT.AQUARIUM).setConditions([_condition(C.CATCH_WEALTH_FISH, 10, 10)])
	module.getMapData(RT.DRAGON_PALACE).setConditions([_condition(C.CATCH_DRAGON, 5, 5)])
	module.getMapData(RT.VIP_GOLD).setConditions([_condition(C.CATCH_BOSS_LION, 2, 2)])
	module.setTrialMapId(0)
	FishConfigManager.getInstance().filterConfig()
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.0).timeout
	var lobby: LobbyLayer = get_tree().current_scene
	_check("4 maps, touch enabled", lobby._mapBtns.size() == 4 and lobby._touchEnabled)
	await _settle(lobby)
	_check("start: on a step", _offStep(lobby) < 0.01)
	var offset0 := _currentOffset(lobby)
	var inMiddle := func(): return absf(_currentOffset(lobby) - offset0) < 0.5
	var y := 700.0
	var step: float = lobby._mapXDistance

	# a drag started while a tap's change still turns: released one step to the left
	lobby._beganTouchTime = -10.0
	lobby._onBtnMapClicked(lobby._getMapAfter())
	await get_tree().create_timer(0.05).timeout  # mid change (0.2 s)
	_check("mid change", lobby._isChangingMap)
	lobby._beganTouchTime = -10.0
	lobby.onTouchBegan(Vector2(400, y))
	await _settle(lobby)
	for i in 5:
		lobby.onTouchMoved(Vector2(400 - step * 0.08 * (i + 1), y))
		await get_tree().process_frame
	lobby.onTouchEnded(Vector2(400 - step * 0.4, y))
	await _settle(lobby)
	_check("drag begun mid change: on a step (off %.2f deg)" % _offStep(lobby), _offStep(lobby) < 0.01)
	_check("drag begun mid change: current map in the middle", inMiddle.call())

	# released where it was pressed after a back-and-forth drag
	lobby._beganTouchTime = -10.0
	lobby.onTouchBegan(Vector2(300, y))
	lobby.onTouchMoved(Vector2(300 - step * 0.3, y))
	lobby.onTouchMoved(Vector2(300 + step * 0.1, y))
	await get_tree().process_frame
	lobby.onTouchEnded(Vector2(300, y))
	await _settle(lobby)
	_check("released at the press point: on a step", _offStep(lobby) < 0.01)

	# a cancelled drag goes back
	lobby._beganTouchTime = -10.0
	lobby.onTouchBegan(Vector2(300, y))
	lobby.onTouchMoved(Vector2(300 - step * 0.45, y))
	lobby.onTouchCancelled()
	await _settle(lobby)
	_check("cancelled drag: on a step", _offStep(lobby) < 0.01 and inMiddle.call())

	# quick random taps / drags for a while
	seed(7)
	for round_ in 40:
		lobby._beganTouchTime = -10.0
		if randf() < 0.4:
			lobby._onBtnMapClicked(lobby._mapIds[randi() % lobby._mapIds.size()])
		await get_tree().create_timer(randf() * 0.15).timeout
		lobby._beganTouchTime = -10.0
		var x := 200.0 + randf() * 250.0
		if lobby.onTouchBegan(Vector2(x, y)):
			var to := x + (randf() * 2.0 - 1.0) * step * 1.6
			for i in 4:
				lobby.onTouchMoved(Vector2(lerpf(x, to, (i + 1) / 4.0), y))
				await get_tree().create_timer(randf() * 0.05).timeout
			if randf() < 0.1:
				lobby.onTouchCancelled()
			else:
				lobby.onTouchEnded(Vector2(to, y))
	await _settle(lobby)
	_check("after 40 quick drags / taps: on a step (off %.2f deg)" % _offStep(lobby), _offStep(lobby) < 0.01)
	_check("after 40 quick drags / taps: current map in the middle", inMiddle.call())
	await _shot("lobby_map_wheel")
	return _fail
