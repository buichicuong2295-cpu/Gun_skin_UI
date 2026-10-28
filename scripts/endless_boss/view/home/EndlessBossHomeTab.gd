## EndlessBossHomeTab — ported from src/game/endless-boss/view/home/EndlessBossHomeTab.js
## The "play" tab: my avatar / name / id / power, the map (background, wave, boss + island spines, "scenario - map"),
## play button with the energy cost and the "in progress" tooltip, the "map gifts" bar (the rewards of the next map +
## the streak panel), the ascension progress bar (EndlessBossMapProgress, tap the chest = its gifts), the boss offer
## icon on the left (while an offer is active). Back from a play: the rewards fly, then the ascension milestones
## granted meanwhile play one by one (the bar slides to the milestone, the chest shakes, the "cleared" popup, its gifts
## fly), then the new offer popup (lose / time out), then the stronger popup.
## _btnTool (non-live only) opens EndlessBossHomeCheat.
## My avatar takes my HUD's getEndlessBossAvatarFrame.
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
## EndlessBossHomeTab.MAP_REWARDS: the cells shrink to fit _imgMapRewardsFrame
const MAP_REWARDS := {CELL_WIDTH = 50, GRID_MARGIN = 10}

var _cacheMapID := 0
var _spineWave: EventSpine = null
var _spineBoss: EventSpine = null
var _spineMapIcon: EventSpine = null
var _gridViewLeft: GridView = null
var _gridViewMapRewards: GridView = null
var _mapRewardsHint: ItemHintDelegate = null
var _mapChestHint: ItemHint = null
var _streakPanel: EndlessBossStreakPanel = null
var _mapProgress: EndlessBossMapProgress = null
var _userAvatar: Avatar = null
var _txtBtnPlayCost: TextWithIcon = null
var _txtBtnQuickPlayCost: TextWithIcon = null
var _playTooltipY = null
## called once playAscensionProgress() played it all
var _onAscensionProgressDone: Callable = Callable()
## the bar reached the current map; waiting for the milestone gifts to land before _onAscensionProgressDone
var _isAscensionProgressSlid := false
## the milestone gift flights running
var _flyingMilestoneRewards := 0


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
	_streakPanel = EndlessBossStreakPanel.adoptFrom(ui("_streakPanel"))
	_mapProgress = EndlessBossMapProgress.adoptFrom(ui("_mapProgress"))
	(ui("_imgInventory") as CanvasItem).modulate.a = 0
	_initAvatar()
	_initUserInfo()
	_initGridViewRight()
	_initMapRewards()
	_reloadPower()
	_reloadStreak()
	_initEvents()


## the map title block moves down with the extra screen height
func _adjust() -> void:
	var dH := size.y - 1136
	(ui("_nodeMapSuggest") as Control).position.y -= dH * 0.4
	(ui("_txtMap") as Control).position.y -= dH * 0.4


func _ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_adjust()
	_initEnergyCost()  # the labels have their layout now
	_updatePlayInProgress()
	_placeGridViewLeft()
	_updateMapInfo()
	_reloadMapRewards()
	_mapProgress.reload()


func _initAvatar() -> void:
	var img: Control = ui("_imgUserAvatar")
	var me := LobbyModule.getInstance().getMyUserInfo()
	var hud := ItemSet.getMine().getHUD()
	var border := Avatar.getEndlessBossAvatarFrame(hud.getId()) if hud else ""
	_userAvatar = Avatar.create(str(me.get("avatar", "")), Avatar.AVATAR_TYPE_SQUARE, border)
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
	if not _data.getScenarioInfo():
		return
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
	nodeMapIcon.add_child(_spineBoss)
	# (sibling order, not z_index: a z_index lifts the spines over the map gifts bar drawn after the map)
	EventUiUtils.setLocalZOrder(_spineBoss, 1)
	_spineBoss.position = Vector2(0, 100)
	_spineBoss.scale = Vector2.ONE * (config.spine_boss_scale if config else 0.5)
	_spineBoss.visible = false
	if not is_instance_valid(_spineMapIcon):
		_spineMapIcon = EventSpine.create(Res.spine_endless_boss_lobby_land, "idle", true)
		nodeMapIcon.add_child(_spineMapIcon)
		EventUiUtils.setLocalZOrder(_spineMapIcon, 2)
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
			(ui("_nodeMapIcon") as Control).add_child(water)
			EventUiUtils.setLocalZOrder(water, 1)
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


