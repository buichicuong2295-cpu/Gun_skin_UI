## EndlessBossMapProgress — ported from src/game/endless-boss/view/home/EndlessBossMapProgress.js (layout
## Ccs.EndlessBossMapProgress, the _mapProgress placeholder of the home tab)
## The ascension ("Đại hải trình") bar of the boss lobby: a frame of 4 clear cells (node[0..3]) + node[4] peeking
## under the chest; the chest is the next milestone with gifts (server). The current map runs the progress inside the
## frame, the frame is pushed left only on its last cell (see _getMapWindow). Not in the ascension -> the whole
## frame_ava_map bar hides.
## Coordinates: the x of a cell is its centre in _imgMapProgressRow (position.x + pivot_offset.x, the Cocos x).
class_name EndlessBossMapProgress
extends BaseNode

const SLIDE_DURATION := 0.4
## a chain of many maps: each step faster so the total stays under this (the frame pushes not counted)
const MAX_TOTAL_SLIDE_DURATION := 2.0
## pause once the progress reached the chest, before it shakes
const CHEST_SHAKE_DELAY := 0.2
## swing (degrees) of the chest before the milestone popup
const CHEST_SHAKE_ANGLE := 12.0
## the shortest fill (= the 2 scale9 caps), hidden under the stage before map 1
const MIN_FILL_WIDTH := 12.0
## the bar fades in when entering the ascension
const ENTER_FADE_DURATION := 0.3
## the fill stops a bit left of the node centre
const FILL_END_OFFSET := 3.0
## the colour of the maps not reached (CCS)
const FUTURE_NODE_COLOR := Color8(150, 160, 200)
## gap between the right edge of _imgMapStage and node[0]
const STAGE_GAP := 2.0
## base_4.png is bevelled: ~10 px transparent on the left at the node centre height
const CHEST_BGR_EDGE_INSET := 10.0
## sibling order in _imgMapProgressRow (track / fill keep 0)
const Z_ORDER := {GLOW = 1, NODE = 2, COVER = 3}

var _manager: EndlessBossManager = null
var _data: EndlessBossData = null
var _mapNodes: Array = []
var _mapNodeTexts: Array = []
## the map drawn on the bar (0 = not drawn)
var _shownMap := 0
## the loop of _shownMap (map 0 when just entered counts as loop 1)
var _shownLoop := 0
## the map at the frame start (node[0])
var _shownStart := 0
## the maps of the loop the shown frame belongs to (passing a loop 200 -> 1: the old frame keeps the old loop until
## pushed to the new one)
var _shownMapsInLoop := 0
## px the frame is shifted left from its base (only the last step before the chest)
var _shownOffsetX := 0.0
## seen not in the ascension yet -> entering it plays from before map 1 instead of snapping
var _isBeforeAscension := false
## the chest milestone shown (0 = none); the frame doesn't go past it
var _chestMap := 0
## the milestone before the chest one (0 = none): the progress segment starts right after it
var _prevChestMap := 0
## the chest milestone of the shown frame: passing a milestone _chestMap changes at once, the old frame (not pushed
## yet) still stops at the old one, without showing the maps after it
var _shownChestMap := 0
## base x of the nodes (laid out on the stage and the chest), null until laid out
var _mapNodeBaseX = null
var _finalOffsetX := 0.0
var _mapNodeGlowY := 0.0
var _mapChestGlowPos := Vector2.ZERO
var _mapNodeGlowOverX := 0.0
var _isUpdatingGlowLayer := false
## sliding / replaying milestones -> reload() must not draw over the bar
var _isSlidingMapProgress := false
var _fillTween: Tween = null


static func adoptFrom(placeholder: Control) -> EndlessBossMapProgress:
	var m := EndlessBossMapProgress.new()
	EventUiUtils.adopt(m, placeholder)
	m._initProgress()
	return m


func _initProgress() -> void:
	_manager = EndlessBossManager.getInstance()
	_data = _manager.getData()
	for i in 5:
		_mapNodes.append(ui("_imgMapNode%d" % i))
		_mapNodeTexts.append(ui("_txtMapNode%d" % i))
	set_process(false)


