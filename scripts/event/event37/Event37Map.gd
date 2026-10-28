## Event37Map — ported from src/game/event/event37/view/Event37Map.js (+ Even28TrainController): the railway map in
## a vertical scroll view; the train spine climbs / descends the zig-zag track (one 324 px tile per loop of its
## "animation", flipped every other tile), its speed driven by the time scale, and drops the rewards of the
## stations it passes. Buildings move between _layoutBuildingLower / Upper to stay behind or in front of the train.
## Train / station heights are Cocos y in _layoutMap (y up); the spine sits in _nodeTrain (at _layoutMap's
## bottom-left). The cc.ScrollView becomes a ScrollList holding _scrollMap_Content.
class_name Event37Map
extends BaseNode

const TILE_HEIGHT := 324.0
const PADDING_BOTTOM := 20.0
const NORMAL_SPEED := 325.0 / 2  # at time scale 1
const MAX_SPEED_NORMAL := 250.0
const MAX_SPEED_QUICK := 650.0
const ACCELERATION := 250.0
const TRAIN_X := 319.0

var _trainSpine: EventSpine = null
var _trainY := 0.0  # Cocos y of the spine node
var _buildings: Array = []  # Event37Building[]
var _grandBuildingPressedCallback := Callable()
var _buildingInit: Control
var _stationYList: Array = []
var _stationInit := 0.0
var _trainDirection := -1
var _ySign := 1
var _trackingBone := ""
var _loopAnimation := false
var _isQuickFinish := false
var _currentSpeed := 0.0
var _tracking := false
var _currentBuildingIdx := -1
var _targetBuildingIdx := -1
var _targetIndexSet := {}
var _visitedIndices: Array = []
var _destinationIndicesQueue: Array = []
var _fromY := 0.0
var _toY := 0.0
var _previousTrainY := 0.0
var _trainAnimCallback: Callable
var _introDoneCallback: Callable
var _sfxTravelId := -1
var _scrollList: ScrollList = null
var _outsideHeight := 0.0
var _introElapsed := -1.0
var _introDuration := 0.0

var _scrollMap: Control
var _content: Control
var _layoutMap: Control
var _nodeTrain: Control
var _layoutBuildingUpper: Control
var _layoutBuildingLower: Control
var _layoutQuickFinish: Control


static func adoptFrom(placeholder: Control) -> Event37Map:
	var m := Event37Map.new()
	EventUiUtils.adopt(m, placeholder)
	m._bind()
	return m


func _bind() -> void:
	_scrollMap = ui("_scrollMap")
	_content = ui("_scrollMap_Content")
	_layoutMap = ui("_layoutMap")
	_nodeTrain = ui("_nodeTrain")
	_layoutBuildingUpper = ui("_layoutBuildingUpper")
	_layoutBuildingLower = ui("_layoutBuildingLower")
	_layoutQuickFinish = ui("_layoutQuickFinish")
	_buildingInit = _layoutBuildingLower.get_node("_buildingInit")
	_layoutQuickFinish.visible = false
	GameUtils.initPressableWidget(_layoutQuickFinish, _onQuickFinishPressed)
	for i in 15:
		var holder := _layoutBuildingLower.get_node_or_null("_building%d" % i)
		if holder:
			Event37Building.adoptFrom(holder)


