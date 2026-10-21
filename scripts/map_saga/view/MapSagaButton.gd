## MapSagaButton — ported from src/game/map-saga/view/MapSagaButton.js
## MapSagaButtonBehavior + the 5 subclasses (layouts Ccs.MapSagaButtonNormal / VipGold / VipPlatinum / Aquarium /
## Dragon): one class with the map id; create(roomType) picks the layout like MapSagaButton.create.
## The node is the Cocos node itself (zero size, origin = Cocos position): set position / scale / rotation on it.
## TODO(GĐ2): info popup (_btnInfo), Pegasus (DataLobbyModule).
class_name MapSagaButton
extends BaseNode

const ROOM_TYPE := RoomConstants.ROOM_TYPE
const LAYOUTS := {
	ROOM_TYPE.NORMAL: Ccs.MapSagaButtonNormal,
	ROOM_TYPE.VIP_GOLD: Ccs.MapSagaButtonVipGold,
	ROOM_TYPE.VIP_PLATINUM: Ccs.MapSagaButtonVipPlatinum,
	ROOM_TYPE.AQUARIUM: Ccs.MapSagaButtonAquarium,
	ROOM_TYPE.DRAGON_PALACE: Ccs.MapSagaButtonDragon,
}

var _mapId: int = ROOM_TYPE.NORMAL
var _data: MapSagaBase = null
var _callback: Callable = Callable()
var isLocked := false
var _isLocked := false
var _btnClickedFunc: Callable = Callable()
var _isSetUpForMenu := false
var _tween: Tween = null


static func create(roomType: int) -> MapSagaButton:
	var b := MapSagaButton.new()
	b._mapId = roomType if LAYOUTS.has(roomType) else ROOM_TYPE.NORMAL
	b._ctor()
	return b


## MapSagaButtonBehavior.ctor
func _ctor() -> void:
	name = "_mapRoom%d" % getMapId()
	syncAllChild(LAYOUTS[_mapId])
	_initClass()
	_localize()
	_adjust()


func _localize() -> void:
	(ui("_txtComingSoon") as Label).text = Localization.text("txt_coming_soon")


func getMapId() -> int:
	return _mapId


func _initClass() -> void:
	_initData()
	_initState()
	_initEvents()
	_initQuests()


func _initData() -> void:
	_data = MapSagaModule.getInstance().getMapData(getMapId())
	_callback = Callable()
	isLocked = false
	_btnClickedFunc = Callable()