## draws the bar again from the ScenarioInfo. animate: just won (1 or more maps) -> the progress runs to the current
## map; callback: once the bar is done (at once when there is nothing to play)
func reload(animate: bool = false, callback: Callable = Callable()) -> void:
	if not _drawMapProgress(animate, callback):
		_call(callback)


## slides the bar to the milestone map the server sent, then shakes the chest. Labels / chest follow the milestone
## played; the reload() at the end of the chain sets them back from the ScenarioInfo
func playMilestone(milestone: EndlessBossData.AscensionMilestone, callback: Callable = Callable()) -> void:
	(ui("_imgMapProgressBgr") as Control).visible = true
	_setAscensionLoopText(milestone.loop)
	_setMapChest(milestone.map, milestone.prevMap)
	# shake the chest before the popup: already standing on the milestone map there is no progress step to run
	_slideMapProgressTo(milestone.loop, milestone.map, func():
		_later(CHEST_SHAKE_DELAY, func(): _playMapChestShake(callback)))


func getMapChest() -> Control:
	return ui("_imgMapChest")


## (tests)
func getShownMap() -> int: return _shownMap
func getShownLoop() -> int: return _shownLoop
func getShownStart() -> int: return _shownStart
func isSliding() -> bool: return _isSlidingMapProgress


## true when sliding (the callback is called once done)
func _drawMapProgress(animate: bool, callback: Callable) -> bool:
	# in the play layer (reloadAll from an inventory response, e.g. a milestone box opened) -> not drawn: snapping to
	# the current map leaves nothing to play on exit. Waiting for the gifts / sliding / replaying milestones neither.
	if _isInPlayLayer() or _data.hasAscensionMilestones() or _isSlidingMapProgress \
			or _manager.isPlayingAscensionMilestones():
		return false
	# (the anchored positions are real only in the tree)
	if not is_inside_tree():
		return false
	var isAscension := _data.isInAscensionLoop()
	(ui("_imgMapProgressBgr") as Control).visible = isAscension
	if not isAscension:
		_shownMap = 0
		_isBeforeAscension = true
		return false
	_setAscensionLoopText(_data.getAscensionLoop())
	_setMapChest(_data.getNextMilestoneMap(), _data.getPrevMilestoneMap())
	var loop := _data.getAscensionLoop()
	var map := _data.getAscensionMap()
	_initMapProgressLayout()
	var mapWindow := _getMapWindow(map, _data.getAscensionMapsInLoop(loop))
	# the loop compared too: exactly one loop played in a row gives the same map and frame but must still play
	if loop == _shownLoop and map == _shownMap and mapWindow.start == _shownStart \
			and is_equal_approx(mapWindow.offsetX, _shownOffsetX):
		return false
	if not animate:
		_snapMapProgressTo(loop, map)
		return false
	_slideMapProgressTo(loop, map, callback)
	return true


func _isInPlayLayer() -> bool:
	var playLayer = _manager.getPlayLayer()
	# (the play layer is queued for deletion before onPlayLayerExit: the JS removes it from its parent first)
	return playLayer != null and is_instance_valid(playLayer) and playLayer.get_parent() != null \
		and not playLayer.is_queued_for_deletion()


## 2 digits like "Màn X" (EndlessBossUtils.formatDisplayScenario)
func _setAscensionLoopText(loop: int) -> void:
	(ui("_txtAscensionLoop") as Label).text = str(loop).pad_zeros(2)


## map: the chest milestone (0 = none -> chest hidden), prevMap: the one before (0 = none)
func _setMapChest(map: int, prevMap: int) -> void:
	_chestMap = map
	_prevChestMap = prevMap
	(ui("_nodeMapChest") as Control).visible = map > 0
	(ui("_txtMapChestLevel") as Label).text = str(map)


