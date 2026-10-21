## EndlessBossHomeTab — ported from src/game/endless-boss/view/home/EndlessBossHomeTab.js
## The "play" tab: my avatar / name / id / power, the map (background, wave, boss + island spines, "map - scenario",
## recommended power), play button with the energy cost and the "in progress" tooltip, the win streak panel and its
## callout, the forge icon on the left.
## TODO(GĐ6): the cheat tool (EndlessBossHomeCheat)
## TODO(GĐ3): HUD avatar frame (ItemConfig.getEndlessBossAvatarFrame)
class_name EndlessBossHomeTab
extends EndlessBossTab

const MAPS := {
	1: {name = "txt_endless_boss_map_01", bgr = Res.background_endless_boss_lobby_1,
		spine_boss = Res.spine_endless_boss_lobby_boss_octopus, spine_boss_scale = 0.5,
		show_sound = SoundEffects.endless_boss_boss_octopus_dead},
	2: {name = "txt_endless_boss_map_02", bgr = Res.background_endless_boss_lobby_2,
		spine_boss = Res.spine_endless_boss_lobby_boss_arlong, spine_boss_scale = 0.7,
		show_sound = SoundEffects.endless_boss_boss_arlong_dead},
	3: {name = "txt_endless_boss_map_03", bgr = Res.background_endless_boss_lobby_3,
		spine_boss = Res.spine_endless_boss_lobby_boss3, spine_boss_scale = 0.7,
		show_sound = SoundEffects.endless_boss_boss_arlong_dead},
}

var _manager: EndlessBossManager = null
var _data: EndlessBossData = null
var _inventory: EndlessBossInventoryData = null
var _network: EndlessBossNetworkHandler = null
var _cacheMapID := 0
var _streakCalloutToggle := false
var _spineWave: EventSpine = null
var _spineBoss: EventSpine = null
var _spineMapIcon: EventSpine = null
var _gridViewLeft: GridView = null
var _btnPayment: EndlessBossPaymentIcon = null
var _userAvatar: Avatar = null
var _txtBtnPlayCost: TextWithIcon = null
var _txtBtnQuickPlayCost: TextWithIcon = null
var _streakBuffTexts: Array = []
var _playTooltipY = null


static func create() -> EndlessBossHomeTab:
	var t := EndlessBossHomeTab.new()
	t.syncAllChild(Ccs.EndlessBossHomeTab)
	t._init_tab()
	return t


func _init_tab() -> void:
	_manager = EndlessBossManager.getInstance()
	_data = _manager.getData()
	_inventory = _data.getInventory()
	_inventory.updateStats(false)
	_network = _manager.getNetwork()
	_streakBuffTexts = [ui("_txtPearlStreakBuff"), ui("_txtFlameStreakBuff")]
	_initAvatar()
	_initUserInfo()
	_initGridViewRight()
	_reloadPower()
	_reloadStreak()
	_initEvents()


## the map title block moves down with the extra screen height
func _adjust() -> void:
	var dH := size.y - 1136
	(ui("_nodeMapSuggest") as Control).position.y -= dH * 0.4


func _ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_adjust()
	_initEnergyCost()  # the labels have their layout now
	_updatePlayInProgress()
	_gridViewLeft.position = Vector2(10 - _gridViewLeft.getMargin(), (ui("_root") as Control).size.y * (1 - 0.67))
	_updateMapInfo()


func _initAvatar() -> void:
	var img: Control = ui("_imgUserAvatar")
	var me := LobbyModule.getInstance().getMyUserInfo()
	_userAvatar = Avatar.create(str(me.get("avatar", "")), Avatar.AVATAR_TYPE_SQUARE)
	_userAvatar.setUserID(UserData.currentUserId, true)
	img.add_child(_userAvatar)
	var half := img.size * img.scale * 0.5
	_userAvatar.position = half
	_userAvatar.adaptWithSize(half.x * 2, half.y * 2)


func _initUserInfo() -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	(ui("_txtUserName") as Label).text = str(me.get("displayName", me.get("userName", "")))
	(ui("_txtUserID") as Label).text = "ID: " + str(UserData.currentUserId)


