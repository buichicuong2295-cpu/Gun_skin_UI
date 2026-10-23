## MapSagaInfoPopup — ported from src/game/map-saga/view/info/MapSagaInfoPopup.js (layout Ccs.MapSagaPopupInfo)
## Map story, unlock conditions (MapSagaQuestMilestone), membership requirement and the map's fishes (FishCell);
## next / previous browse the available maps. Both ccui.ScrollViews are ScrollLists (cc2gd rule 9).
## An unlocked dragon palace shows the "King of the sea" record panel (doExtendAction).
## An unlock of the shown map hides it, then MapSagaPopup plays the map button's unlock animation (_hideCallback).
## (_txtNote / _addTextNoteMapDragon is commented out in the JS.)
class_name MapSagaInfoPopup
extends PopupBehavior

const FISH_COLS := 3
const FISH_CELL := 150.0
const FISH_GAP := 20.0
const QUEST_MARGIN := 5.0

var _info: MapSagaBase = null
var _questMilestones: Array = []
var _fishes: Array = []
var _isShowingInfo := false
var _isShowedInfo := false
var _currentIndex := 0
var _roomIds: Array = []
var _fishList: ScrollList = null
var _questList: ScrollList = null
var _infoTimer: SceneTreeTimer = null


static func create(_mapId: int) -> MapSagaInfoPopup:
	return MapSagaInfoPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MapSagaPopupInfo)
	_initPopup()
	_initData()
	_initState()
	_initEvents()
	_localize()


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, MapSagaConstants.EVENT_NAME.UNLOCK_CONDITION, onUnlockCondition)


func _localize() -> void:
	(ui("_txtUnlock") as Label).text = Localization.text("txt_unlock_condition")
	(ui("_txtJoinCondition") as Label).text = Localization.text("map_saga_quest_0")
	(ui("_txtMemberShipDescription") as HtmlText).setString(Localization.text("map_saga_quest_1"))


func _initData() -> void:
	_info = null
	_questMilestones = []
	_fishes = []
	_isShowingInfo = false
	_isShowedInfo = false
	_currentIndex = 0
	_roomIds = MapSagaModule.getInstance().getAvailableMapIds()


func _initEvents() -> void:
	var popup: Control = ui("_imgPopup")
	popup.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			_onPopupTouched())


func onTouchEndEvent(sender: Control) -> void:
	match sender:
		_ when sender == ui("_btnInfo"): _onBtnInfoClicked()
		_ when sender == ui("_btnNext"): _onBtnNextClicked()
		_ when sender == ui("_btnPrevious"): _onBtnPrevClicked()
		_ when sender == ui("_btnBuyMemberShip"): _onBtnMemberShipCardClicked()


func _initState() -> void:
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)
	_fishList = _createScrollList(ui("_scrollViewFish"))
	_questList = _createScrollList(ui("_scrollViewQuest"))
	ui("_txtNote").visible = false


func _onBtnInfoClicked() -> void:
	if _isShowingInfo:
		return
	_isShowingInfo = true
	if _isShowedInfo:
		hideInfo()
	else:
		showInfo()


func _onBtnNextClicked() -> void:
	if _currentIndex == _roomIds.size() - 1:
		return
	_currentIndex += 1
	onChangeIndex()


func _onBtnPrevClicked() -> void:
	if _currentIndex <= 0:
		return
	_currentIndex -= 1
	onChangeIndex()


func _onBtnMemberShipCardClicked() -> void:
	MemberShipModule.getInstance().showPopup()


func showInfo() -> void:
	var frame: Control = ui("_imgFrameInfo")
	var t := frame.create_tween()
	t.tween_property(frame, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		_isShowingInfo = false
		_isShowedInfo = true
		_infoTimer = get_tree().create_timer(7)
		var timer := _infoTimer
		timer.timeout.connect(func():
			if timer == _infoTimer and is_instance_valid(self):
				_onBtnInfoClicked()))


func hideInfo() -> void:
	var frame: Control = ui("_imgFrameInfo")
	var t := frame.create_tween()
	t.tween_property(frame, "scale", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		_isShowingInfo = false
		_isShowedInfo = false
		_infoTimer = null)  # unschedule


func _onPopupTouched() -> void:
	if not _isShowingInfo and _isShowedInfo:
		_isShowingInfo = true
		hideInfo()