## map 0 = before map 1 (just entered the ascension, no node reached)
func _snapMapProgressTo(loop: int, map: int) -> void:
	_initMapProgressLayout()
	_isBeforeAscension = false
	# map 0 = before map 1 of loop 1 (even when the play layer already went on to a later loop)
	_shownLoop = loop if map > 0 else 1
	_shownMapsInLoop = _data.getAscensionMapsInLoop(_shownLoop)
	var mapWindow := _getMapWindow(map, _shownMapsInLoop)
	_shownMap = map
	_shownStart = mapWindow.start
	_shownOffsetX = mapWindow.offsetX
	_shownChestMap = _chestMap
	_resetMapNodes()
	_setMapNodes()
	_setMapProgressFill(_getMapSlot(map, _shownStart), 0)


## runs map by map from (_shownLoop, _shownMap) to (loop, map) (forward, a loop wraps 200 -> 1). Every map plays;
## many maps run each step faster so the chain stays under MAX_TOTAL_SLIDE_DURATION.
## loop: the loop of the map (a milestone on the last map of a loop: the server is on the next loop already)
func _slideMapProgressTo(loop: int, map: int, callback: Callable = Callable()) -> void:
	_initMapProgressLayout()
	# just went from the base maps into the ascension: the bar before map 1, played from there
	var isEnteringAscension := _shownMap <= 0 and _isBeforeAscension
	if isEnteringAscension:
		_snapMapProgressTo(1, 0)
		var bgr: Control = ui("_imgMapProgressBgr")
		bgr.modulate.a = 0
		bgr.create_tween().tween_property(bgr, "modulate:a", 1.0, ENTER_FADE_DURATION)
	var canSlide := _shownMap > 0 or isEnteringAscension
	var steps := _countMapsTo(loop, map) if canSlide else 0
	if steps <= 0:
		_snapMapProgressTo(loop, map)
		_call(callback)
		return
	var duration := minf(SLIDE_DURATION, MAX_TOTAL_SLIDE_DURATION / steps)
	_isSlidingMapProgress = true
	_slideNext(steps, duration, callback)


func _slideNext(remain: int, duration: float, callback: Callable) -> void:
	if remain <= 0:
		_isSlidingMapProgress = false
		_call(callback)
		return
	var next := _shownMap + 1
	if next > _data.getAscensionMapsInLoop(_shownLoop):
		next = 1
		_shownLoop += 1
	var mapsInLoop := _data.getAscensionMapsInLoop(_shownLoop)
	_playMapProgressStep(next, mapsInLoop, duration, func(): _slideNext(remain - 1, duration, callback))


## the maps to run from (_shownLoop, _shownMap) to (loop, map), negative when going back
func _countMapsTo(loop: int, map: int) -> int:
	if loop <= _shownLoop:
		return map - _shownMap if loop == _shownLoop else -1
	var count := _data.getAscensionMapsInLoop(_shownLoop) - _shownMap + map
	for l in range(_shownLoop + 1, loop):
		count += _data.getAscensionMapsInLoop(l)
	return count


## the frame of the bar: the map at its start (node[0]) + its shift left. Depends only on (map, previous milestone,
## chest milestone) - all from the server -> reopening the lobby gives the same frame as while running.
## The segment to the chest starts right after the previous milestone. The frame turns pages of 4 maps from the
## segment start: the current map running to node[4] (under the chest) turns the page so it is back on node[0]. The
## frame doesn't go past the chest: node[4] is at most milestone - 1. On milestone - 1 the last push is not a whole
## cell, just enough for milestone - 1 to show clearly, as far from the chest base edge as 2 nodes from each other.
## E.g. milestone 10: 1..4 -> [1-5], 5..8 -> [5-9], 9..10 -> [5-9] shifted left; milestone 20: 11..14 -> [11-15] ...
func _getMapWindow(map: int, mapsInLoop: int) -> Dictionary:
	map = maxi(map, 1)
	var lastNode := _mapNodes.size() - 1
	var first := mini(_prevChestMap + 1, map)
	var start := first + int(floor(float(map - first) / lastNode)) * lastNode
	if _chestMap <= 0:
		# no more milestones: node[3] at most the last map of the loop
		return {start = maxi(maxi(mini(start, mapsInLoop + 1 - lastNode), map - lastNode), 1), offsetX = 0.0}
	var finalStart := _chestMap - 1 - lastNode
	if map >= _chestMap - 1 and finalStart >= first:
		return {start = finalStart, offsetX = _finalOffsetX}
	# milestones close together (segment < 5 maps): the segment start stays on node[0], not back on the previous one
	return {start = maxi(mini(start, maxi(finalStart, first)), 1), offsetX = 0.0}