## a new map: wave once, the boss and the island spines again, then the entry animation
func _updateMapInfo() -> void:
	var prevMapID := _cacheMapID
	_reloadScenario()
	if prevMapID == _cacheMapID:
		return
	var config = MAPS.get(_data.getCurrentMapID())
	var bgr: Control = ui("_bgr")
	var nodeMapIcon: Control = ui("_nodeMapIcon")
	if not is_instance_valid(_spineWave):
		_spineWave = EventSpine.create(Res.spine_endless_boss_lobby_wave, "animation", true)
		bgr.add_child(_spineWave)
		_spineWave.position = bgr.size * 0.5
	if is_instance_valid(_spineBoss):
		_spineBoss.queue_free()
	_spineBoss = EventSpine.create(config.spine_boss if config else Res.spine_endless_boss_lobby_boss_octopus)
	_spineBoss.z_index = 1
	nodeMapIcon.add_child(_spineBoss)
	_spineBoss.position = Vector2(0, 100)
	_spineBoss.scale = Vector2.ONE * (config.spine_boss_scale if config else 0.5)
	_spineBoss.visible = false
	if not is_instance_valid(_spineMapIcon):
		_spineMapIcon = EventSpine.create(Res.spine_endless_boss_lobby_land, "idle", true)
		_spineMapIcon.z_index = 2
		nodeMapIcon.add_child(_spineMapIcon)
		_spineMapIcon.position = Vector2(0, 150)
		_spineMapIcon.scale = Vector2.ONE * 0.5
	playEnterAnimation(0.5)


func playEnterAnimation(delay: float = 0) -> void:
	get_tree().create_timer(delay).timeout.connect(func():
		if not is_instance_valid(self):
			return
		startSpineBoss(_spineBoss)
		_spineMapIcon.visible = true
		_spineMapIcon.setAnimation(0, "start", false)
		_spineMapIcon.setCompleteListener(func(a):
			if a == "start":
				_spineMapIcon.setAnimation(0, "idle", true))
		var config = MAPS.get(_data.getCurrentMapID())
		Sound.playSoundEffect(config.show_sound if config else SoundEffects.endless_boss_boss_octopus_dead))