func setMapInfo(info: MapSagaBase) -> void:
	if info == null:
		return
	_info = info
	_currentIndex = _roomIds.find(info.getMapId())
	var mapId := info.getMapId()
	var mapName := MapSagaUtils.getMapName(mapId)
	var mapStory := MapSagaUtils.getMapStory(mapId)
	var hasMemberShipCard := MemberShipModule.getInstance().isActive()
	(ui("_txtTitle") as Label).text = mapName
	(ui("_txtInfo") as Label).text = mapStory
	(ui("_txtMapStory") as Label).text = mapStory
	TextUtils.fitTextWidth(ui("_txtTitle"), 320)
	TextUtils.adjustFontSizeWithArea(ui("_txtInfo"), Vector2(400, 170))
	TextUtils.adjustFontSizeWithArea(ui("_txtMapStory"), Vector2(455, 180))
	ui("_imgLock").visible = not info.isUnlocked()
	var btnInfo: Control = ui("_btnInfo")
	btnInfo.visible = true
	btnInfo.get_parent().move_child(btnInfo, -1)  # setLocalZOrder(1)
	ui("_imgFrameDescription").visible = false
	ui("_btnBuyMemberShip").visible = not hasMemberShipCard
	ui("_imgTickMemberShip").visible = hasMemberShipCard
	if not info.isMemberShipRoomType():
		ui("_imgFrameMemberShip").visible = false
		var fish: Control = ui("_scrollViewFish")
		_addCocosY(fish, 100)
		UIUtils.setCocosHeight(fish, fish.size.y + 100)
	setConditions(info.getConditions(), info.isUnlocked())
	setFishes()
	syncBtnState()
	doExtendAction()


func doExtendAction() -> void:
	if _info.getMapId() == RoomConstants.ROOM_TYPE.DRAGON_PALACE:
		_addPersonalRecordPanelMapDragon()


var _personalRecordPanel: MapSagaPersonalRecordPanel = null


## DragonPalaceInfoPopup._addPersonalRecordPanelMapDragon: an unlocked dragon palace (no quest frame) shows the
## "King of the sea" record under the description; the fish list gives it the room
func _addPersonalRecordPanelMapDragon() -> void:
	if (ui("_imgFrameQuest") as Control).visible:
		return
	var popup: Control = ui("_imgPopup")
	var x := popup.size.x * 0.53
	var y := UIUtils.getCocosY(ui("_imgFrameDescription")) - 30
	_personalRecordPanel = MapSagaPersonalRecordPanel.create()
	_personalRecordPanel.name = "_personalRecordPanel"
	popup.add_child(_personalRecordPanel)
	UIUtils.setCocosPosition(_personalRecordPanel, Vector2(x, y))
	var height := _personalRecordPanel.getHeight()
	var fish: Control = ui("_scrollViewFish")
	UIUtils.setCocosY(fish, y - height - 5)
	UIUtils.setCocosHeight(fish, fish.size.y - height - 5)


func setConditions(conditions: Array, isDone: bool) -> void:
	_questMilestones = []
	_questList.clear_items()
	if isDone or conditions.size() <= 0:
		hideConditions()
		return
	elif conditions.size() > 1:
		adjustConditionArea()
	var quest: Control = ui("_scrollViewQuest")
	if conditions.size() == 1:
		var height := MapSagaQuestMilestone.SIZE.y + QUEST_MARGIN * 2
		_questList.scroll_enabled = false
		UIUtils.setCocosHeight(quest, height)
		UIUtils.setCocosY(quest, height + 10)
	var width := quest.size.x
	for condition in conditions:
		# each row: margin on top, milestone centred (by = innerHeight - SIZE.h / 2 - margin, step SIZE.h + margin)
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(width, MapSagaQuestMilestone.SIZE.y + QUEST_MARGIN)
		row.size = row.custom_minimum_size
		var milestone := MapSagaQuestMilestone.create()
		row.add_child(milestone)
		milestone.position = Vector2(width * 0.5, QUEST_MARGIN + MapSagaQuestMilestone.SIZE.y * 0.5)
		milestone.setInfo(_info.getMapId(), condition)
		_questList.add_item(row)
		_questMilestones.append(milestone)


func setFishes() -> void:
	var fishes: Array = FishConfigManager.getInstance().getListConfig().duplicate()
	_fishes = []
	_fishList.clear_items()
	var ids := _info.getFishes()
	var shown := fishes.filter(func(f): return f and ids.has(f.getID()))
	shown.sort_custom(func(a, b): return ids.find(a.getID()) < ids.find(b.getID()))
	var innerWidth: float = (ui("_scrollViewFish") as Control).size.x
	var top := Control.new()  # layoutGrid centres the rows: dy / 2 above the first row
	top.custom_minimum_size = Vector2(innerWidth, FISH_GAP * 0.5)
	top.size = top.custom_minimum_size
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fishList.separation = 0
	_fishList.add_item(top)
	var row: Control = null
	var rowCells := []
	for i in shown.size():
		if i % FISH_COLS == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(innerWidth, FISH_CELL + FISH_GAP)
			row.size = row.custom_minimum_size
			_fishList.add_item(row)
			rowCells = []
		var fishCell := FishCell.new()
		row.add_child(fishCell)
		fishCell.setInfo(shown[i])
		fishCell.scale = Vector2(0.8, 0.8)
		fishCell.setExtendInfo(_info.getFishIcon(shown[i].getID()))
		_fishes.append(fishCell)
		rowCells.append(fishCell)
		# meow.utils.layoutHorizontal per row: centred, dx = width + gap
		var n := rowCells.size()
		for k in n:
			rowCells[k].position = Vector2(innerWidth * 0.5 + (k - (n - 1) * 0.5) * (FISH_CELL + FISH_GAP), (FISH_CELL + FISH_GAP) * 0.5)