## node[0..3] are the 4 clear cells, node[4] peeks under the chest; the slot after them is the milestone on the chest
func _getChestSlot() -> int:
	return _mapNodes.size()


## the slot of the map in the frame: -1 before map 1, 0..4 a node, _getChestSlot() the chest (the map is the
## milestone, or past the frame - passing a milestone before the old frame is pushed)
func _getMapSlot(map: int, start: int) -> int:
	var total := _shownMapsInLoop
	if map <= 0:
		return -1
	var slot := posmod(map - start + total, total)
	if slot >= _getMapNodeCount(start):
		return _getChestSlot()
	return slot


## the nodes shown at the frame start: they stop before the chest milestone the shown frame was built on
## (_shownChestMap), at most all of them. Wraps the loop: passing 200 -> 1 the old frame is still 196..
func _getMapNodeCount(start: int) -> int:
	var total := _shownMapsInLoop
	var chestOffset := posmod(_shownChestMap - start + total, total) if _shownChestMap > 0 else total
	return mini(chestOffset, _mapNodes.size())


## the x (in _imgMapProgressRow) of a slot of the shown frame, the chest slot is the milestone number on the chest
func _getMapSlotX(slot: int) -> float:
	if slot < 0:
		return _cx(ui("_imgMapStage"))
	if slot < _getChestSlot():
		return _mapNodeBaseX[slot] - _shownOffsetX
	return _getChestLevelPos().x


## the centre of the milestone number (child of _imgMapChest) in _imgMapProgressRow, from the base positions (not the
## global transform: no shift while the chest pops / shakes)
func _getChestLevelPos() -> Vector2:
	var chest: Control = ui("_imgMapChest")
	var level: Control = ui("_imgMapChestLevel")
	return (ui("_nodeMapChest") as Control).position + chest.position + level.position + level.pivot_offset


func _initMapProgressLayout() -> void:
	if _mapNodeBaseX != null:
		return
	_mapNodeBaseX = _layoutMapNodes()
	# the last step: the gap between node[4] (milestone - 1) and the chest base edge = the gap between 2 nodes
	var baseX: Array = _mapNodeBaseX
	var step: float = baseX[1] - baseX[0]
	var chestBgrLeft: float = (ui("_nodeMapChest") as Control).position.x + _boxOf(ui("_imgMapChestBgr")).position.x \
		+ CHEST_BGR_EDGE_INSET
	var finalX: float = chestBgrLeft - step + (_mapNodes[0] as Control).size.x * 0.5
	_finalOffsetX = maxf(baseX[baseX.size() - 1] - finalX, 0)
	# the CCS adds the glow between node0 and node1 -> it covers node0. Re-ordered: fill < glow < node < stage/chest
	# (the nodes slide under the stage when the frame is pushed, node4 peeks under the chest)
	var glow: Control = ui("_imgMapNodeGlow")
	EventUiUtils.setLocalZOrder(glow, Z_ORDER.GLOW)
	_mapNodeGlowY = glow.position.y
	_mapChestGlowPos = (ui("_imgMapChestGlow") as Control).position
	for node in _mapNodes:
		EventUiUtils.setLocalZOrder(node, Z_ORDER.NODE)
	EventUiUtils.setLocalZOrder(ui("_imgMapStage"), Z_ORDER.COVER)
	EventUiUtils.setLocalZOrder(ui("_nodeMapChest"), Z_ORDER.COVER)