func startSpineBoss(spine: EventSpine) -> void:
	var config = MAPS.get(_data.getCurrentMapID())
	var spineBoss: String = config.spine_boss if config else Res.spine_endless_boss_lobby_boss_octopus
	match spineBoss:
		Res.spine_endless_boss_lobby_boss_octopus:
			spine.visible = true
			spine.setAnimation(0, "start", false)
			spine.setCompleteListener(func(a):
				if a == "start":
					spine.setAnimation(0, "idle", true)
					_checkStartTutorial())
		Res.spine_endless_boss_lobby_boss_arlong:
			# dashes down from the top of the screen
			spine.visible = true
			var parent := spine.get_parent() as CanvasItem
			spine.position.y = (parent.get_global_transform().affine_inverse() * Vector2.ZERO).y
			spine.setAnimation(0, "skill_step2_dash", true)
			var t := spine.create_tween()
			t.tween_property(spine, "position:y", 100.0, 0.25)
			t.tween_callback(func(): spine.setAnimation(0, "skill_step3", false))
			spine.setCompleteListener(func(a):
				if a == "skill_step3":
					spine.setAnimation(0, "idle", true)
					_checkStartTutorial())
		Res.spine_endless_boss_lobby_boss3:
			spine.visible = true
			spine.setSkin("lv3")
			spine.position.y = 0
			spine.scale = Vector2.ONE * 0.1
			spine.modulate.a = 0
			var t := spine.create_tween()
			t.tween_interval(0.1)  # the island first
			t.tween_callback(func(): spine.setAnimation(0, "idle", true))
			t.tween_property(spine, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(spine, "modulate:a", 1.0, 0.2)
			t.tween_callback(func(): _runSequence(spine, ["skill_step1", "skill_step1_charge", "skill_step1_charge", "idle"]))
			var water := EventSpine.create(Res.spine_endless_boss_lobby_fx_water_splash, "animation", true)
			water.z_index = 1
			(ui("_nodeMapIcon") as Control).add_child(water)
			water.scale = Vector2.ONE * 0.5
			water.position = Vector2(0, 45)


## ck.Spine.runAnimationSequence(names, loop, callback): one after the other, forever; callback after the first round
func _runSequence(spine: EventSpine, names: Array) -> void:
	var idx := [0]
	var fired := [false]
	spine.setAnimation(0, names[0], false)
	spine.setCompleteListener(func(_a):
		idx[0] = (idx[0] + 1) % names.size()
		if idx[0] == 0 and not fired[0]:
			fired[0] = true
			_checkStartTutorial()
		spine.setAnimation(0, names[idx[0]], false))


func _initEnergyCost() -> void:
	var strEnergyCost := MeowUtils.formatNumber(_inventory.getEnergyData().getEnergyCostToPlay(), 13)
	(ui("_txtBtnPlayCost") as Label).text = strEnergyCost
	(ui("_txtBtnQuickPlayCost") as Label).text = strEnergyCost
	_txtBtnPlayCost = EndlessBossUi.textWithIconFromLabel(ui("_txtBtnPlayCost"), EndlessBossUtils.getEnergyImgPath())
	EndlessBossUi.fitIconHeight(_txtBtnPlayCost)
	_txtBtnQuickPlayCost = EndlessBossUi.textWithIconFromLabel(ui("_txtBtnQuickPlayCost"), EndlessBossUtils.getEnergyImgPath())
	EndlessBossUi.fitIconHeight(_txtBtnQuickPlayCost)


func _updatePlayInProgress() -> void:
	if not _txtBtnPlayCost:
		return
	var tip: Control = ui("_imgPlayTooltip")
	EndlessBossUi.stopMoveUpDown(tip)
	if _playTooltipY == null:
		_playTooltipY = tip.position.y
	tip.position.y = _playTooltipY
	if _data.isPlayInProgress():
		tip.visible = true
		(ui("_imgBtnQuickPlay") as Control).visible = false
		_txtBtnPlayCost.visible = false
		EndlessBossUi.moveUpDownForever(tip, 1.0, 10)
	else:
		tip.visible = false
		_txtBtnPlayCost.visible = true


## the forge icon in a one-column grid on the left
func _initGridViewRight() -> void:
	var margin := 25.0
	var root: Control = ui("_root")
	_gridViewLeft = GridView.create(1)
	_gridViewLeft.setMargin(margin)
	root.add_child(_gridViewLeft)
	_gridViewLeft.position = Vector2(10 - margin, root.size.y * (1 - 0.67))
	_btnPayment = EndlessBossPaymentIcon.create(0.7, "EndlessBossPaymentShow_Home")
	EndlessBossUi.setGridCells(_gridViewLeft, [_btnPayment])


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_imgBtnPlay"), _onBtnPlayPressed)
	(ui("_btnTool") as Control).visible = false
	GameUtils.initPressableWidget(ui("_imgStreakIcon"), onStreakCalloutToggle)
	var pnl: Control = ui("_pnlStreak")
	pnl.mouse_filter = Control.MOUSE_FILTER_STOP
	pnl.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			onStreakCalloutToggle())


## the introduction tutorial keeps the layer untouchable until the boss shows
func setEndlessBossLayer(layer) -> void:
	super(layer)
	if not _manager.stageIsFinished(EndlessBossData.TutorialStage.INTRODUCTION):
		layer.setEnabledNoTouching(true)


func setSelected(isSelected: bool) -> void:
	super(isSelected)
	if isSelected:
		reloadAll()


func reloadAll() -> void:
	if is_inside_tree():
		_updateMapInfo()
	_reloadPower()
	_reloadStreak()


func _reloadScenario() -> void:
	var mapID := _data.getCurrentMapID()
	_cacheMapID = mapID
	var config = MAPS.get(mapID)
	if config == null:
		return
	var mapName: String = Localization.text(config.name) + " - " + Localization.text("txt_endless_boss_scenario")
	mapName = mapName.replace("{scenario}", "%02d" % _data.getCurrentScenarioID())
	(ui("_txtMap") as Label).text = mapName
	UIUtils.loadTexture(ui("_bgr"), config.bgr)
	(ui("_txtSuggestPower") as Label).text = MeowUtils.formatNumber(_data.getScenarioRecommendedPower(), 13)