## the offer icon in a one-column grid on the left
func _initGridViewRight() -> void:
	var margin := 25.0
	var root: Control = ui("_root")
	_gridViewLeft = GridView.create(1)
	_gridViewLeft.setMargin(margin)
	root.add_child(_gridViewLeft)
	_reloadOfferIcon()


## anchor (0, 1) at (10 - margin, root.height * 0.67) (Cocos). GridView keeps its centre when its cells change: placed
## again after each setCells (an offer coming / expiring moved the icon by half its size)
func _placeGridViewLeft() -> void:
	var root: Control = ui("_root")
	_gridViewLeft.position = Vector2(10 - _gridViewLeft.getMargin(), root.size.y * (1 - 0.67))


## the offer icon only while an offer is valid; expired -> out of the grid
func _reloadOfferIcon(_d = null) -> void:
	if not is_instance_valid(_gridViewLeft):
		return
	var offer = _manager.getOffer()
	if offer == null:
		_gridViewLeft.setCells([], true)
		_placeGridViewLeft()
		return
	var offerIcon := EndlessBossOfferIcon.create(offer)
	offerIcon.setExpiredCallback(func(_icon = null): _reloadOfferIcon())
	EndlessBossUi.setGridCells(_gridViewLeft, [offerIcon])
	_placeGridViewLeft()


func getOfferIcon() -> EndlessBossOfferIcon:
	for c in _gridViewLeft.getCells():
		if c is EndlessBossOfferIcon and is_instance_valid(c) and not c.is_queued_for_deletion():
			return c
	return null


## the "map gifts" grid of the next map
func _initMapRewards() -> void:
	_gridViewMapRewards = GridView.create()
	_gridViewMapRewards.setMargin(MAP_REWARDS.GRID_MARGIN)
	(ui("_nodeMapRewardsGrid") as Control).add_child(_gridViewMapRewards)
	_mapRewardsHint = ItemHintDelegate.new(self)


## filled again from ScenarioInfo.mapRewards; an old server without the field -> empty: the frame / title hidden,
## the streak panel alone (centred)
func _reloadMapRewards() -> void:
	var rewards := _data.getMapRewards()
	var hasRewards := not rewards.is_empty()
	var bar: Control = ui("_imgMapRewardsBar")
	(ui("_imgMapRewardsFrame") as Control).visible = hasRewards
	(ui("_txtMapRewardsTitle") as Control).visible = hasRewards
	if not hasRewards:
		EventUiUtils.setX(_streakPanel, bar.size.x * 0.5)
		_gridViewMapRewards.clear()
		return
	EventUiUtils.setX(_streakPanel, bar.size.x * 0.22)
	var cells := []
	for reward in rewards:
		var cell := ItemCell.createWithData(reward)
		cell.setItemSize(Vector2(MAP_REWARDS.CELL_WIDTH, MAP_REWARDS.CELL_WIDTH))
		var itemId: int = reward.getID()
		cell.setItemTouchCallback(true, func(sender: Control, _type: int):
			_mapRewardsHint.showItemHintAtNode(itemId, 5, sender, 30))
		var txtAmount := cell.getTxtAmount()
		Utility.setTextColor(txtAmount, Color("#FFFF00"))
		Utility.setOutline(txtAmount, Color.BLACK, 2)
		cells.append(cell)
	_gridViewMapRewards.setMaxColumn(cells.size())
	_gridViewMapRewards.setCells(cells, true)  # (anchor 0.5, 0.5 on the grid node: GridView keeps its centre)


## the gifts of the next milestone; a tap again on the chest closes the hint (not reopened)
func _onMapChestPressed() -> void:
	var rewards := _data.getNextMilestoneRewards()
	if rewards.is_empty():
		return
	var hint := _getMapChestHint()
	if hint._isShown or hint._isHiding or hint.visible:
		hint.hide_hint()
		return
	var box := _mapProgress.getMapChest().get_global_rect()
	# Cocos (box.x + width / 2, box.y + 10): 10 px above the bottom of the chest
	var p := get_global_transform().affine_inverse() * Vector2(box.position.x + box.size.x * 0.5, box.end.y - 10)
	hint.position = p
	var title := Localization.text("txt_endless_boss_scenario").replace("{scenario}", str(_data.getNextMilestoneMap()))
	hint.showGifts(title, rewards, 5)