## the nodes spread evenly between _imgMapStage and the chest instead of the hand placed CCS x: node[0] next to the
## right edge of the stage, node[4] centred on the left edge of the chest base (half showing). Returns their x
func _layoutMapNodes() -> Array:
	var stageBox := _boxOf(ui("_imgMapStage"))
	var chestBgrBox := _boxOf(ui("_imgMapChestBgr"))
	var firstX: float = stageBox.end.x + (_mapNodes[0] as Control).size.x * 0.5 + STAGE_GAP
	var lastX: float = (ui("_nodeMapChest") as Control).position.x + chestBgrBox.position.x
	var step := (lastX - firstX) / (_mapNodes.size() - 1)
	var out := []
	for i in _mapNodes.size():
		var x := firstX + step * i
		_setCx(_mapNodes[i], x)
		out.append(x)
	return out


## the bounding box of a child in its parent (the scale around the pivot)
static func _boxOf(c: Control) -> Rect2:
	var s := c.size * c.scale
	return Rect2(c.position + c.pivot_offset * (Vector2.ONE - c.scale), s)


static func _cx(c: Control) -> float:
	return c.position.x + c.pivot_offset.x


static func _setCx(c: Control, x: float) -> void:
	c.position.x = x - c.pivot_offset.x


func _resetMapNodes() -> void:
	for i in _mapNodes.size():
		var node: Control = _mapNodes[i]
		_killTween(node)
		_setCx(node, _mapNodeBaseX[i] - _shownOffsetX)
		node.scale = Vector2.ONE
		node.modulate.a = 1


## numbers, images, colours, shown / hidden nodes + the glow from _shownStart / _shownMap
func _setMapNodes() -> void:
	var total := _shownMapsInLoop
	var start := _shownStart
	var currentSlot := _getMapSlot(_shownMap, start)
	var nodeCount := _getMapNodeCount(start)
	for i in _mapNodes.size():
		var node: Control = _mapNodes[i]
		var map := start + i
		# node[4] under the chest: neither the milestone (on the chest already) nor a map of the next loop
		node.visible = map <= total and i < nodeCount
		(_mapNodeTexts[i] as Label).text = str(_wrapMap(map))
		_setMapNodeStyle(node, i, currentSlot)
	_setMapNodeGlow(currentSlot, 0)


func _setMapNodeStyle(node: Control, slot: int, currentSlot: int) -> void:
	var texture := "endless-boss-lobby/map/icon_map_2.png" if slot == currentSlot else "endless-boss-lobby/map/icon_map_1.png"
	UIUtils.loadTexture(node, texture)
	var c := FUTURE_NODE_COLOR if slot > currentSlot else Color.WHITE
	node.modulate = Color(c.r, c.g, c.b, node.modulate.a)