func _reloadPower() -> void:
	(ui("_txtUserPower") as Label).text = MeowUtils.formatNumber(_inventory.getTotalPower(), 13)


## endless_boss.StreakInfo: the bonus of today, the state line and icon
func _reloadStreak() -> void:
	var streakInfo = _data.getStreakInfo()
	var pnl: Control = ui("_pnlStreak")
	if not streakInfo:
		pnl.visible = false
		return
	pnl.visible = true
	var currentDay: int = streakInfo.currentDay
	var dayInfo = getStreakTodayInfo(streakInfo.streakDays, currentDay)
	var nextInfo = getStreakNextInfo(streakInfo.streakDays, currentDay)
	var buffValue: float = dayInfo.multiplier * 100 - 100 if dayInfo else 0.0
	for t in _streakBuffTexts:
		(t as Label).text = "+" + _num(buffValue) + "%"
	(ui("_txtStreakDay") as Label).text = str(currentDay)
	var S := ProtoEnum.endless_boss.StreakState
	var T := ProtoEnum.endless_boss.StreakTodayStatus
	var info := ""
	var icon := "endless-boss-lobby/icon_fire_streak.png"
	if streakInfo.todayStatus == T.Played:
		var tomorrow: float = (nextInfo.multiplier * 100 if nextInfo and nextInfo.day - currentDay == 1 else dayInfo.multiplier * 100) - 100
		info = Localization.text("txt_endless_boss_streak_comeback_tomorrow").replace("{value}", _num(tomorrow) + "%")
	elif streakInfo.state == S.Broken:
		info = Localization.text("txt_endless_boss_streak_broken")
		icon = "endless-boss-lobby/icon_fire_streak_freeze.png"
	elif streakInfo.state == S.Alive:
		var value: float = dayInfo.multiplier * 100 - 100 if dayInfo else 0.0
		if value > 0:
			info = Localization.text("txt_endless_boss_streak_play_now").replace("{value}", _num(value) + "%")
		else:
			info = Localization.text("txt_endless_boss_streak_note")
		icon = "endless-boss-lobby/icon_fire_streak_waiting.png"
	(ui("_txtStreakInfo") as Label).text = info
	UIUtils.loadTexture(ui("_imgStreakIcon"), icon)
	playAction("streakCalloutInit")


## JS number -> string (no trailing .0)
static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))


func onStreakCalloutToggle() -> void:
	_streakCalloutToggle = not _streakCalloutToggle
	if _streakCalloutToggle:
		(ui("_streakCallout") as CanvasItem).modulate.a = 1
		playAction("streakCalloutPopIn")
	else:
		playAction("streakCalloutPopOut")


## StreakDay with the biggest day <= currentDay
func getStreakTodayInfo(streakDays: Array, currentDay: int):
	var info = null
	for d in streakDays:
		if d and d.day <= currentDay and (info == null or d.day >= info.day):
			info = d
	return info


## StreakDay with the smallest day > currentDay
func getStreakNextInfo(streakDays: Array, currentDay: int):
	var info = null
	for d in streakDays:
		if d and d.day > currentDay and (info == null or d.day < info.day):
			info = d
	return info


func getBtnPlay() -> Control: return ui("_imgBtnPlay")


func _onBtnPlayPressed() -> void:
	_manager.play()


func onPlayLayerExit() -> void:
	_updatePlayInProgress()
	_updateMapInfo()


## once per login after a lost / timed out play
func checkShowStrongerPopup(resultType: int) -> void:
	var playLayer = _manager.getPlayLayer()
	if playLayer and playLayer.visible:
		return
	var R := ProtoEnum.endless_boss.PlayResultType
	if not resultType in [R.PlayResultTypeLose, R.PlayResultTypeTimeRunOut]:
		return
	var popupType: int = EndlessBossData.PopupType.Stronger
	if not _data.hasShownPopup(popupType):
		_data.addShownPopup(popupType)
		EndlessBossStrongerPopup.showPopup(self)


func _checkStartTutorial() -> void:
	var stage: int = EndlessBossData.TutorialStage.INTRODUCTION
	if not _manager.stageIsFinished(stage):
		_manager.playTutorial(stage)
		if _endlessBossLayer:
			_endlessBossLayer.setEnabledNoTouching(false)