func onUnlockCondition(response) -> void:
	if not is_instance_valid(self) or response == null:
		return
	var mapInfo := MapSagaModule.getInstance().getMapData(response.roomType)
	var isUnlockedMap := mapInfo.isUnlocked()
	if _info and _info.getMapId() == response.roomType:
		var lock: Control = ui("_imgLock")
		var t := lock.create_tween()
		t.tween_property(lock, "scale", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_interval(0.5)
		t.tween_callback(func():
			if isUnlockedMap:
				hide_popup())
		for milestone in _questMilestones:
			if milestone and milestone.getConditionId() == response.condition:
				milestone.unlock()
	var roomType: int = response.roomType
	_hideCallback = func():
		var popup = MapSagaModule.getInstance().getPopup()
		if is_instance_valid(popup) and isUnlockedMap:
			popup.unlockMap(roomType)


func hideConditions() -> void:
	var frameQuest: Control = ui("_imgFrameQuest")
	var frameMember: Control = ui("_imgFrameMemberShip")
	var fish: Control = ui("_scrollViewFish")
	frameQuest.visible = false
	var dHeight := UIUtils.getCocosY(frameQuest) - UIUtils.getCocosY(frameMember)
	UIUtils.setCocosHeight(fish, fish.size.y + dHeight - 15)
	_addCocosY(fish, dHeight - 15)
	_addCocosY(frameMember, dHeight - 15)


func adjustConditionArea() -> void:
	var extendHeight := 70.0
	var frameQuest: Control = ui("_imgFrameQuest")
	var quest: Control = ui("_scrollViewQuest")
	var fish: Control = ui("_scrollViewFish")
	UIUtils.setCocosHeight(frameQuest, frameQuest.size.y + extendHeight)
	UIUtils.setCocosHeight(quest, quest.size.y + extendHeight)
	_addCocosY(ui("_imgFrameMemberShip"), -extendHeight)
	_addCocosY(fish, -extendHeight)
	UIUtils.setCocosHeight(fish, fish.size.y - extendHeight)
	# Utility.doLayout(_imgFrameQuest): percent-anchored children already follow the new size
	UIUtils.setCocosY(quest, frameQuest.size.y - 40)


func syncBtnState() -> void:
	var currentMapId := _info.getMapId() if _info else RoomConstants.ROOM_TYPE.NONE
	var currentIndex := _roomIds.find(currentMapId)
	(ui("_btnNext") as BaseButton).disabled = currentIndex >= _roomIds.size() - 1
	(ui("_btnPrevious") as BaseButton).disabled = currentIndex <= 0


func onChangeIndex() -> void:
	var mapId: int = _roomIds[_currentIndex]
	var mapData := MapSagaModule.getInstance().getMapData(mapId)
	if mapData:
		reloadUI()
		setMapInfo(mapData)


## removeAllChildren + _initCCSChildren: fresh copy of the layout (setMapInfo moves frames around)
func reloadUI() -> void:
	var old := _rootNode
	old.get_parent().remove_child(old)
	old.queue_free()
	syncAllChild(Ccs.MapSagaPopupInfo)
	_btnClose = ui("_btnClose") as BaseButton
	_btnClose.pressed.connect(_onBtnCloseClicked)
	_isShowingInfo = false
	_isShowedInfo = false
	_infoTimer = null
	_localize()
	_initState()
	_initEvents()


func hideTip() -> void:
	pass


# ──────────────────────── Helpers ────────────────────────

## node.y += dy (Cocos, y up)
static func _addCocosY(node: Control, dy: float) -> void:
	UIUtils.setCocosY(node, UIUtils.getCocosY(node) + dy)


## The converted ccui.ScrollView keeps its rect; a ScrollList filling it does the scrolling (cc2gd rule 9)
static func _createScrollList(sv: Control) -> ScrollList:
	if sv is ScrollContainer:
		# SHOW_NEVER + expand flags: the container gives the list exactly its own rect and never scrolls itself
		# (DISABLED would add the list's minimum size to the view's)
		(sv as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		(sv as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	for c in sv.get_children():
		c.queue_free()
	var list := ScrollList.new()
	list.separation = 0
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(list)
	if not sv is ScrollContainer:
		list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return list