## duration 0 = at once
func _setMapNodeGlow(slot: int, duration: float) -> void:
	var glow: Control = ui("_imgMapNodeGlow")
	var chestGlow: Control = ui("_imgMapChestGlow")
	var chestSlot := _getChestSlot()
	var isChest := slot == chestSlot
	var isFromChest := chestGlow.visible and not glow.visible
	_killTween(glow)
	_isUpdatingGlowLayer = false
	set_process(false)
	glow.modulate.a = 1
	chestGlow.position = _mapChestGlowPos
	chestGlow.visible = isChest
	if duration <= 0:
		glow.visible = slot >= 0 and not isChest
		_setCx(glow, _getMapSlotX(slot))
		glow.position.y = _mapNodeGlowY
		return
	glow.visible = slot >= 0
	if not isChest and not isFromChest:
		var t := _newTween(glow)
		t.tween_property(glow, "position", Vector2(_getMapSlotX(slot) - glow.pivot_offset.x, _mapNodeGlowY), duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	# in / out of the milestone: the node glow moves between the milestone number on the chest and the node. Past
	# the last node (the chest edge) the glow in the chest takes over (above the chest image, under the number) -> as
	# one glow going straight in
	if isFromChest:
		glow.position = _getChestLevelPos() - glow.pivot_offset
	_mapNodeGlowOverX = _getMapSlotX(chestSlot - 1)
	_updateMapNodeGlowLayer()
	_isUpdatingGlowLayer = true
	set_process(true)
	var target := (_getChestLevelPos() - glow.pivot_offset) if isChest \
		else Vector2(_getMapSlotX(slot) - glow.pivot_offset.x, _mapNodeGlowY)
	var t2 := _newTween(glow)
	t2.tween_property(glow, "position", target, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t2.tween_callback(func(): _setMapNodeGlow(slot, 0))


func _process(_dt: float) -> void:
	if _isUpdatingGlowLayer:
		_updateMapNodeGlowLayer()


## the sibling order can only lift the node glow above the whole chest group (over the number), not between the chest
## image and its number. So past the last node the node glow hides and the chest glow shows at the same place.
func _updateMapNodeGlowLayer() -> void:
	var glow: Control = ui("_imgMapNodeGlow")
	var chestGlow: Control = ui("_imgMapChestGlow")
	var isOver := _cx(glow) > _mapNodeGlowOverX
	glow.modulate.a = 0.0 if isOver else 1.0
	chestGlow.visible = isOver
	if isOver:
		# the chest doesn't pop / turn now (it shakes only once on the milestone) -> the base offsets map the position
		var chest: Control = ui("_imgMapChest")
		var glowCentre := glow.position + glow.pivot_offset
		chestGlow.position = glowCentre - (ui("_nodeMapChest") as Control).position - chest.position - chestGlow.pivot_offset


## one map: the progress to the new map in the shown frame; a new frame -> the frame is pushed left (a page turn:
## the nodes slide under _imgMapStage and fade; the last step: only a few px).
## mapsInLoop: the maps of the loop of the map (not _shownMapsInLoop right after a loop wrap)
func _playMapProgressStep(map: int, mapsInLoop: int, duration: float, callback: Callable) -> void:
	var prevStart := _shownStart
	var mapWindow := _getMapWindow(map, mapsInLoop)
	var start: int = mapWindow.start
	# prevStart is of the shown frame -> wrapped with the loop of that frame
	var shift := posmod(start - prevStart + _shownMapsInLoop, _shownMapsInLoop)
	var isPushing: bool = shift > 0 or not is_equal_approx(mapWindow.offsetX, _shownOffsetX)
	# the frame kept: follows the new chest at once; pushed: the old frame still stops at the old chest
	if not isPushing:
		_shownChestMap = _chestMap
		_shownMapsInLoop = mapsInLoop
	var slot := _getMapSlot(map, prevStart)
	# the nodes keep the old map state, the glow slides with the fill to the new map, the images / colours change
	# once there
	_resetMapNodes()
	_setMapNodes()
	_shownMap = map
	# passing a milestone: the fill is on the chest already -> the frame is pushed at once
	var fill: Control = ui("_imgMapProgressFill")
	var progressDuration := duration if absf(_getMapFillWidth(slot) - fill.size.x) > 1 else 0.0
	_setMapProgressFill(slot, progressDuration)
	_setMapNodeGlow(slot, progressDuration)
	if slot < _getChestSlot():
		_popNode(_mapNodes[slot], progressDuration)
	if not isPushing:
		_later(progressDuration, func():
			_setMapNodes()
			_call(callback))
		return
	_later(progressDuration, func(): _pushFrame(map, mapsInLoop, start, shift, mapWindow.offsetX, duration, callback))


func _pushFrame(map: int, mapsInLoop: int, start: int, shift: int, offsetX: float, duration: float,
		callback: Callable) -> void:
	_setMapNodes()
	var baseX: Array = _mapNodeBaseX
	var hiddenX := _cx(ui("_imgMapStage"))
	_shownChestMap = _chestMap
	_shownMapsInLoop = mapsInLoop
	var newSlot := _getMapSlot(map, start)
	var newNodeCount := _getMapNodeCount(start)
	_resetMapNodes()
	_shownOffsetX = offsetX
	for i in _mapNodes.size():
		var node: Control = _mapNodes[i]
		var isOut := i < shift
		var targetX: float = hiddenX if isOut else baseX[i - shift] - offsetX
		var t := _newTween(node)
		t.tween_property(node, "position:x", targetX - node.pivot_offset.x, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if isOut:
			t.parallel().tween_property(node, "modulate:a", 0.0, duration)
			continue
		# passing a milestone: the maps after the old one were hidden in the old frame -> they fade in and slide in
		# from behind the chest like the others
		var isComingIn := not node.visible and i - shift < newNodeCount and start + i - shift <= mapsInLoop
		if isComingIn:
			node.visible = true
			_setMapNodeStyle(node, i - shift, newSlot)
			node.modulate.a = 0
			t.parallel().tween_property(node, "modulate:a", 1.0, duration)
	_setMapProgressFill(newSlot, duration)
	_setMapNodeGlow(newSlot, duration)
	_later(duration, func():
		_resetMapNodes()
		_shownStart = start
		_setMapNodes()
		# the nodes just showing on the right
		for i in _mapNodes.size():
			if i < _mapNodes.size() - shift:
				continue
			var node: Control = _mapNodes[i]
			node.modulate.a = 0
			_newTween(node).tween_property(node, "modulate:a", 1.0, duration * 0.5)
		if newSlot < _getChestSlot():
			_popNode(_mapNodes[newSlot], 0)
		_call(callback))


## delay, then 1.2 and back (the node reached)
func _popNode(node: Control, delay: float) -> void:
	var t := _newTween(node)
	if delay > 0:
		t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE * 1.2, 0.1)
	t.tween_property(node, "scale", Vector2.ONE, 0.15)


## the fill length from the bar start to `slot`
func _getMapFillWidth(slot: int) -> float:
	var fill: Control = ui("_imgMapProgressFill")
	return maxf(_getMapSlotX(slot) - fill.position.x - FILL_END_OFFSET, MIN_FILL_WIDTH)


## duration 0 = at once (sine in-out)
func _setMapProgressFill(slot: int, duration: float) -> void:
	var fill: Control = ui("_imgMapProgressFill")
	var width := _getMapFillWidth(slot)
	if _fillTween:
		_fillTween.kill()
		_fillTween = null
	if duration <= 0:
		fill.size.x = width
		return
	_fillTween = fill.create_tween()
	_fillTween.tween_property(fill, "size:x", width, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## the map in 1.._shownMapsInLoop
func _wrapMap(map: int) -> int:
	var total := _shownMapsInLoop
	return posmod(map - 1 + total, total) + 1 if total > 0 else map


## the chest pops, swings left / right and comes back
func _playMapChestShake(callback: Callable) -> void:
	var chest: Control = ui("_imgMapChest")
	var swing := 0.06
	_killTween(chest)
	var t := _newTween(chest)
	chest.rotation_degrees = 0
	chest.scale = Vector2.ONE
	t.tween_property(chest, "scale", Vector2.ONE * 1.15, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 2:
		t.tween_property(chest, "rotation_degrees", CHEST_SHAKE_ANGLE, swing)
		t.tween_property(chest, "rotation_degrees", -CHEST_SHAKE_ANGLE, swing * 2)
		t.tween_property(chest, "rotation_degrees", 0.0, swing)
	t.tween_property(chest, "scale", Vector2.ONE, 0.1)
	t.tween_callback(func(): _call(callback))


# ──────────────────────── helpers ────────────────────────

## node.runAction: the tweens of a node run together (as cc actions); stopAllActions = _killTween
func _newTween(node: Node) -> Tween:
	var t := node.create_tween()
	var list: Array = node.get_meta(&"_ebMapTweens") if node.has_meta(&"_ebMapTweens") else []
	list = list.filter(func(x): return x is Tween and (x as Tween).is_valid())
	list.append(t)
	node.set_meta(&"_ebMapTweens", list)
	return t


static func _killTween(node: Node) -> void:
	if not node.has_meta(&"_ebMapTweens"):
		return
	for t in node.get_meta(&"_ebMapTweens"):
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	node.set_meta(&"_ebMapTweens", [])


## scheduleOnce
func _later(delay: float, cb: Callable) -> void:
	if delay <= 0:
		cb.call()
		return
	create_tween().tween_interval(delay).finished.connect(cb)


static func _call(cb: Callable) -> void:
	if cb.is_valid():
		cb.call()