func _getMapChestHint() -> ItemHint:
	if not is_instance_valid(_mapChestHint):
		_mapChestHint = ItemHint.create()
		_mapChestHint.visible = false
		add_child(_mapChestHint)
	return _mapChestHint


## the milestones granted in the last plays, oldest first: the bar slides to the map of the milestone -> the
## "claim" popup -> the next one. Queue empty: the bar slides to the current map
func _playAscensionMilestones() -> void:
	var milestone: EndlessBossData.AscensionMilestone = _data.shiftAscensionMilestone() if _data.isInAscensionLoop() else null
	if milestone == null:
		_manager.setPlayingAscensionMilestones(false)
		# milestones not played (e.g. no longer in the ascension) -> the held currencies released, the HUD real again
		if _data.hasReservedAscensionCurrencies():
			_data.clearReservedAscensionCurrencies()
			if _endlessBossLayer:
				_endlessBossLayer.updateCurrencies(true)
		# the bar slides along with the last milestone gifts flying; both done -> the replay is done
		_mapProgress.reload(true, func():
			_isAscensionProgressSlid = true
			_checkAscensionProgressDone())
		return
	_manager.setPlayingAscensionMilestones(true)
	_mapProgress.playMilestone(milestone, func(): _showAscensionMilestonePopup(milestone))


func _showAscensionMilestonePopup(milestone: EndlessBossData.AscensionMilestone) -> void:
	var displayRewards := _buildMilestoneDisplayRewards(milestone)
	var popup := EndlessBossAscensionMilestonePopup.showPopup(_endlessBossLayer if _endlessBossLayer else self,
		milestone.loop, milestone.map, displayRewards)
	# the gifts fly on the claim tap, the bar waits for the popup to be gone (else it runs hidden behind it)
	popup.setCloseCallback(func():
		if is_instance_valid(self):
			_claimAscensionMilestone(milestone, displayRewards))
	popup.setHideDoneCallback(func():
		if is_instance_valid(self):
			_playAscensionMilestones())


## the gifts of the milestone popup: the blind boxes resolved are replaced by what is inside (no blind box popup);
## a box without its response yet (rare) still shows the box icon
func _buildMilestoneDisplayRewards(milestone: EndlessBossData.AscensionMilestone) -> Array:
	var boxQueue := milestone.blindBoxes.duplicate()
	var result := []
	for gift in milestone.rewards:
		if not _isBlindBox(gift):
			result.append(gift)
			continue
		for i in int(gift.getAmount()):
			var box = boxQueue.pop_front() if not boxQueue.is_empty() else null
			if box and box.rewards != null:
				result.append_array(box.rewards)
			else:
				result.append(gift)
	return result


## displayRewards fly to the HUD (no blind box popup). The boxes without a response now leave the waiting list
## (a late response goes the normal way)
func _claimAscensionMilestone(milestone: EndlessBossData.AscensionMilestone, displayRewards: Array) -> void:
	_flyingMilestoneRewards += 1
	var items := displayRewards.filter(func(gift): return not _isBlindBox(gift))
	if _endlessBossLayer:
		_endlessBossLayer.animCollectItems(null, items, ui("_imgInventory"), self, func():
			if not is_instance_valid(self):
				return
			_flyingMilestoneRewards -= 1
			_checkAscensionProgressDone(),
			func(itemID: int, amount: float): _data.releaseAscensionCurrency(itemID, amount))
	else:
		_flyingMilestoneRewards -= 1
	for box in milestone.blindBoxes:
		if box.rewards == null:
			_data.abandonAscensionBlindBox(box)


func _isBlindBox(gift) -> bool:
	return ItemsManager.getInstance().checkItemGroup(gift.getID(), ItemConstants.GROUP.BLIND_BOX)


