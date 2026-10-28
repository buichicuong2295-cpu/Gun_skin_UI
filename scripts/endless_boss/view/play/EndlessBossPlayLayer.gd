## EndlessBossPlayLayer — ported from src/game/endless-boss/view/play/EndlessBossPlayLayer.js (+ EndlessBossPlayLayerSkill)
## The boss fight. The client runs the physics (expected 30 fps steps, dt clamped), the server checks the actions:
## every frame the monsters move on their orbits (waves by appear time), bullets move (+ pending / skill / expired
## groups), the player moves toward the touch (100 px above the finger) and aims at the nearest monster, the player
## and the boss fire, the player skills tick, the collisions are checked; the actions of the frame (moves, fires,
## hits, skills) go in an ActionTimestamp, sent every 500 ms (HMAC by the network handler). Orbs dropped by the
## monsters are eaten at once (buffs, overflow skills), fragments fly to the milestone bar. Pause / continue game
## (the server's stage info: player, monsters, buffs, skills, bullets), result popups (win / lose).
## TODO(GĐ6): EndlessBossWaterColumn (addChildWaterColumn, not used by the current bosses), debug path drawing
class_name EndlessBossPlayLayer
extends BaseNode

const LOGTAG := "[EndlessBossPlayLayer]"
## ms
const SEND_TIMESTAMP_INTERVAL := 500
## false: the player goes where the user touches (v2); true: joystick drag (v1, not used)
const USE_TOUCH_MOVE_V1 := false

var _manager: EndlessBossManager = null
var _data: EndlessBossData = null
var _network: EndlessBossNetworkHandler = null
var _endlessBossLayer = null
## endless_boss.StageConfig
var _stageConfig = null
var _buffData: EndlessBossBuffData.Player = null
var _fragmentData: EndlessBossFragmentData = null
## endless_boss.CurrentStageInfo (continue game only)
var _currentStageInfo = null
var _isContinueGame := false
var _player: EndlessBossPlayer = null
var _monsters: Array = []
var _bulletGroups: Array = []
## skill bullets: moved here, their collision checked by their skill
var _skillBulletGroups: Array = []
## LinearStream groups that hit the player: shown until their lifetime ends
var _expiredBulletGroups: Array = []
## groups waiting for their spawn time
var _pendingBulletGroups: Array = []
var _bulletWarnings: Array = []
var _boss = null
var _skillManager: EndlessBossPlayerSkillManager = null
var _monsterWaves: Array = []
var _orbs: Array = []
## Cocos
var _touchPosition = null
var _isTouching := false
var _autoFireEnabled := false
var _playerAutoFireEnabled := false
var _gridViewHudOrbs: GridView = null
var _fragmentWidgets: Array = []
## seconds of play
var _time := 0.0
var _endedGame := false
var _actionTimestamps: Array = []
var _curActions: Array = []
var _actionID := 0
var _lastSendTimestamps := 0
var _pushedActionPlayerMove := false
var _pushedActionMonsterMove := {}
var _pushedActionBulletMove := {}
var _bulletGroupIDCnt := 0
var _bulletIDCnt := 0
var _resultResponse = null
var _isTutorialResult := false
var _curOrbForTut = null
var isPaused := false
var pausedTime := 0.0
## scheduleUpdate
var _updating := false
var _touchEnabled := false

var _nodeJoystick: EndlessBossJoystick = null
var _orbTooltip: EndlessBossOrbTooltip = null
var _nodeFragmentMilestone: EndlessBossFragmentMilestone = null
var _layoutPause: EndlessBossPauseLayer = null
var _popupWin: EndlessBossResultPopup = null
var _popupLose: EndlessBossResultPopup = null


static func create() -> EndlessBossPlayLayer:
	var p := EndlessBossPlayLayer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.syncAllChild(Ccs.EndlessBossPlayLayer)
	EndlessBossUi.preferOwnNodes(p)
	p._nodeJoystick = EndlessBossJoystick.adoptFrom(p.ui("_nodeJoystick"))
	p._orbTooltip = EndlessBossOrbTooltip.adoptFrom(p.ui("_orbTooltip"))
	p._nodeFragmentMilestone = EndlessBossFragmentMilestone.adoptFrom(p.ui("_nodeFragmentMilestone"))
	p._layoutPause = EndlessBossPauseLayer.adoptFrom(p.ui("_layoutPause"))
	p._popupWin = EndlessBossResultPopup.adoptFrom(p.ui("_popupWin"), true)
	p._popupLose = EndlessBossResultPopup.adoptFrom(p.ui("_popupLose"), false)
	p._layoutPause.visible = false
	p._initEvents()
	p._initData()
	p._initUI()
	return p


## EndlessBossPlayLayer.showLayer: one on the current screen
static func showLayer() -> EndlessBossPlayLayer:
	var parent := ScreenMgr.getCurrScreen()
	if not parent:
		return null
	var existing = parent.get_node_or_null("EndlessBossPlayLayer")
	if is_instance_valid(existing):
		return existing
	var layer := create()
	layer.name = "EndlessBossPlayLayer"
	# over the lobby tabs (the home tab's spines use z 1 / 2)
	layer.z_index = 10
	layer.show_layer()
	parent.add_child(layer)
	return layer


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_imgBtnPause"), _onBtnPausePressed)
	_layoutPause.setBtnExitCallback(_onBtnExitPressed)
	_layoutPause.setBtnResumeCallback(_onBtnResumePressed)
	for popup in [_popupWin, _popupLose]:
		popup.setBtnExitCallback(_onBtnResultExitPressed)
		popup.setBtnContinueCallback(_onBtnResultContinuePressed)


func _initData() -> void:
	_manager = EndlessBossManager.getInstance()
	_data = _manager.getData()
	_network = _manager.getNetwork()
	_endlessBossLayer = _manager.getLayer()
	_buffData = EndlessBossBuffData.Player.new()
	_fragmentData = EndlessBossFragmentData.new()
	_monsters = []
	_monsterWaves = []
	_bulletGroups = []
	_skillBulletGroups = []
	_expiredBulletGroups = []
	_pendingBulletGroups = []
	_bulletWarnings = []
	_orbs = []
	_fragmentWidgets = []
	_actionTimestamps = []
	_curActions = []
	_pushedActionMonsterMove = {}
	_pushedActionBulletMove = {}


func _initUI() -> void:
	(ui("_txtTimeLeft") as Control).visible = false
	(ui("_txtCountdownStart") as Control).visible = false
	_gridViewHudOrbs = GridView.create(1)
	_gridViewHudOrbs.setMargin(32)
	(ui("_layoutHudOrbs") as Control).add_child(_gridViewHudOrbs)
	_orbTooltip.setDelegate(self)
	_orbTooltip.setBaseScale(0.8)
	for n in ["_layoutGameplay", "_layoutMonsters", "_layoutOrbs", "_layoutPlayerBullets", "_layoutPlayer", "_layoutNets",
			"_layoutMonsterBullets"]:
		(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


## onEnterTransitionDidFinish: start request after 0.5 s
func _ready() -> void:
	_manager.setPlayLayer(self)
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(self):
			_network.sendPlayStartRequest())


## onExit
func _exit_tree() -> void:
	_clearAllWarnings()
	EndlessBossBullet.poolClear()
	EndlessBossNet.poolClear()
	EndlessBossBulletWarning.poolClear()
	if _manager and _manager.getPlayLayer() == self:
		_manager.setPlayLayer(null)


## the app goes to the background (ScreenMgr: onPaused(true))
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_inside_tree() and _updating:
			onPaused(true)


func _onBtnExitPressed() -> void:
	SystemManager.showProcessing()
	_sendPlayResultRequest(ProtoEnum.endless_boss.PlayResultType.PlayResultTypeLeave)


func _onBtnPausePressed() -> void:
	if not isPaused:
		onPaused()


func _onBtnResumePressed() -> void:
	if isPaused:
		onResumed()


func show_layer() -> void:
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _onBtnResultExitPressed() -> void:
	hide_layer()


func _onBtnResultContinuePressed() -> void:
	_manager.play()