func _initState() -> void:
	ui("_btnInfo").visible = false
	ui("_imgBossIconic").visible = true
	# UIUtils.enableTouched(widget, true, true)
	for n in ["_imgShadow", "_frameLock", "_imgCircleContainerChosen"]:
		(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _initEvents() -> void:
	_onTouchEnded(ui("_imgShadow"), _onFrameLockTouched)
	_onTouchEnded(ui("_imgCircleContainerChosen"), _onFrameContainerTouched)
	EventBus.addListenerToNode(self, MapSagaConstants.EVENT_UPDATE_INFO, func(_d = null): _checkAndUnlock(false))


func _initQuests() -> void:
	var nodeQuest: Control = ui("_nodeQuest")
	for c in nodeQuest.get_children():
		c.queue_free()
		nodeQuest.remove_child(c)
	if _data and _data.isUnlocked():
		nodeQuest.visible = false
		return
	var mapConditions := _data.getConditions() if _data else []
	var icons := []
	for condition in mapConditions:
		if condition:
			var icon := MapSagaQuestIcon.new()
			icon.name = "icon"
			nodeQuest.add_child(icon, true)
			icon.setInfo(condition)
			icons.append(icon)
	# meow.utils.layoutHorizontal(icons, cc.p(0, 0), 100)
	var xFirst := -0.5 * (icons.size() - 1) * 100
	for i in icons.size():
		UIUtils.setCocosPosition(icons[i], Vector2(xFirst + 100 * i, 0))


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnMap"):
		_onBtnMapClicked()
	elif sender == ui("_btnInfo"):
		_onBtnInfoClicked()


func _onBtnMapClicked() -> void:
	if ui("_imgCircleContainerChosen").visible:
		onJoinRoom()
		return
	if _btnClickedFunc.is_valid():
		_btnClickedFunc.call(_data.getMapId())
		return
	onJoinRoom()


func onJoinRoom() -> void:
	if _data:
		_data.checkAndSendJoinRoomRequest(_callback)


func _onBtnInfoClicked() -> void:
	MapSagaModule.getInstance().showPopupMapInfo(_data.getMapId())


## _imgShadow TOUCH_ENDED
func _onFrameLockTouched() -> void:
	if ui("_imgCircleContainerChosen").visible:
		onJoinRoom()
		return
	if _btnClickedFunc.is_valid():
		_btnClickedFunc.call(_data.getMapId())
		return
	_data.showPopupConditions()


func _onFrameContainerTouched() -> void:
	onJoinRoom()


func _adjust() -> void:
	var mapName := getTitle()
	for n in ["_txtTitle", "_txtTitle1", "_txtTitle2", "_txtLock"]:
		(ui(n) as Label).text = mapName
	TextUtils.fitTextWidth(ui("_txtLock"), 160)
	TextUtils.fitTextWidth(ui("_txtTitle1"), 120)
	TextUtils.fitTextWidth(ui("_txtTitle2"), (ui("_imgCircleContainerChosen") as Control).size.x * 0.9)
	UIUtils.setCocosY(ui("_imgTrial"), -50)
	if checkTrialVisible():
		return
	var isEnabled := _data != null and _data.isEnabled()
	var isLockedMap := _data != null and not _data.isUnlocked()
	if not isEnabled:
		setDisabledState()
	elif isLockedMap:
		setLockedState()


func setBtnMapClickedFunc(f: Callable) -> void:
	_btnClickedFunc = f


func setContainerVisible(v: bool) -> void:
	ui("_imgCircleContainer").visible = v


func setDisabledState() -> void:
	var btnMap: BaseButton = ui("_btnMap")
	btnMap.disabled = true
	btnMap.modulate.a = 0.5
	ui("_txtTitle").visible = false
	ui("_frameLock").visible = false
	ui("_btnInfo").visible = false
	ui("_txtComingSoon").visible = true
	ui("_imgShadow").visible = false
	ui("_imgBossIconic").visible = false
	ui("_nodeQuest").visible = false


func setLockedState() -> void:
	(ui("_btnMap") as BaseButton).disabled = true
	ui("_frameLock").visible = true
	ui("_imgShadow").visible = true
	ui("_txtTitle").visible = false
	ui("_imgBossIconic").visible = false
	ui("_nodeQuest").visible = true
	_isLocked = true


func getTitle() -> String:
	return MapSagaUtils.getMapName(_data.getMapId())


func setCallback(callback: Callable) -> void:
	_callback = callback


func _syncBossIconic() -> void:
	var fishType := _data.getHighlightFishType()
	var bossIconic := MapSagaUtils.getBossIconic(fishType)
	if bossIconic != "":
		Utility.reloadImageTexture(ui("_imgBossIconic"), bossIconic)


## the Pegasus icon on the map it is out on (DataLobbyModule PEGASUS_MAP_ID / PEGASUS_ID)
func _syncPegasusIconic() -> void:
	var base: Control = ui("_imgPegasusBase")
	var s := 1.7 if _isSetUpForMenu else 1.0
	base.scale = Vector2(s, s)
	var isVisible := getMapId() == PegasusBroadcast.getPegasusMapId()
	base.visible = isVisible
	if isVisible and hasUi("_imgIconPegasus"):
		Utility.reloadImageTexture(ui("_imgIconPegasus"), MapSagaUtils.getBossIconic(PegasusBroadcast.getPegasusId()))


func _checkAnimUnlock() -> void:
	var module := MapSagaModule.getInstance()
	var mapId := _data.getMapId() if _data else -1
	if module.getLockMapIds().has(mapId) and _data.isUnlocked():
		playAnimUnlock(true)
	module.saveLockMapIds()


func playAnimUnlock(showMapName: bool) -> void:
	setLockedState()
	var txtLockActionTime := 0.3
	var imgLockActionTime := 0.8
	var frameLockActionTime := 0.2
	ui("_nodeQuest").visible = false
	var txtLock: Control = ui("_txtLock")
	var imgLock: Control = ui("_imgLock")
	var frameLock: Control = ui("_frameLock")
	var btnMap: BaseButton = ui("_btnMap")
	var txtTitle: Control = ui("_txtTitle")
	var t := _newTween()
	t.tween_interval(0.5)
	t.tween_callback(func(): create_tween().tween_property(txtLock, "modulate:a", 0.0, txtLockActionTime))
	t.tween_interval(txtLockActionTime)
	t.tween_callback(func():
		create_tween().tween_property(imgLock, "position:x", imgLock.position.x + 160, imgLockActionTime) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	t.tween_interval(imgLockActionTime)
	t.tween_callback(func(): create_tween().tween_property(frameLock, "modulate:a", 0.0, frameLockActionTime))
	t.tween_interval(frameLockActionTime)
	t.tween_callback(func():
		var b := create_tween()
		b.tween_property(btnMap, "scale", Vector2.ZERO, 0.2)
		b.tween_callback(func(): btnMap.disabled = false)
		b.tween_interval(0.2)
		b.tween_property(btnMap, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		b.tween_interval(0.2)
		b.tween_callback(func():
			if showMapName:
				txtTitle.visible = true
				txtTitle.modulate.a = 0
				create_tween().tween_property(txtTitle, "modulate:a", 1.0, 0.2)
			ui("_imgShadow").visible = false
			frameLock.visible = false))
	_isLocked = false


func _checkAndUnlock(showMapName: bool) -> void:
	_data = MapSagaModule.getInstance().getMapData(getMapId())
	if _data and _data.isUnlocked() and _isLocked:
		playAnimUnlock(showMapName)


func setUpForMenu() -> void:
	_setScale(0.5)
	_isSetUpForMenu = true
	ui("_btnInfo").visible = false
	ui("_txtTitle").visible = false
	ui("_imgBossIconic").visible = true
	ui("_imgCircleContainer").visible = true
	var nodeQuest: Control = ui("_nodeQuest")
	nodeQuest.visible = false
	UIUtils.setCocosY(nodeQuest, 85)
	nodeQuest.scale = Vector2(1.4, 1.4)
	var boss: Control = ui("_imgBossIconic")
	boss.scale = Vector2(signf(boss.scale.x) * 1.4, 1.4)  # setScale keeps the layout's FlipX (scale.x < 0)
	ui("_frameLock").visible = false
	(ui("_imgPegasusBase") as Control).scale = Vector2(1.7, 1.7)
	UIUtils.setCocosY(ui("_imgTrial"), -70)


func setAsReview() -> void:
	_isSetUpForMenu = true
	ui("_btnInfo").visible = false
	ui("_txtTitle").visible = false
	ui("_imgBossIconic").visible = false
	ui("_frameLock").visible = false
	ui("_imgShadow").visible = false
	(ui("_btnMap") as BaseButton).disabled = false
	ui("_nodeQuest").visible = false


func select(duration: float) -> void:
	_setScale(0.5)
	var container: Control = ui("_imgCircleContainer")
	var chosen: Control = ui("_imgCircleContainerChosen")
	var t := _newTween()
	t.tween_property(self, "scale", Vector2(0.6, 0.6), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func():
		container.visible = false
		chosen.visible = true)
	container.visible = true
	container.modulate.a = 1
	_fade(container, 0.0, duration)
	chosen.visible = true
	chosen.modulate.a = 0
	_fade(chosen, 1.0, duration)
	ui("_imgTrial").visible = false


func unselect(duration: float) -> void:
	_setScale(0.6)
	var container: Control = ui("_imgCircleContainer")
	var chosen: Control = ui("_imgCircleContainerChosen")
	var t := _newTween()
	t.tween_callback(func():
		container.visible = true
		chosen.visible = false)
	t.tween_property(self, "scale", Vector2(0.5, 0.5), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	container.visible = true
	container.modulate.a = 0
	_fade(container, 1.0, duration)
	chosen.visible = true
	chosen.modulate.a = 1
	_fade(chosen, 0.0, duration)
	checkTrialVisible()


func checkTrialVisible() -> bool:
	var isLockedMap := _data != null and not _data.isUnlocked()
	var canJoinRoom := _data != null and _data.canJoinByRoomType()
	ui("_imgTrial").visible = false
	var isTrial := MapSagaModule.getInstance().getTrialMapId() == getMapId()
	if isTrial and (not canJoinRoom or isLockedMap):
		ui("_imgTrial").visible = true
		return true
	return false


## onEnter
func _ready() -> void:
	_syncBossIconic()
	_syncPegasusIconic()


# ──────────────────────── Helpers ────────────────────────

func _setScale(s: float) -> void:
	scale = Vector2(s, s)


## stopAllActions + runAction on this node
func _newTween() -> Tween:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	return _tween


## node.runAction(cc.fadeIn / fadeOut(duration).easing(cc.easeSineInOut()))
func _fade(node: Control, alpha: float, duration: float) -> void:
	if node.has_meta(&"_fade_tween"):
		var old: Tween = node.get_meta(&"_fade_tween")
		if old and old.is_valid():
			old.kill()
	var t := node.create_tween()
	t.tween_property(node, "modulate:a", alpha, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	node.set_meta(&"_fade_tween", t)


## widget.addTouchEventListener(... TOUCH_ENDED ...): release inside the widget
func _onTouchEnded(widget: Control, cb: Callable) -> void:
	widget.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed \
				and Rect2(Vector2.ZERO, widget.size).has_point(e.position):
			cb.call())