func getImgInventory() -> Control: return ui("_imgInventory")
func getMapProgress() -> EndlessBossMapProgress: return _mapProgress
func getStreakPanel() -> EndlessBossStreakPanel: return _streakPanel
func getMapRewardsGrid() -> GridView: return _gridViewMapRewards
func getMapChestHint() -> ItemHint: return _mapChestHint


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_imgBtnPlay"), _onBtnPlayPressed)
	(ui("_btnTool") as Control).visible = not GC.isLive()
	GameUtils.initPressableWidget(ui("_btnTool"), _onBtnToolPressed)
	_streakPanel.setCalloutEnabled(true)
	GameUtils.initPressableWidget(_mapProgress.getMapChest(), _onMapChestPressed)
	# the boss offer from the server (a new list, paid) -> the icon drawn again; bound to the node
	EventBus.addListenerToNode(self, EndlessBossManager.OFFER_UPDATED_EVENT, _reloadOfferIcon)


func _onBtnToolPressed() -> void:
	var popup := EndlessBossHomeCheat.create()
	add_child(popup)
	popup.show_popup()


## the introduction tutorial keeps the layer untouchable until the boss shows
func setEndlessBossLayer(layer) -> void:
	super(layer)
	if not _manager.stageIsFinished(EndlessBossData.TutorialStage.INTRODUCTION):
		layer.setEnabledNoTouching(true)


func setSelected(isSelected: bool) -> void:
	super(isSelected)
	if isSelected:
		reloadAll()
		# the offer is active 24 h: reopening the app / the lobby must get the running contract too
		_manager.requestOffer()


func reloadAll() -> void:
	# relogin / reconnect: initOnLogin() cleared the scenario, the server has not sent it again yet
	if not _data.getScenarioInfo():
		return
	if is_inside_tree():
		_updateMapInfo()
	_reloadPower()
	_reloadStreak()
	if is_inside_tree():
		_reloadMapRewards()
		_mapProgress.reload()
	_reloadOfferIcon()


func _reloadScenario() -> void:
	var mapID := _data.getCurrentMapID()
	_cacheMapID = mapID
	var config = MAPS.get(mapID)
	if config == null:
		return
	var mapName := Localization.text("txt_endless_boss_scenario").replace("{scenario}", _data.getDisplayScenarioText())
	mapName += " - " + Localization.text(config.name)
	(ui("_txtMap") as Label).text = mapName
	UIUtils.loadTexture(ui("_bgr"), config.bgr)


func _reloadPower() -> void:
	(ui("_txtUserPower") as Label).text = MeowUtils.formatNumber(_inventory.getTotalPower(), 13)


func _reloadStreak() -> void:
	_streakPanel.reload()


func getBtnPlay() -> Control: return ui("_imgBtnPlay")


func _onBtnPlayPressed() -> void:
	_manager.play()


func onPlayLayerExit() -> void:
	_updatePlayInProgress()
	_updateMapInfo()
	# ResponsePlayResult came with the new ScenarioInfo -> the gifts of the next map changed too
	_reloadMapRewards()
	# the bar waits for the rewards to fly (playAscensionProgress) -> kept as is: no reloadAll() drawing over it, no
	# play meanwhile
	_manager.setPlayingAscensionMilestones(true)


## the progress bar + the ascension milestones once the play rewards flew. callback: when all is played (the bar on
## the current map, the milestone gifts landed)
func playAscensionProgress(callback: Callable = Callable()) -> void:
	_onAscensionProgressDone = callback
	_isAscensionProgressSlid = false
	_playAscensionMilestones()


func _checkAscensionProgressDone() -> void:
	if not _isAscensionProgressSlid or _flyingMilestoneRewards > 0:
		return
	_isAscensionProgressSlid = false
	var callback := _onAscensionProgressDone
	_onAscensionProgressDone = Callable()
	if callback.is_valid():
		callback.call()


## the server issues the boss offer on a lose / time out. A new offer (never auto shown) opens its popup, the
## callback (the stronger popup) once it closes; no new offer: the callback at once
func checkShowOfferPopup(resultType: int, callback: Callable = Callable()) -> void:
	var playLayer = _manager.getPlayLayer()
	var R := ProtoEnum.endless_boss.PlayResultType
	var isDefeat := resultType == R.PlayResultTypeLose or resultType == R.PlayResultTypeTimeRunOut
	if isDefeat and not (playLayer and is_instance_valid(playLayer) and playLayer.visible \
			and not playLayer.is_queued_for_deletion()):
		var offer = _manager.consumeAutoShowOffer()
		var popup = EndlessBossOfferPopup.showPopup(offer) if offer != null else null
		if popup:
			popup.setHideCallback(callback)
			return
	if callback.is_valid():
		callback.call()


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