## a new play on the same layer (PlayEnter while the layer exists)
func newGame() -> void:
	_popupWin.visible = false
	_popupLose.visible = false
	_layoutPause.visible = false
	clearSkills()
	_updating = false
	_touchEnabled = false
	_clearAllWarnings()
	EndlessBossBullet.poolClear()
	EndlessBossNet.poolClear()
	EndlessBossBulletWarning.poolClear()
	for n in ["_layoutMonsters", "_layoutPlayer", "_layoutPlayerBullets", "_layoutMonsterBullets"]:
		for c in (ui(n) as Node).get_children():
			c.queue_free()
	for w in _fragmentWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_initData()
	_player = null
	_boss = null
	_time = 0
	_endedGame = false
	_isContinueGame = false
	_isTutorialResult = false
	_resultResponse = null
	_currentStageInfo = null
	isPaused = false
	pausedTime = 0
	_autoFireEnabled = false
	_playerAutoFireEnabled = false
	_isTouching = false
	_touchPosition = null
	_pushedActionPlayerMove = false
	_actionID = 0
	_bulletGroupIDCnt = 0
	_bulletIDCnt = 0
	_lastSendTimestamps = 0
	_network.sendPlayStartRequest()


func hide_layer() -> void:
	queue_free()
	if is_instance_valid(_endlessBossLayer):
		_endlessBossLayer.onPlayLayerExit()


# ──────────────────────── touch ────────────────────────

func _initTouchGameplay() -> void:
	_touchEnabled = true


## the touch in the play space (Cocos)
func _toPlay(globalPos: Vector2) -> Vector2:
	return EndlessBossEntity.fromView(get_global_transform().affine_inverse() * globalPos)


func _input(e: InputEvent) -> void:
	if not _touchEnabled or isPaused or _layoutPause.visible:
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			# the HUD buttons keep their touches (pause, orbs)
			if _isOnHudButton(e.global_position):
				return
			_touchPosition = _toPlay(e.global_position)
			_isTouching = true
		elif _isTouching:
			_stopTouching()
	elif e is InputEventMouseMotion and _isTouching:
		_touchPosition = _toPlay(e.global_position)
	elif GameUtils.isRealTouch(e):
		if e.pressed:
			if _isOnHudButton(e.position):
				return
			_touchPosition = _toPlay(e.position)
			_isTouching = true
		elif _isTouching:
			_stopTouching()
	elif e is InputEventScreenDrag and _isTouching:
		_touchPosition = _toPlay(e.position)


func _isOnHudButton(globalPos: Vector2) -> bool:
	for c in [ui("_imgBtnPause")] + _gridViewHudOrbs.getCells():
		if is_instance_valid(c) and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(globalPos):
			return true
	return false


func _stopTouching() -> void:
	_isTouching = false
	_startPlayerAutoFire()


func getLayoutGameplay() -> Control: return ui("_layoutGameplay")
func getLayoutHud() -> Control: return ui("_layoutHud")


# ──────────────────────── stage ────────────────────────

## one widget per phase with fragments, at the previous phase's HP threshold of the boss bar
func _createFragmentWidgetsForBoss(monsterConfig) -> void:
	for w in _fragmentWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_fragmentWidgets = []
	var phases: Array = monsterConfig.get("phases", [])
	if phases.is_empty():
		phases = monsterConfig.get("defaultPhases", [])
	if phases.is_empty():
		return
	var hpBar: Control = ui("_progressBarBossHP")
	for j in phases.size():
		var phase = phases[j]
		if not phase or int(phase.get("fragments", 0)) <= 0:
			continue
		var prevHPPercent := 100.0
		if j > 0:
			prevHPPercent = maxf(0, float(phases[j - 1].get("hpPercent", 0)))
		var widget := EndlessBossFragmentWidget.create()
		widget.setLayoutHud(ui("_layoutHud"))
		widget.initFragments(float(phase.get("hpPercent", 0)), int(phase.get("fragments", 0)))
		hpBar.add_child(widget)
		widget.showAtHPBar(hpBar, prevHPPercent)
		_fragmentWidgets.append(widget)


## endless_boss.StageConfig (the heal orbs first, like the JS comparator)
func updateStageConfig(stageConfig) -> void:
	var heals := []
	var others := []
	for o in stageConfig.orbConfigs:
		(heals if EndlessBossConfig.EBOrb.isHealOrb(int(o.type)) else others).append(o)
	stageConfig.orbConfigs = heals + others
	_stageConfig = stageConfig
	_buffData.initBuffs(stageConfig)
	_fragmentData.initMilestones(stageConfig.get("fragmentMilestones", []))
	_nodeFragmentMilestone.initWithMilestones(_fragmentData.getMilestones())
	var cells := []
	for orbConfig in stageConfig.orbConfigs:
		var orb := EndlessBossHudOrb.createHud(int(orbConfig.type))
		orb.setTooltip(_orbTooltip)
		orb.visible = not EndlessBossConfig.EBOrb.isHealOrb(int(orbConfig.type))
		cells.append(orb)
	EndlessBossUi.setGridCells(_gridViewHudOrbs, cells)
	_placeHudOrbs.call_deferred()
	_layoutPause.initOrbs(stageConfig.orbConfigs)
	_syncHudOrbs()


## the grid (one column, 32 px margins) at anchor (0.5, 0), normalized position (0.5, 0) of _layoutHudOrbs: its
## bottom-centre at the bottom-centre of the layout (the cells stay where GridView put them)
func _placeHudOrbs() -> void:
	var host: Control = ui("_layoutHudOrbs")
	var g := _gridViewHudOrbs
	g.position = Vector2(host.size.x * 0.5 - g.size.x * 0.5, host.size.y - g.size.y)


## the tooltip beside the orb
func onOrbTooltipShow(fromOrb) -> void:
	var world := GameUtils.getWorldPosition(fromOrb)
	world.x += _orbTooltip.size.x * 0.5 * _orbTooltip.getBaseScale() + fromOrb.size.x * 0.5 * fromOrb.scale.x + 10
	# toLocal gives a Godot position already (EventUiUtils.setPos would flip it as a Cocos one)
	_orbTooltip.position = GameUtils.toLocal(_orbTooltip.get_parent(), world) - UIUtils.pivotOf(_orbTooltip)


## endless_boss.CurrentStageInfo
func updateCurrentStageInfo(currentStageInfo) -> void:
	_currentStageInfo = currentStageInfo
	updateStageConfig(currentStageInfo.stageConfig)
	if int(currentStageInfo.get("fragments", 0)) > 0:
		_nodeFragmentMilestone.setFragments(float(currentStageInfo.fragments))


func getTimeElapsedMs() -> int:
	return int(floorf(_time * 1000))


func getCurTimestamp() -> int:
	return getTimeElapsedMs()


func getTimeLeft(timeElapsedMs = null) -> float:
	if timeElapsedMs == null:
		timeElapsedMs = getTimeElapsedMs()
	return float(_stageConfig.get("duration", 0)) - timeElapsedMs


func _updateStrTimeLeft(timeLeft = null) -> void:
	if timeLeft == null:
		timeLeft = getTimeLeft()
	(ui("_txtTimeLeft") as Label).text = TimeUtil.toMMSS(ceilf(timeLeft * 0.001))


func getPlayer(): return _player
func getBuffData(): return _buffData
func getBoss(): return _boss
func getBarBossHPBgr(): return ui("_imgProgressBarBossHPBgr")
func getOrbForTut(): return _curOrbForTut
func getStageConfig(): return _stageConfig


func pollCriticalHit(actorType: int, key: int) -> bool:
	return _data.pollCriticalHit(actorType, key)


func startPlaying() -> void:
	_time = float(_currentStageInfo.get("timestamp", 0)) * 0.001 if _currentStageInfo else 0.0
	_setupPlaying()
	if not _currentStageInfo:
		_playStartCountdown(func():
			if is_instance_valid(self):
				_updating = true)
	else:
		var sceneInfo = _currentStageInfo.get("sceneInfo")
		var playerInfo = _currentStageInfo.get("player", {})
		_player.updateCurrentPlayerInfo(playerInfo, sceneInfo)
		var buffsInfo = playerInfo.get("buffsInfo", {})
		_buffData.updateCurrentBuffsInfo(buffsInfo)
		if _skillManager:
			_skillManager.updateCurrentOverflowSkills(_player, self, buffsInfo.get("orbBuffs", []) if buffsInfo else [])
		var infos := {}
		for mi in _currentStageInfo.get("monsters", []):
			infos[int(mi.get("id", 0))] = mi
		for monster in _monsters:
			monster.updateCurrentMonsterInfo(infos.get(monster.getID()))
		_hideFragmentWidgetsForPassedPhases()
		_restoreBulletGroups(_currentStageInfo.get("bulletGroups", []), sceneInfo)
		_syncHudOrbs()
		_isContinueGame = true
		onPaused(false, false)
		_currentStageInfo = null
	var TS := EndlessBossData.TutorialStage
	if not _manager.stageIsFinished(TS.MOVEMENT_GUIDE):
		_manager.playTutorial(TS.MOVEMENT_GUIDE)
	elif not _manager.stageIsFinished(TS.BOSS_GUIDE):
		_manager.playTutorial(TS.BOSS_GUIDE)