## the ScrollView -> ScrollList swap needs the stretched layout (in the tree)
func _ready() -> void:
	if _scrollMap is ScrollContainer:
		(_scrollMap as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		(_scrollMap as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scrollMap.remove_child(_content)
	_content.owner = null
	_scrollList = ScrollList.new()
	_scrollList.max_overscroll = 60
	_scrollList.separation = 0
	_scrollList.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # the ScrollContainer sizes its child
	_scrollList.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scrollMap.add_child(_scrollList)
	# ccui.ScrollView: the inner container is at least as wide as the view (a tablet), _layoutMap at 55 % of it
	_content.custom_minimum_size.x = maxf(_content.custom_minimum_size.x, _scrollMap.size.x)
	_scrollList.add_item(_content)


func _exit_tree() -> void:
	if _sfxTravelId >= 0:
		Sound.stopEffect(_sfxTravelId)
		_sfxTravelId = -1


func syncData() -> void:
	initBuildings()
	initTrains()
	initScrollView()
	scrollToTrain(-1, 0.5)


# ──────────────────────── scroll ────────────────────────

func initScrollView() -> void:
	_outsideHeight = _content.size.y - _scrollMap.size.y


## scrollToPercentVertical: 0 = top, 100 = bottom -> offset from the top
func _scrollToPercent(percent: float, time: float) -> void:
	if _scrollList:
		_scrollList.scroll_to(clampf(percent, 0, 100) / 100.0 * _outsideHeight, time)


func scrollToTrain(trainY: float = -1, transitionTime: float = 0.15) -> void:
	if trainY < 0:
		trainY = getTrainY()
	var layoutMapY := _content.size.y - (_layoutMap.position.y + _layoutMap.size.y)  # _layoutMap.y (anchor (0.5, 0))
	var displacement := maxf(_layoutMap.size.y - trainY - _scrollMap.size.y / 2 + layoutMapY - 100, 0)
	var percent := displacement / _outsideHeight * 100 if _outsideHeight > 0 else 0.0
	_scrollToPercent(percent, transitionTime)


func onMoving(trainY: float) -> void:
	scrollToTrain(trainY)


# ──────────────────────── buildings ────────────────────────

func initBuildings() -> void:
	var gifts := Event37Manager.getInstance().getData().getGifts()
	var buildings := []
	var index := 0
	for i in 15:
		var building = _findBuilding(i)
		if not is_instance_valid(building):
			continue
		building.setIndex(index)
		if i < gifts.size() and gifts[i]:
			building.setData(gifts[i])
		# the grand stage's touch opens the popup to change the option
		building.setPressedCallback(_grandBuildingPressedCallback if building.isGrandReward() else Callable())
		buildings.append(building)
		index += 1
	setBuildings(buildings)


func _findBuilding(i: int) -> Event37Building:
	for parent in [_layoutBuildingLower, _layoutBuildingUpper]:
		var b = parent.get_node_or_null("_building%d" % i)
		if b is Event37Building:
			return b
	return null


## Utility.getNodePosition(parent, node).y: the node's anchor point, Cocos y in `parent`
func _cocosYIn(parent: Control, node: Control) -> float:
	var g := node.get_global_transform() * (node.pivot_offset if node else Vector2.ZERO)
	var l := parent.get_global_transform().affine_inverse() * g
	return parent.size.y - l.y


func setBuildings(buildings: Array) -> void:
	_buildings = buildings
	_stationYList = []
	for b in buildings:
		_stationYList.append(_cocosYIn(b.get_parent(), b.getStation()))
	_stationInit = _cocosYIn(_buildingInit.get_parent(), _buildingInit.get_node("_station"))


func getBuildingYToCheckZOrder(building: Control) -> float:
	return EventUiUtils.getPos(building).y + 20


func _updateBuildingParents(trainY: float) -> void:
	for i in _buildings.size():
		_updateBuildingParent(_buildings[i], i, trainY)


func _updateBuildingParent(building, index: int, trainY: float) -> void:
	var newParent := _layoutBuildingUpper if getBuildingYToCheckZOrder(building) < trainY else _layoutBuildingLower
	building.changeParentTo(newParent, index + 1)


func setGrandBuildingPressedCallback(callback: Callable) -> void:
	_grandBuildingPressedCallback = callback


func getGrandBuilding() -> Event37Building:
	for b in _buildings:
		if b.isGrandReward():
			return b
	return null


# ──────────────────────── train ────────────────────────

func _sprite() -> SpineSprite:
	return _trainSpine.getSprite() if _trainSpine else null


func _setTimeScale(s: float) -> void:
	if _sprite():
		_sprite().get_animation_state().set_time_scale(s)


func _setSpineY(y: float) -> void:
	_trainY = y
	_trainSpine.position = Vector2(TRAIN_X, -y)


func initTrains() -> void:
	if not _trainSpine:
		_trainSpine = EventSpine.create(Res.spine_event28_train, "animation", true)
		_nodeTrain.add_child(_trainSpine)
		_trainSpine.setCompleteListener(func(_n): _onTrainAnimationComplete())
		_setSpineY(0)
		_sprite().update_skeleton(0)
	initTrainTransform(Event37Manager.getInstance().getData().getLastStageIndex())


## Cocos y of the train head (tracking bone) in _layoutMap
func getTrainY() -> float:
	var sp := _sprite()
	if not sp:
		return _trainY
	var bone = sp.get_skeleton().find_bone(_trackingBone)
	if not bone:
		return _trainY
	return -bone.get_world_y() + _trainY


func setDirection(direction: int) -> void:
	if _trainDirection == direction:
		return
	_trainDirection = direction
	var up := direction == Event37Data.TRAIN_DIRECTION.UP
	_ySign = 1 if up else -1
	_trainSpine.setSkin("up_bubble" if up else "down_bubble")
	_trackingBone = "up_head" if up else "down_head"


func initTrainTransform(buildingIndex: int, direction: int = -1) -> void:
	if direction < 0:
		var n := _buildings.size()
		if buildingIndex <= n / 2.0:
			direction = Event37Data.TRAIN_DIRECTION.DOWN
		else:
			direction = Event37Data.TRAIN_DIRECTION.UP
	setDirection(direction)
	setCurrentBuildingIndex(buildingIndex)


func setCurrentBuildingIndex(index: int) -> void:
	var y: float = _stationYList[index] if index >= 0 and index < _stationYList.size() else _stationInit
	_currentBuildingIdx = index
	setTrainY(y)


## steps the skeleton by hand until the head crosses targetY, then stops there
func _updateTrainToY(targetY: float) -> void:
	startTrain(false)
	_loopAnimation = true
	var sp := _sprite()
	for i in 501:
		var prevY := getTrainY()
		sp.update_skeleton(1.0 / 30)
		var nextY := getTrainY()
		if _trainDirection == Event37Data.TRAIN_DIRECTION.UP:
			if prevY <= targetY and nextY >= targetY:
				break
		elif prevY >= targetY and nextY <= targetY:
			break
	sp.update_skeleton(-1.0 / 30)
	_loopAnimation = false
	stopTrain()


func setTrainY(y: float) -> void:
	if getTrainY() == y:
		return
	var segment := floorf((y - PADDING_BOTTOM) / TILE_HEIGHT)
	updateFlippedByY(y)
	_setSpineY(PADDING_BOTTOM + segment * TILE_HEIGHT)
	_updateTrainToY(y)
	stopTrain()
	_updateBuildingParents(y)


func updateFlippedByY(y: float) -> void:
	var segment := int(floorf((y - PADDING_BOTTOM) / TILE_HEIGHT))
	_trainSpine.scale.x = -1 if posmod(segment, 2) == 1 else 1


func moveTrainToBuilding(buildingIdx: int) -> void:
	var building = _buildings[buildingIdx]
	var targetY := _cocosYIn(building.get_parent(), building.getStation())
	if getTrainY() == targetY:
		return
	_targetBuildingIdx = buildingIdx
	_moveTrainToY(targetY)


func _moveTrainToY(toY: float) -> void:
	_fromY = getTrainY()
	_toY = toY
	var nextDirection: int = Event37Data.TRAIN_DIRECTION.DOWN if _fromY > toY else Event37Data.TRAIN_DIRECTION.UP
	if _trainDirection != nextDirection:
		setDirection(nextDirection)
		_updateTrainToY(_fromY)
	_previousTrainY = _fromY
	startTrain(true)


func _onTrainAnimationComplete() -> void:
	if _loopAnimation:
		return
	_setSpineY(_trainY + _ySign * TILE_HEIGHT)
	updateFlippedByY(_trainY)


func _process(dt: float) -> void:
	if _tracking:
		trackingTrainPosition(dt)
	if _introElapsed >= 0:
		_updateScroll(dt)


func trackingTrainPosition(dt: float) -> void:
	var trainY := getTrainY()
	for i in _stationYList.size():
		var stationY: float = _stationYList[i]
		if (stationY - _previousTrainY) * (stationY - trainY) < 0:
			onMoveThrough(i)
			break
	if not _tracking:
		return
	if _trainDirection == Event37Data.TRAIN_DIRECTION.UP and trainY > _toY \
			or _trainDirection == Event37Data.TRAIN_DIRECTION.DOWN and trainY < _toY:
		stopTrain()
		onMoveThrough(_targetBuildingIdx)
		return
	onMoving(trainY)
	for i in _buildings.size():
		var buildingY := getBuildingYToCheckZOrder(_buildings[i])
		if (buildingY - _previousTrainY) * (buildingY - trainY) < 0:
			_updateBuildingParent(_buildings[i], i, trainY)
			break
	# accelerate up to the max speed, brake to stop on the target
	var v := _currentSpeed
	var brakeDist := (v * v) / (2.0 * ACCELERATION)
	var remaining := absf(_toY - trainY)
	if remaining <= brakeDist and _destinationIndicesQueue.is_empty():
		_currentSpeed = maxf(0, v - ACCELERATION * dt)
	else:
		_currentSpeed = minf(MAX_SPEED_QUICK if _isQuickFinish else MAX_SPEED_NORMAL, v + ACCELERATION * dt)
	_setTimeScale(_currentSpeed / NORMAL_SPEED)
	_previousTrainY = trainY


func stopTrain() -> void:
	_setTimeScale(0)
	_tracking = false


func startTrain(shouldSchedule: bool = false) -> void:
	if shouldSchedule:
		_tracking = true
	else:
		_setTimeScale(0.5)


func setQuickFinishEnabled(v: bool) -> void:
	_isQuickFinish = v


func resetQuickFinish() -> void:
	_isQuickFinish = false


# ──────────────────────── turn ────────────────────────

## rewardGroupIndices: the buildings to visit
func runTrainAnim(rewardGroupIndices: Array, callback: Callable) -> void:
	var trainY := getTrainY()
	var g := _layoutMap.get_global_transform() * Vector2(0, _layoutMap.size.y - trainY)
	var view := _scrollMap.get_global_rect()
	var y := view.end.y - g.y  # Cocos y in the scroll view
	if y < 0 or y > view.size.y:
		var dy := -y if y < 0 else -view.size.y + y
		var dTime := minf(absf(dy) / 1000, 0.2)
		scrollToTrain(trainY, dTime)
		get_tree().create_timer(dTime).timeout.connect(func():
			if is_instance_valid(self):
				_runTrainAnim(rewardGroupIndices, callback))
	else:
		_runTrainAnim(rewardGroupIndices, callback)


func popDroppedWidgets() -> Array:
	var widgets := []
	for idx in _visitedIndices:
		if idx >= 0 and idx < _buildings.size() and _buildings[idx]:
			widgets.append_array(_buildings[idx].popItemWidgets())
	_visitedIndices = []
	return widgets


func _runTrainAnim(rewardGroupIndices: Array, callback: Callable) -> void:
	var indices := rewardGroupIndices.duplicate()
	indices.sort()
	_targetIndexSet = {}
	for i in indices:
		_targetIndexSet[i] = true
	if _targetIndexSet.size() == 1:
		_destinationIndicesQueue = indices
	else:
		var isDesc := _trainDirection == Event37Data.TRAIN_DIRECTION.UP
		var minIndex: int = indices[0]
		var maxIndex: int = indices[-1]
		if _currentBuildingIdx < minIndex:
			_destinationIndicesQueue = [maxIndex]
		elif _currentBuildingIdx > maxIndex:
			_destinationIndicesQueue = [minIndex]
		elif isDesc:
			_destinationIndicesQueue = [minIndex, maxIndex]
		else:
			_destinationIndicesQueue = [maxIndex, minIndex]
	if _scrollList:
		_scrollList.scroll_enabled = false
	_trainAnimCallback = callback
	_visitedIndices = []
	_currentSpeed = 0
	resetQuickFinish()
	_startDequeue()
	Event37Widgets.visibleThenFadeIn(_layoutQuickFinish)
	_sfxTravelId = Sound.playSoundEffect(SoundEffects.event28_travel_once, true)


func _startDequeue() -> void:
	moveTrainToBuilding(_destinationIndicesQueue.pop_front())


func onMoveThrough(buildingIdx: int) -> void:
	if not _targetIndexSet.has(buildingIdx) or _visitedIndices.has(buildingIdx):
		return
	_visitedIndices.append(buildingIdx)
	var building = _buildings[buildingIdx]
	var isLast := _visitedIndices.size() >= _targetIndexSet.size()
	_currentBuildingIdx = buildingIdx
	if is_instance_valid(building):
		building.runAnimDropRewards()
	if _targetBuildingIdx == buildingIdx and not _destinationIndicesQueue.is_empty():
		_startDequeue()
		return
	if not isLast:
		return
	Event37Widgets.fadeOutThenHide(_layoutQuickFinish)
	get_tree().create_timer(1.0).timeout.connect(func():
		if not is_instance_valid(self):
			return
		if _trainAnimCallback.is_valid():
			_trainAnimCallback.call()
		if _scrollList:
			_scrollList.scroll_enabled = true)
	if _sfxTravelId >= 0:
		Sound.stopEffect(_sfxTravelId)
		_sfxTravelId = -1


func _onQuickFinishPressed() -> void:
	setQuickFinishEnabled(true)
	if SystemModule.getInstance().has_method("sendClientLogRequest"):
		SystemModule.getInstance().call("sendClientLogRequest", "Event37SkipAnim")
	Event37Widgets.fadeOutThenHide(_layoutQuickFinish)


# ──────────────────────── intro ────────────────────────

func runIntro(callback: Callable) -> void:
	_introDoneCallback = callback
	for i in _buildings.size():
		_buildings[i].resetCCSAnimPopupReward(true)
		_buildings[i].randomPopupReward(i * 0.13)
	var time := 2.0
	get_tree().create_timer(0.2).timeout.connect(func():
		if is_instance_valid(self):
			scrollToPercentEaseInOut(time))
	get_tree().create_timer(time + 0.3).timeout.connect(func():
		if is_instance_valid(self) and _introDoneCallback.is_valid():
			_introDoneCallback.call())


func scrollToPercentEaseInOut(duration: float) -> void:
	_introElapsed = 0
	_introDuration = duration


func _updateScroll(dt: float) -> void:
	_introElapsed += dt
	var t := minf(_introElapsed / _introDuration, 1.0)
	var eased := 4 * t * t * t if t < 0.5 else 1 - pow(-2 * t + 2, 3) / 2  # meow.math.easeCubicInOut
	_scrollToPercent(100 * eased, 0)
	if t >= 1:
		_introElapsed = -1