func _bossPhases() -> Array:
	for mc in _stageConfig.get("monsters", []):
		var phases: Array = mc.get("phases", [])
		if phases.is_empty():
			phases = mc.get("defaultPhases", [])
		if not phases.is_empty():
			return phases
	return []


## continue game: the widgets of the phases already passed
func _hideFragmentWidgetsForPassedPhases() -> void:
	if not _boss or _boss.getMaxHP() <= 0:
		return
	var current: float = _boss.getHP() / _boss.getMaxHP() * 100
	var phases := _bossPhases()
	for j in range(0, phases.size() - 1):
		var hp := float(phases[j].get("hpPercent", 0))
		if current <= hp and hp >= 0:
			for w in _fragmentWidgets:
				if w.getPhaseHPPercent() == float(phases[j + 1].get("hpPercent", 0)) and not w.isClaimed():
					w.setClaimed(true)
					w.visible = false
					break


func _playStartCountdown(onFinished: Callable) -> void:
	var txt: Label = ui("_txtCountdownStart")
	txt.visible = true
	txt.modulate.a = 1
	txt.pivot_offset = txt.size * 0.5
	var t := txt.create_tween()
	for s in ["3", "2", "1"]:
		t.tween_callback(func():
			txt.text = s
			txt.scale = Vector2.ONE * 1.6
			var t2 := txt.create_tween()
			t2.tween_property(txt, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
		t.tween_interval(1.0)
	t.tween_callback(func():
		txt.visible = false
		if onFinished.is_valid():
			onFinished.call())


func pauseForTutorial() -> void:
	onPaused()
	_layoutPause.visible = false


func _setupPlaying() -> void:
	if is_instance_valid(_endlessBossLayer):
		_endlessBossLayer.setEnabledNoTouching(false)
	_endedGame = false
	(ui("_txtTimeLeft") as Control).visible = true
	_updateStrTimeLeft()
	_initTouchGameplay()
	_spawnPlayer()
	_initWaves()
	_startAutoFire()
	_initPlayerSkillManager()
	var name_ := Localization.text("txt_endless_boss_scenario").replace("{scenario}", _data.getDisplayScenarioText())
	(ui("_txtScenario") as Label).text = name_


## endless_boss.ResponsePlayResult
func onPlayResultResponse(response) -> void:
	clearSkills()
	_resultResponse = response
	_updating = false
	_endedGame = true
	_layoutPause.visible = false
	var isWin: bool = int(response.get("resultType", 0)) == ProtoEnum.endless_boss.PlayResultType.PlayResultTypeWin
	if not _manager.stageIsFinished(EndlessBossData.TutorialStage.END_GAME) and isWin:
		_isTutorialResult = true
		get_tree().create_timer(1.5).timeout.connect(func():
			if not is_instance_valid(self):
				return
			if is_instance_valid(_endlessBossLayer):
				_endlessBossLayer.setEnabledNoTouching(false)
			_manager.playTutorial(EndlessBossData.TutorialStage.END_GAME))
		return
	_showResult()


func _showResult() -> void:
	var response = _resultResponse
	var isWin: bool = int(response.get("resultType", 0)) == ProtoEnum.endless_boss.PlayResultType.PlayResultTypeWin
	var show := func():
		if not is_instance_valid(self):
			return
		if is_instance_valid(_endlessBossLayer):
			_endlessBossLayer.setEnabledNoTouching(false)
		SystemManager.hideProcessing()
		if isWin:
			_popupWin.setPlayResult(response)
			_popupWin.visible = true
			Sound.playSoundEffect(SoundEffects.endless_boss_win_boss)
		else:
			_popupLose.setPlayResult(response)
			_popupLose.visible = true
			Sound.playSoundEffect(SoundEffects.endless_boss_lose_boss)
	# a little delay for the boss defeat animation
	if isWin and not _isTutorialResult:
		get_tree().create_timer(1.5).timeout.connect(show)
	else:
		show.call()


func showWaitingResult() -> void:
	if not _endedGame:
		_updating = false
		_endedGame = true
		if is_instance_valid(_endlessBossLayer):
			_endlessBossLayer.setEnabledNoTouching(true)


func _spawnPlayer() -> void:
	_player = EndlessBossPlayer.create()
	_player.setPlayLayer(self)
	_player.setBuffData(_buffData)
	_player.setServerPlayerConfig(_stageConfig.player)
	(ui("_layoutPlayer") as Control).add_child(_player)
	var sp = _stageConfig.player.get("startPosition", {})
	_player.setPosition(EndlessBossUtils.getScreenPos(Vector2(float(sp.get("x", 0)), float(sp.get("y", 0)))))


func _initWaves() -> void:
	_monsterWaves = []
	for monsterConfig in _stageConfig.get("monsters", []):
		for appearConfig in monsterConfig.get("appearConfigs", []):
			if float(appearConfig.get("appearTime", 0)) > _time:
				_monsterWaves.append({appearConfig = appearConfig, monsterConfig = monsterConfig})
			else:
				_appearMonster(appearConfig, monsterConfig)
	# appear time descending (taken from the back)
	_monsterWaves.sort_custom(func(a, b): return float(a.appearConfig.get("appearTime", 0)) > float(b.appearConfig.get("appearTime", 0)))


func _appearMonster(appearConfig, monsterConfig) -> void:
	var type := int(monsterConfig.get("type", 0))
	if EndlessBossConfig.EBMonster.getConfig(type) == null:
		return
	var monster := _spawnMonster(type)
	monster.setID(int(appearConfig.get("id", 0)))
	monster.setDropOrbs(appearConfig.get("dropOrbsNotFullHP", []))
	monster.setDropOrbsFullHp(appearConfig.get("dropOrbs", []))
	monster.setFragments(int(appearConfig.get("fragments", 0)))
	monster.setServerMonsterConfig(monsterConfig)
	monster.setPath(EndlessBossConfig.EBOrbit.getOrbitById(int(appearConfig.get("orbitID", 0))), float(appearConfig.get("appearTime", 0)))
	if monster.isBoss():
		_boss = monster
		_createFragmentWidgetsForBoss(monsterConfig)


func _spawnMonster(type: int) -> EndlessBossMonster:
	var monster := EndlessBossMonster.create(type)
	(ui("_layoutMonsters") as Control).add_child(monster)
	# addChild(monster, type): the bosses (100xx) over the monsters (1xx) whatever their spawn order
	EventUiUtils.setLocalZOrder(monster, type)
	_monsters.append(monster)
	return monster


# ──────────────────────── pause ────────────────────────

func onPaused(isInterrupt: bool = false, isSendTimestamps: bool = true) -> void:
	if ScreenMgr.getCurScreenId() != ScreenMgr.SCREEN_ID.ENDLESS_BOSS or isPaused:
		return
	var CS := ProtoEnum.endless_boss.ClientStatusType
	if isInterrupt:
		_network.sendClientStatusRequest(CS.ClientStatusTypeInterrupt)
	_network.sendClientStatusRequest(CS.ClientStatusTypePause)
	_layoutPause.visible = true
	pausedTime = Time.get_unix_time_from_system()
	isPaused = true
	_pauseBulletAnims()
	for orb in _gridViewHudOrbs.getCells():
		orb.pauseCountdown()
	# the timestamps go now
	if isSendTimestamps and not _endedGame and _time > 0:
		_pushAllPositions()
		_checkSendTimestamps(true)


func onResumed() -> void:
	if ScreenMgr.getCurScreenId() != ScreenMgr.SCREEN_ID.ENDLESS_BOSS or not isPaused:
		return
	_network.sendClientStatusRequest(ProtoEnum.endless_boss.ClientStatusType.ClientStatusTypeResume)
	isPaused = false
	_resumeBulletAnims()
	for orb in _gridViewHudOrbs.getCells():
		orb.resumeCountdown()
	_layoutPause.visible = false
	if _isContinueGame:
		_isContinueGame = false
		_updating = true
	if _isTutorialResult:
		_showResult()


# ──────────────────────── update ────────────────────────

func _process(delta: float) -> void:
	if _updating:
		_update(delta)


func _update(dt: float) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_boss):
		return
	if isPaused:
		return
	dt = clampf(dt, 1.0 / 1000, EndlessBossUtils.EXPECTED_DT * 2)
	var isTimeRunOut := false
	if not _endedGame:
		var timeLeft := getTimeLeft(int(floorf((_time + dt) * 1000)))
		_updateStrTimeLeft(timeLeft)
		isTimeRunOut = timeLeft <= 0
		if isTimeRunOut:
			showWaitingResult()
	# ended: the last timestamps (the result request only on time out; win / lose come from the server)
	if _endedGame:
		_checkSendTimestamps()
		_updating = false
		if isTimeRunOut:
			_time += dt
			_sendPlayResultRequest(ProtoEnum.endless_boss.PlayResultType.PlayResultTypeTimeRunOut)
		return
	_time += dt
	_curActions = []
	_pushedActionPlayerMove = false
	_pushedActionMonsterMove.clear()
	_pushedActionBulletMove.clear()
	_updateMonsters(dt)
	_updateBullets(dt)
	_updatePlayer(dt)
	_updateAfterMoving()
	_updateFire()
	_updatePlayerSkills(dt)
	# sent at this timestamp: the positions before the collisions
	if _canSendTimestamps():
		_pushAllPositions()
	_checkCollisions()
	_checkSendTimestamps()


func _updateMonsters(dt: float) -> void:
	while not _monsterWaves.is_empty() and _time >= float(_monsterWaves.back().appearConfig.get("appearTime", 0)):
		var current = _monsterWaves.pop_back()
		_appearMonster(current.appearConfig, current.monsterConfig)
	var i := _monsters.size()
	while i > 0:
		i -= 1
		var monster = _monsters[i]
		if is_instance_valid(monster):
			monster.updateClock(dt)
			if monster.isMovingDone():
				monster.queue_free()
				_monsters.remove_at(i)


func _updateBullets(dt: float) -> void:
	_updateBulletGroups(dt)
	_updatePendingBulletGroups()
	_updateSkillBulletGroups(dt)
	_updateExpiredBulletGroups(dt)


func _updateBulletGroups(dt: float) -> void:
	var i := _bulletGroups.size()
	while i > 0:
		i -= 1
		var group = _bulletGroups[i]
		group.updateBullets(dt)
		if not group.isInsideScreen():
			_checkPushActionBulletMove(group)
			_pushActionBulletOutMap(group)
			group.remove()
			_bulletGroups.remove_at(i)


func _updatePendingBulletGroups() -> void:
	var cur := getCurTimestamp()
	var i := _pendingBulletGroups.size()
	while i > 0:
		i -= 1
		var group = _pendingBulletGroups[i]
		if cur >= group.getSpawnTime():
			realizeBulletGroup(group)
			_pendingBulletGroups.remove_at(i)


## Skill02 bullets are not pushed (the server simulates them); the bounce ones are (their direction changes)
func _updateSkillBulletGroups(dt: float) -> void:
	var i := _skillBulletGroups.size()
	while i > 0:
		i -= 1
		var group = _skillBulletGroups[i]
		group.updateBullets(dt)
		var isSkill02: bool = group.getType() != ProtoEnum.endless_boss.BulletType.BulletBounce
		if not isSkill02:
			_checkPushActionBulletMove(group)
		if not group.isInsideScreen():
			if not isSkill02:
				_pushActionBulletOutMap(group)
			group.remove()
			_skillBulletGroups.remove_at(i)


func _updateExpiredBulletGroups(dt: float) -> void:
	var i := _expiredBulletGroups.size()
	while i > 0:
		i -= 1
		var group = _expiredBulletGroups[i]
		group.updateBullets(dt)
		if not group.isInsideScreen():
			group.remove()
			_expiredBulletGroups.remove_at(i)


func addSkillBulletGroup(bulletGroup) -> void:
	_skillBulletGroups.append(bulletGroup)


func pushSkillBulletMove(bulletGroup) -> void:
	_pushActionBulletMove(bulletGroup)


func spawnSkillBullet(actor, bulletGroup) -> void:
	_skillBulletGroups.append(bulletGroup)
	_checkPushActionPlayerMove()
	_checkPushActionMonsterMove(actor)
	_pushedActionBulletMove[bulletGroup.getID()] = true
	_pushActionMonsterFire(actor, bulletGroup)


## Skill02: one group per direction (not pushed to the server)
func spawnSkillDirectionalBullets(actor, skill, directions: Array, attackBonus: float) -> Array:
	var positions: Array = actor.getFirePositions()
	var from: int = actor.getType()
	var type: int = actor.getBulletType()
	var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(_stageConfig.bulletConfigs, from, type)
	var groups := []
	for direction in directions:
		var group := EndlessBossBulletGroup.create(from, type)
		for pos in positions:
			var bullet := _spawnBullet(from, type, group, pos, direction)
			_bulletIDCnt += 1
			bullet.setID(_bulletIDCnt)
			bullet.setConfig(bulletConfig)
		_bulletGroupIDCnt += 1
		group.setID(_bulletGroupIDCnt)
		group.setSpawnTime(getCurTimestamp())
		group.setDamage(actor.getBulletDamage(type) * attackBonus)
		group.setCritDamage(actor.getCritDamage())
		group.setOwnerSkill(skill)
		_skillBulletGroups.append(group)
		_pushedActionBulletMove[group.getID()] = true
		groups.append(group)
	_checkPushActionPlayerMove()
	_checkPushActionMonsterMove(actor)
	return groups


## Skill03: the bouncing claw
func spawnSkillBounceBulletGroup(actor, skill, pos: Vector2, direction: Vector2, attackBonus: float):
	var from: int = actor.getType()
	var bounceType := ProtoEnum.endless_boss.BulletType.BulletBounce
	var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(_stageConfig.bulletConfigs, from, bounceType)
	var bullet := EndlessBossBullet.create(from, bounceType)
	bullet.setPosition(pos)
	bullet.setDirection(direction)
	_bulletIDCnt += 1
	bullet.setID(_bulletIDCnt)
	if bulletConfig and bulletConfig.get("bounce"):
		bullet.setSpeed(float(bulletConfig.bounce.get("speed", 0)))
		bullet.setBodyId(int(bulletConfig.bounce.get("bodyID", 0)))
		bullet.setMaxBounce(int(bulletConfig.bounce.get("maxBounce", 0)))
	addChildBullet(bullet, from)
	var group := EndlessBossBulletGroup.create(from, bounceType)
	group.addBullet(bullet)
	_bulletGroupIDCnt += 1
	group.setID(_bulletGroupIDCnt)
	group.setSpawnTime(getCurTimestamp())
	group.setDamage(actor.getBulletDamage(bounceType) * attackBonus)
	group.setCritDamage(actor.getCritDamage())
	group.setOwnerSkill(skill)
	bullet.setOnBounceCallback(func(_b): pushSkillBulletMove(group))
	spawnSkillBullet(actor, group)
	return group


func removeSkillBulletGroup(bulletGroup) -> void:
	_skillBulletGroups.erase(bulletGroup)


func _forEachBullet(callback: Callable) -> void:
	for group in _bulletGroups + _skillBulletGroups + _expiredBulletGroups:
		for b in group.getBullets():
			callback.call(b)


func _pauseBulletAnims() -> void:
	_forEachBullet(func(b):
		if b.has_method("pauseAnim"):
			b.pauseAnim())


func _resumeBulletAnims() -> void:
	_forEachBullet(func(b):
		if b.has_method("resumeAnim"):
			b.resumeAnim())


func _updatePlayer(dt: float) -> void:
	if USE_TOUCH_MOVE_V1:
		_player.updateDirection(dt, _nodeJoystick.getDirection())
	else:
		if _isTouching and _touchPosition != null:
			_player.updatePosition(dt, Vector2(_touchPosition.x, _touchPosition.y + 100))
		else:
			_player.updatePosition(dt, null)
		_nodeJoystick.setDirection(_player.getDirection())


func _updateAfterMoving() -> void:
	_pointPlayerToMonster()
	for monster in _monsters:
		if is_instance_valid(monster):
			monster.updateAfterMoving()


## the nearest monster on screen
func _pointPlayerToMonster() -> void:
	var chosen = null
	var minDistance := -1.0
	var i := _monsters.size()
	while i > 0:
		i -= 1
		var monster = _monsters[i]
		if not is_instance_valid(monster) or not monster.isInsideScreen():
			continue
		var d: float = (_player.getPosition() as Vector2).distance_to(monster.getPosition())
		if minDistance == -1 or d < minDistance:
			minDistance = d
			chosen = monster
	_player.pointTo(chosen)


func _startAutoFire() -> void:
	_autoFireEnabled = true
	_startPlayerAutoFire()


func _stopAutoFire() -> void: _autoFireEnabled = false
func _stopPlayerAutoFire() -> void: _playerAutoFireEnabled = false
func _startPlayerAutoFire() -> void: _playerAutoFireEnabled = true


func _updateFire() -> void:
	if not _autoFireEnabled:
		return
	_playerFire()
	_bossFire()


func _playerFire() -> void:
	if not _playerAutoFireEnabled:
		return
	if _player.checkFire(getCurTimestamp()):
		_spawnPlayerBullets()


func _spawnPlayerBullets() -> void:
	var group = _spawnBullets(_player)
	# the laser beam appears with the first laser bullet
	if EndlessBossConfig.EBBullet.isIgnoreCreateAndUpdate(group.getType()):
		var laser = _skillManager.getSkill(ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet) if _skillManager else null
		if laser:
			laser._createLaserBulletIfNeeded()
	_checkPushActionPlayerMove()
	_pushedActionBulletMove[group.getID()] = true
	_pushActionPlayerFire(group)


func _bossFire() -> void:
	if not _boss:
		return
	var cur := getCurTimestamp()
	if not _boss.canFire(cur):
		return
	if _boss.checkFire(cur):
		_boss.fire()


func spawnBossBulletsAt(positions: Array) -> void:
	var group = _spawnBullets(_boss, positions)
	_checkPushActionPlayerMove()
	_checkPushActionMonsterMove(_boss)
	_pushedActionBulletMove[group.getID()] = true
	_pushActionMonsterFire(_boss, group)


## the bullet type of the player's running skills, or null
func _resolvePlayerBulletType():
	if not _skillManager:
		return null
	var laser = _skillManager.getSkill(ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet)
	var chain = _skillManager.getSkill(ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet)
	var B := ProtoEnum.endless_boss.BulletType
	if laser and laser.isRunning() and chain and chain.isRunning():
		return B.BulletLaserChain
	if laser and laser.isRunning():
		return B.BulletLaser
	if chain and chain.isRunning():
		return B.BulletChain
	return null


## ids reserved, no bullet node yet: [{position, spawnTime}]
func reserveBulletGroups(actor, pendingGroupsData: Array) -> Array:
	var from: int = actor.getType()
	var type: int = actor.getBulletType()
	var groups := []
	for pending in pendingGroupsData:
		var group := EndlessBossBulletGroup.create(from, type)
		_bulletIDCnt += 1
		group.reserveBullets([{id = _bulletIDCnt, position = pending.position}])
		_bulletGroupIDCnt += 1
		group.setID(_bulletGroupIDCnt)
		group.setSpawnTime(pending.spawnTime)
		group.setDamage(actor.getBulletDamage(type))
		group.setCritDamage(actor.getCritDamage())
		groups.append(group)
	return groups


func _spawnWarning(group) -> void:
	var reserved = group.getReservedBullets()
	if not reserved or reserved.is_empty():
		return
	var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(_stageConfig.bulletConfigs, group.getFrom(), group.getType())
	if not bulletConfig or not bulletConfig.get("linearStream"):
		return
	var w := EndlessBossBulletWarning.create()
	w.setup(group.getID(), reserved[0].position, int(bulletConfig.linearStream.get("bodyID", 0)), group.getPulseWarning())
	var layout: Control = ui("_layoutMonsterBullets")
	layout.add_child(w)
	layout.move_child(w, 0)
	_bulletWarnings.append(w)


func _removeWarningForGroup(group) -> void:
	for i in range(_bulletWarnings.size() - 1, -1, -1):
		if _bulletWarnings[i].getBulletGroupId() == group.getID():
			EndlessBossBulletWarning.poolPut(_bulletWarnings[i])
			_bulletWarnings.remove_at(i)
			return


func _clearAllWarnings() -> void:
	for w in _bulletWarnings:
		EndlessBossBulletWarning.poolPut(w)
	_bulletWarnings.clear()


func addPendingBulletGroups(groups: Array) -> void:
	_pendingBulletGroups.append_array(groups)
	for g in groups:
		if g.getType() == ProtoEnum.endless_boss.BulletType.BulletLinearStream:
			_spawnWarning(g)


func realizeBulletGroup(group) -> void:
	var from: int = group.getFrom()
	var type: int = group.getType()
	var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(_stageConfig.bulletConfigs, from, type)
	var reserved = group.getReservedBullets()
	if not reserved:
		return
	for d in reserved:
		var bullet := _spawnBullet(from, type, group, d.position, Vector2.ZERO)
		bullet.setID(d.id)
		bullet.setConfig(bulletConfig)
	_removeWarningForGroup(group)
	group.clearReservedBullets()
	_bulletGroups.append(group)
	_pushedActionBulletMove[group.getID()] = true


## continue game: the groups to come are reserved, the others rebuilt (fast-forwarded)
func _restoreBulletGroups(infos: Array, sceneInfo) -> void:
	var cur := getCurTimestamp()
	for info in infos:
		var from := int(info.get("from", 0))
		var type := int(info.get("type", 0))
		var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(_stageConfig.bulletConfigs, from, type)
		var group := EndlessBossBulletGroup.create(from, type)
		group.setID(int(info.get("id", 0)))
		group.setDamage(float(info.get("damage", 0)))
		group.setCritDamage(float(info.get("critDamage", 0)))
		group.setSpawnTime(int(info.get("spawnTime", 0)))
		var bullets: Array = info.get("bullets", [])
		if int(info.get("spawnTime", 0)) > cur:
			for bi in bullets:
				_bulletIDCnt = maxi(_bulletIDCnt, int(bi.get("id", 0)))
			group.reserveBullets(bullets.map(func(bi): return {id = int(bi.get("id", 0)),
				position = EndlessBossUtils.getScreenPosFromProtoPosition(bi.get("position", {}), sceneInfo)}))
			_pendingBulletGroups.append(group)
			if type == ProtoEnum.endless_boss.BulletType.BulletLinearStream:
				_spawnWarning(group)
		else:
			var elapsed := cur - int(info.get("spawnTime", 0))
			var allExpired := true
			for bi in bullets:
				var pos := EndlessBossUtils.getScreenPosFromProtoPosition(bi.get("position", {}), sceneInfo)
				var dir := EndlessBossUtils.getDirectionByProtoPosition(bi.get("position", {}), sceneInfo)
				var bullet := _spawnBullet(from, type, group, pos, dir)
				bullet.setID(int(bi.get("id", 0)))
				bullet.setConfigByType(bulletConfig, type)
				bullet.restoreFromProtobuf(info)
				if elapsed > 0:
					bullet.setElapsedTime(elapsed)
				if not bullet.isExpired():
					allExpired = false
				_bulletIDCnt = maxi(_bulletIDCnt, int(bi.get("id", 0)))
			group.checkAndClearBullet()
			if allExpired:
				group.remove()
			else:
				_addRestoredBulletGroup(group)
		_bulletGroupIDCnt = maxi(_bulletGroupIDCnt, int(info.get("id", 0)))
	# the warning nearest to the player pulses again (the server keeps no pulse flag)
	if _player and not _bulletWarnings.is_empty():
		var playerPos: Vector2 = _player.getPosition()
		var closest = null
		var closestDist := INF
		for w in _bulletWarnings:
			var d := playerPos.distance_to(w.getPosition())
			if d < closestDist:
				closestDist = d
				closest = w
		if closest:
			closest.setPulseActive(true)


func _addRestoredBulletGroup(group) -> void:
	var ownerSkill = _findOwnerSkill(group)
	if ownerSkill:
		group.setOwnerSkill(ownerSkill)
		_setupSkillBulletCallbacks(group)
		_skillBulletGroups.append(group)
	else:
		_bulletGroups.append(group)


func _findActorByType(actorType: int):
	if _player and _player.getType() == actorType:
		return _player
	for m in _monsters:
		if m.getType() == actorType:
			return m
	return null


func _findOwnerSkill(group):
	var actor = _findActorByType(group.getFrom())
	if not actor or not actor.has_method("getSkills"):
		return null
	for skill in actor.getSkills():
		var c = skill.getSkillConfig()
		if c and c.get("bulletType") != null and int(c.bulletType) == group.getType():
			return skill
	return null


func _setupSkillBulletCallbacks(group) -> void:
	var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(_stageConfig.bulletConfigs, group.getFrom(), group.getType())
	for bullet in group.getBullets():
		if bullet.has_method("setOnBounceCallback"):
			bullet.setOnBounceCallback(func(_b): pushSkillBulletMove(group))
		if bullet.has_method("setMaxBounce") and bulletConfig and bulletConfig.get("bounce"):
			bullet.setMaxBounce(int(bulletConfig.bounce.get("maxBounce", 0)))


func spawnBossBulletsMulti(groups: Array) -> void:
	_checkPushActionPlayerMove()
	_checkPushActionMonsterMove(_boss)
	_pushActionMonsterFireMulti(_boss, groups)


## the actor's bullets: the player's type follows its skills; its normal bullets home on the aimed monster
func _spawnBullets(actor, positions = null):
	if positions == null:
		positions = actor.getFirePositions()
	var direction: Vector2 = actor.getFireDirection()
	var from: int = actor.getType()
	var type: int = actor.getBulletType()
	if actor == _player:
		var t = _resolvePlayerBulletType()
		if t != null:
			type = t
	var bulletConfig = EndlessBossConfig.EBBullet.getServerConfig(_stageConfig.bulletConfigs, from, type)
	var group := EndlessBossBulletGroup.create(from, type)
	for pos in positions:
		var bullet := _spawnBullet(from, type, group, pos, direction)
		_bulletIDCnt += 1
		bullet.setID(_bulletIDCnt)
		if bulletConfig:
			bullet.setConfigByType(bulletConfig, type)
	_bulletGroupIDCnt += 1
	group.setID(_bulletGroupIDCnt)
	group.setSpawnTime(getCurTimestamp())
	group.setDamage(actor.getBulletDamage(type))
	group.setCritDamage(actor.getCritDamage())
	if actor == _player and type == ProtoEnum.endless_boss.BulletType.BulletNormal:
		var target = _player.getMonsterPointedTo()
		if target:
			for b in group.getBullets():
				b.setTargetMonster(target)
	if type == ProtoEnum.endless_boss.BulletType.BulletChain:
		var chain = _skillManager.getSkill(ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet) if _skillManager else null
		group._chainDamageRatio = chain._chainDamageRatio if chain else 0.5
	_bulletGroups.append(group)
	return group


func _spawnBullet(from: int, type: int, group, pos: Vector2, dir: Vector2) -> EndlessBossBullet:
	var bullet := EndlessBossBullet.create(from, type)
	bullet.setPosition(pos)
	bullet.setDirection(dir)
	addChildBullet(bullet, from)
	bullet.createTrail()
	group.addBullet(bullet)
	return bullet


func addChildBullet(bullet, from: int) -> void:
	var layout: Control = ui("_layoutPlayerBullets") if EndlessBossUtils.isActorPlayer(from) else ui("_layoutMonsterBullets")
	if bullet.get_parent() != layout:
		if bullet.get_parent():
			bullet.get_parent().remove_child(bullet)
		layout.add_child(bullet)


# ──────────────────────── collisions ────────────────────────

func _checkCollisions() -> void:
	_checkBulletMonsterCollisions()
	if _endedGame:
		return
	_checkBulletPlayerCollisions()
	_checkMonsterPlayerCollisions()


func _checkBulletMonsterCollisions() -> void:
	var i := _bulletGroups.size()
	while i > 0:
		i -= 1
		if i >= _bulletGroups.size():
			continue
		var group = _bulletGroups[i]
		if not group or not group.isFromPlayer():
			continue
		var j := _monsters.size()
		while j > 0:
			j -= 1
			var monster = _monsters[j]
			if is_instance_valid(monster) and group.isInCollisionWith(monster):
				if _onBulletGroupCollisionWithMonster(group, monster):
					_bulletGroups.erase(group)
				break
		if _endedGame:
			return


func _checkBulletPlayerCollisions() -> void:
	var i := _bulletGroups.size()
	while i > 0:
		i -= 1
		var group = _bulletGroups[i]
		if not group or group.isFromPlayer():
			continue
		# a LinearStream past its damage window is only shown
		if not group.isCollidableWithPlayer():
			continue
		if group.isInCollisionWith(_player):
			if _onBulletGroupCollisionWithPlayer(group):
				_bulletGroups.remove_at(i)
	i = _skillBulletGroups.size()
	while i > 0:
		i -= 1
		var group = _skillBulletGroups[i]
		if not group:
			continue
		var skill = group.getOwnerSkill()
		if skill and group.isInCollisionWith(_player):
			if skill.onBulletGroupHitPlayer(group):
				_skillBulletGroups.remove_at(i)


func _checkMonsterPlayerCollisions() -> void:
	var i := _monsters.size()
	while i > 0:
		i -= 1
		var monster = _monsters[i]
		if not is_instance_valid(monster):
			continue
		if monster.isInCollisionWith(_player):
			_onMonsterCollisionWithPlayer(monster)
		# the skill bodies (Skill01 spin)
		if monster is EndlessBossBoss:
			for skill in monster.getSkills():
				if skill.isHitPlayer():
					skill.onSkillHitPlayer()


## true = the group is gone
func _onBulletGroupCollisionWithMonster(group, monster) -> bool:
	Sound.playSoundEffect(SoundEffects.hit)
	var type: int = group.getType()
	var chainSkill = _skillManager.getSkill(ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet) if _skillManager else null
	var isCritical := getIsCritical(ProtoEnum.endless_boss.ActorType.ActorPlayer, type)
	for b in group.getBullets():
		_spawnNet(b.getPosition())
	var damage: float = group.getTotalDamage(isCritical)
	if type == ProtoEnum.endless_boss.BulletType.BulletChain and group._chainCount > 0:
		var ratio: float = group._chainDamageRatio if group._chainDamageRatio != null else 0.5
		damage = roundf(damage * pow(ratio, group._chainCount))
	monster.beHit(damage, isCritical)
	if monster.isBoss() and isCritical:
		Sound.playSoundEffect(SoundEffects.boing)
	var isRemove := true
	if type == ProtoEnum.endless_boss.BulletType.BulletChain:
		isRemove = onBulletChainHitMonster(chainSkill, group, monster, isCritical)
	else:
		group.hit()
		_pushActionBulletHitMonster(group, monster)
		group.remove()
	if monster.isDead():
		_handleMonsterKilled(monster)
	return isRemove


func onBulletChainHitMonster(chainSkill, group, monster, isCritical: bool) -> bool:
	var hasNextTarget := false
	var isChainEnd := true
	if chainSkill and chainSkill.activeClock.isRunning and group.isFromPlayer():
		var chain: int = group._chainCount
		group._chainCount = chain + 1
		group._visitedMonsters = group._visitedMonsters + [monster.getID()]
		var isMaxChain: bool = chain >= chainSkill._maxChains
		if not isMaxChain:
			var nextT = chainSkill.getNextTarget(monster.getPosition(), group._visitedMonsters, _monsters)
			if nextT:
				var hitPos: Vector2 = monster.getPosition()
				var newDir: Vector2 = (nextT.getPosition() - hitPos).normalized()
				for b in group.getBullets():
					b.setPosition(hitPos)
					b.setDirection(newDir)
				hasNextTarget = true
		isChainEnd = group._chainCount >= chainSkill._maxChains or not hasNextTarget
	pushActionChainBulletHitMonster(group, monster, isCritical, isChainEnd)
	if isChainEnd:
		group.hit()
		group.remove()
	return isChainEnd


func pushActionChainBulletHitMonster(group, monster, isCritical: bool, isChainEnd: bool) -> void:
	_checkPushActionBulletMove(group)
	_checkPushActionMonsterMove(monster)
	pushAction({skillChainBulletHitMonster = {bulletGroupID = group.getID(), monsterID = monster.getID(),
		isCritical = isCritical, isChainEnd = isChainEnd}})


## the player: the power orb stack (+1), or the laser + chain / chain keys
func getIsCritical(actorType: int, bulletType: int = ProtoEnum.endless_boss.BulletType.BulletNone) -> bool:
	var key := 0
	if actorType == ProtoEnum.endless_boss.ActorType.ActorPlayer:
		key = _buffData.getOrbStackIdx(ProtoEnum.endless_boss.OrbType.OrbV2Power) + 1
		var T := ProtoEnum.endless_boss.OrbOverflowSkillType
		var hasLaserAndChain: bool = _skillManager != null and _skillManager.getSkill(T.LaserBullet) != null \
			and _skillManager.getSkill(T.ChainBullet) != null
		if hasLaserAndChain:
			key = ProtoEnum.endless_boss.PlayerCritKey.SkillLaserChain
		elif bulletType == ProtoEnum.endless_boss.BulletType.BulletChain:
			key = ProtoEnum.endless_boss.PlayerCritKey.OrbV2PowerOverflow
	return _data.pollCriticalHit(actorType, key)


## the token flies from the monster to the milestone icon (bezier, 0.6 s), then "+n" there
func _playFragmentFlyingAnim(fromPos: Vector2, amount: int) -> void:
	var hud: Control = ui("_layoutHud")
	var icon := _nodeFragmentMilestone.getImgProgressIcon()
	if not icon:
		return
	_nodeFragmentMilestone.visible = true
	var imgToken := "endless-boss-play/fragment/token_rong_bien.png"
	var to := hud.get_global_transform().affine_inverse() * (icon.get_global_transform() * (icon.size * 0.5))
	var from := hud.get_global_transform().affine_inverse() * (get_global_transform() * EndlessBossEntity.toView(fromPos))
	var control := Vector2((from.x + to.x) / 2, minf(from.y, to.y) - 100)
	var sprite := Sprite2D.new()
	sprite.texture = ResMgr.getTexture(imgToken)
	sprite.scale = Vector2.ONE * 0.7
	sprite.position = from
	sprite.z_index = 100
	hud.add_child(sprite)
	var t := sprite.create_tween()
	# cc.bezierTo(0.6, [from, control, to]): a cubic from the start, its first control point the start itself
	t.tween_method(func(k: float):
		sprite.position = from.bezier_interpolate(from, control, to, k), 0.0, 1.0, 0.6)
	t.tween_callback(func():
		sprite.queue_free()
		_animEarnToken(imgToken, amount, hud, to))


## "+n" with the token at pos, up 50 px and out (ActionUtils.earnItem)
func _animEarnToken(img: String, amount: int, parent: Control, pos: Vector2) -> void:
	var txt := TextWithIcon.createIconFirst("+" + str(amount), img, 30)
	parent.add_child(txt)
	txt.position = pos - Vector2(txt.getWidth() * 0.5, 15)
	var t := txt.create_tween()
	t.tween_property(txt, "position:y", txt.position.y - 50, 0.5)
	t.tween_property(txt, "modulate:a", 0.0, 0.3)
	t.tween_callback(txt.queue_free)


func _handleMonsterKilled(monster) -> void:
	var position_: Vector2 = monster.getPosition()
	var fragments: int = monster.getFragments()
	if fragments > 0:
		_playFragmentFlyingAnim(monster.getPosition(), fragments)
		_addFragments(fragments)
	_removeMonster(monster)
	monster.beCaught()
	if monster.isBoss():
		var c = monster.getConfig()
		if c.get("sound") and c.sound.get("dead"):
			Sound.playSoundEffect(c.sound.dead)
		showWaitingResult()
	else:
		var dropOrbs: Array = monster.getDropOrbs(_player.isFullHP())
		if not dropOrbs.is_empty():
			var win := EndlessBossUtils.visibleSize()
			position_.x = clampf(position_.x, 100, win.x - 100)
			position_.y = clampf(position_.y, 150, win.y - 150)
			# one orb for now
			_eatOrb(_spawnOrb(dropOrbs[0], position_))


func _removeMonster(monster) -> void:
	_monsters.erase(monster)


func _addFragments(amount: int) -> void:
	_nodeFragmentMilestone.visible = true
	_nodeFragmentMilestone.addFragments(amount)


## every phase crossed this tick gets its widget claimed
func _onBossPhaseTransition(_boss_, oldPhase: int, newPhase: int, _fragments: int) -> void:
	for p in range(maxi(0, oldPhase + 1), newPhase + 1):
		_claimFragmentWidgetForPhase(p)


func _claimFragmentWidgetForPhase(phase: int) -> void:
	if not _stageConfig or not _boss:
		return
	var phases := _bossPhases()
	if phases.is_empty():
		return
	var hpPercent := 0.0
	if phase >= phases.size():
		for p in phases:
			if float(p.get("hpPercent", 0)) < 0:
				hpPercent = float(p.hpPercent)
				break
	else:
		hpPercent = float(phases[phase].get("hpPercent", 0))
	for w in _fragmentWidgets:
		if w.getPhaseHPPercent() == hpPercent and not w.isClaimed():
			w.setClaimed(true)
			var fragments: int = w.getFragments()
			var worldCocos := fromGlobal(w.get_global_transform().origin)
			_playFragmentFlyingAnim(worldCocos, fragments)
			if fragments > 0:
				_addFragments(fragments)
			w.visible = false
			break


## a global canvas point -> the play space
func fromGlobal(globalPos: Vector2) -> Vector2:
	return EndlessBossEntity.fromView(get_global_transform().affine_inverse() * globalPos)


func _spawnNet(pos: Vector2, s: float = 0.5) -> void:
	var net := EndlessBossNet.create()
	(ui("_layoutNets") as Control).add_child(net)
	net.setPosition(pos)
	net.setImgNetScale(s)
	net.show_net(func(): EndlessBossNet.poolPut(net))


func addChildNet(net) -> void:
	if is_instance_valid(net):
		(ui("_layoutNets") as Control).add_child(net)


var _bossHpTween: Tween = null


func updateBossHP(hp: float, maxHP: float) -> void:
	var bar: Range = ui("_progressBarBossHP")
	var percent := clampf(hp / maxHP, 0, 1) if maxHP > 0 else 0.0
	if _bossHpTween:
		_bossHpTween.kill()
	_bossHpTween = bar.create_tween()
	_bossHpTween.tween_property(bar, "value", percent * bar.max_value, 0.15)
	(ui("_txtBossHP") as Label).text = MeowUtils.formatNumber(roundf(hp), 13)


## endless_boss.Orb
func _spawnOrb(orbData, pos: Vector2) -> EndlessBossOrb:
	var orb := EndlessBossOrb.create(int(orbData.get("id", 0)), int(orbData.get("type", 0)))
	(ui("_layoutOrbs") as Control).add_child(orb)
	_orbs.append(orb)
	orb.setPosition(pos)
	orb.setServerConfig(_buffData.getOrbBuff(int(orbData.get("type", 0))).getConfig())
	Sound.playSoundEffect(SoundEffects.endless_boss_orb_fly)
	return orb


func _eatOrb(orb) -> void:
	var orbType: int = orb.getType()
	var isOverflowSkillActive := _buffData.increaseOrbBuff(orbType)
	var orbData = _buffData.getOrbBuff(orbType)
	var isFullHP := _player.isFullHP()
	_player.applyBuffImmediately(orbData)
	_syncHudOrbs()
	orb.runEffectEat(_player)
	var stage := EndlessBossData.TutorialStage.POWER_UP
	if not _manager.stageIsFinished(stage):
		_curOrbForTut = orb
		_manager.playTutorial(stage)
	if _skillManager:
		_skillManager.syncBuff()
	if orbType == ProtoEnum.endless_boss.OrbType.OrbV2Defense and isFullHP:
		isOverflowSkillActive = true
	if isOverflowSkillActive:
		_activeOrbOverflowSkill(orbType)


func _activeOrbOverflowSkill(orbType: int) -> void:
	var orbConfig = EndlessBossConfig.EBOrb.getConfig(orbType)
	var T := ProtoEnum.endless_boss.OrbOverflowSkillType
	var skillType: int = int(orbConfig.get("overflowSkillType", T.None)) if orbConfig else T.None
	if _skillManager and skillType != T.None:
		if _skillManager.activeSkill(skillType, _player, self):
			var orbHud = _getOrbHud(orbType)
			if orbHud:
				var sc = EndlessBossConfig.EBOrbOverflowSkill.getConfig(skillType)
				orbHud.onOverflowActive(float(sc.duration) if sc else 0.0)
			if _player:
				_player.activeSkill(skillType)
			_pushActionActiveOrbOverflowSkill(skillType)


func _syncHudOrbs() -> void:
	for orb in _gridViewHudOrbs.getCells() + _layoutPause.getOrbCells():
		var b = _buffData.getOrbBuff(orb.getType())
		if b:
			orb.setBuffData(b)


func _getOrbHud(orbType: int):
	for orb in _gridViewHudOrbs.getCells():
		if orb.getType() == orbType:
			return orb
	return null


## an overflow skill broke early (shield gone): the HUD countdown is cleared
func onOverflowSkillBreak(skillType: int) -> void:
	for orb in _gridViewHudOrbs.getCells():
		var c = EndlessBossConfig.EBOrb.getConfig(orb.getType())
		if c and int(c.get("overflowSkillType", 0)) == skillType:
			orb.onOverflowInactive()
			break


func _onBulletGroupCollisionWithPlayer(group) -> bool:
	if not _player.canBeHit():
		return false
	Sound.playSoundEffect(SoundEffects.hit)
	var isCritical := getIsCritical(group.getFrom())
	_player.beHit(group.getTotalDamage(isCritical), isCritical)
	_pushActionBulletHitPlayer(group)
	for b in group.getBullets():
		_spawnNet(b.getPosition())
	group.hit()
	group.onHitPlayer()
	# LinearStream: out of the collisions, shown until its lifetime ends
	if group.getType() == ProtoEnum.endless_boss.BulletType.BulletLinearStream:
		_expiredBulletGroups.append(group)
	return true


func _onMonsterCollisionWithPlayer(monster) -> void:
	if not _player.canBeHit():
		return
	var isCritical := getIsCritical(monster.getType())
	_player.beHit(monster.getDamage(isCritical), isCritical)
	_pushActionMonsterHitPlayer(monster, isCritical)
	_spawnNet(_player.getPosition())


# ──────────────────────── actions ────────────────────────

func _pushAllPositions() -> void:
	for monster in _monsters:
		if is_instance_valid(monster):
			_checkPushActionMonsterMove(monster)
	_checkPushActionPlayerMove()
	for g in _bulletGroups:
		_checkPushActionBulletMove(g)
	# Skill02 skipped (deterministic), the bounce bullets pushed
	for g in _skillBulletGroups:
		if g.getType() == ProtoEnum.endless_boss.BulletType.BulletBounce:
			_checkPushActionBulletMove(g)


func _checkPushActionMonsterMove(monster) -> void:
	var id: int = monster.getID()
	if not _pushedActionMonsterMove.has(id):
		_pushedActionMonsterMove[id] = true
		if monster.hasBullets():
			_checkPushActionPlayerMove()
		_pushActionMonsterMove(monster)


func _checkPushActionPlayerMove() -> void:
	if not _pushedActionPlayerMove:
		_pushedActionPlayerMove = true
		_pushActionPlayerMove()


func _checkPushActionBulletMove(group) -> void:
	if EndlessBossConfig.EBBullet.isIgnoreCreateAndUpdate(group.getType()):
		return
	var id: int = group.getID()
	if not _pushedActionBulletMove.has(id):
		_pushedActionBulletMove[id] = true
		_pushActionBulletMove(group)


func _pushActionMonsterMove(monster) -> void:
	var pos = monster.getPosition()
	if pos == null:
		push_warning(LOGTAG + " <_pushActionMonsterMove> pos is null")
		return
	pushAction({monsterMove = {monsterID = monster.getID(),
		position = EndlessBossUtils.getProtoPositionFromScreenPos(pos, monster.getOrbitRotation()),
		positionIdx = maxi(0, monster.getCurrentOrbitIndex()),
		positionDTime = int(roundf(monster.getFollowingOrbitTime() * 1000))}})


func _pushActionPlayerMove() -> void:
	var monster = _player.getMonsterPointedTo()
	if monster and not monster.isDead():
		_checkPushActionMonsterMove(monster)
	pushAction({playerMove = {position = EndlessBossUtils.getProtoPositionFromScreenPos(_player.getPosition(), _player.getOrbitRotation()),
		monsterID = monster.getID() if monster else -1}})


func _pushActionBulletMove(group) -> void:
	pushAction({bulletMove = {bulletGroup = group.createProtobuf()}})


func _pushActionPlayerFire(group) -> void:
	pushAction({playerFire = {bulletGroup = group.createProtobuf()}})


func _pushActionMonsterFire(monster, group) -> void:
	pushAction({monsterFire = {bulletGroup = group.createProtobuf(), monsterID = monster.getID()}})


func _pushActionMonsterFireMulti(monster, groups: Array) -> void:
	pushAction({monsterFireMulti = {bulletGroups = groups.map(func(g): return g.createProtobuf()), monsterID = monster.getID()}})


func _pushActionMonsterHitPlayer(monster, isCritical: bool) -> void:
	_checkPushActionMonsterMove(monster)
	_checkPushActionPlayerMove()
	pushAction({monsterHitPlayer = {monsterID = monster.getID(), isCritical = isCritical}})


func _pushActionBulletHitMonster(group, monster) -> void:
	_checkPushActionBulletMove(group)
	_checkPushActionMonsterMove(monster)
	pushAction({bulletHitMonster = {bulletGroupID = group.getID(), monsterID = monster.getID(), isCritical = group.isCritical()}})


func _pushActionBulletHitPlayer(group) -> void:
	_checkPushActionBulletMove(group)
	_checkPushActionPlayerMove()
	pushAction({bulletHitPlayer = {bulletGroupID = group.getID(), isCritical = group.isCritical()}})


func _pushActionBulletOutMap(group) -> void:
	pushAction({bulletOutMap = {bulletGroupID = group.getID()}})


func _pushActionActiveOrbOverflowSkill(type: int) -> void:
	pushAction({overflowSkillActive = {skillType = type}})


## endless_boss.ActionDetail (id = the next action id), normalized like the bytes the server decodes
func pushAction(action) -> void:
	if action == null:
		return
	_actionID += 1
	action["id"] = _actionID
	_curActions.append(EndlessBossUtils.normalizeProto(action))


func _checkSendTimestamps(isForceSend: bool = false) -> void:
	var cur := getCurTimestamp()
	if not _curActions.is_empty():
		_actionTimestamps.append({timestamp = cur, actions = _curActions})
		_curActions = []
	if not isForceSend and not _canSendTimestamps(cur):
		return
	_lastSendTimestamps = cur
	if not _actionTimestamps.is_empty():
		_network.sendTimestampsRequest(_actionTimestamps)
		_actionTimestamps = []


func _canSendTimestamps(cur = null) -> bool:
	if cur == null:
		cur = getCurTimestamp()
	return _endedGame or cur - _lastSendTimestamps >= SEND_TIMESTAMP_INTERVAL


func _sendPlayResultRequest(resultType: int) -> void:
	_network.sendPlayResultRequest(resultType, getCurTimestamp())


# ──────────────────────── EndlessBossPlayLayerSkill ────────────────────────

func _initPlayerSkillManager() -> void:
	_skillManager = EndlessBossPlayerSkillManager.new()


func clearSkills() -> void:
	if _skillManager:
		_skillManager.clear()
		_skillManager = null


func _updatePlayerSkills(dt: float) -> void:
	if _skillManager:
		_skillManager.update(dt)


## (debug path drawing off)
func getDrawPath(): return null
func drawMovingPath(_points: Array) -> void: pass
func clearMovingPath() -> void: pass
