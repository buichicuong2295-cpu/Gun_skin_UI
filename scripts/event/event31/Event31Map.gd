## Event31Map — ported from src/game/event/event31/view/Event31Map.js (+ Event31Cell.js): the island grid. Cells are
## bridge tiles; a turn drops a hammer on each built cell, then the cell smokes and throws its gift; a finished
## bridge makes the character jump along the shortest path to the top.
## Adopted from Event31Popup's nested "_map" (origin = the Cocos position, _panelContainer centred on it).
class_name Event31Map
extends BaseNode

var _cellSize := Vector2.ZERO
var _dataCells: Array = []
var _nRow := 0
var _nCol := 0
var _cells: Array = []  # Cell[]
var _panelContainer: Control
var _panelCells: Control
var _lineRow: Control
var _lineCol: Control
var _character: Event31Parts.Character
var _characterTo: Control
var _characterInitPos := Vector2.ZERO
var _characterToPos := Vector2.ZERO
var _path: Array = []
var _curId := 0
var _finishedCallback: Callable
var _lines: Array = []
var _characterLayout := []  # offsets of the character in its layout (ccui.helper.doLayout puts it back there)


static func adoptFrom(placeholder: Control) -> Event31Map:
	var m := Event31Map.new()
	EventUiUtils.adopt(m, placeholder)
	m._panelContainer = m.ui("_panelContainer")
	m._panelCells = m.ui("_panelCells")
	m._lineRow = m.ui("_lineRow")
	m._lineCol = m.ui("_lineCol")
	m._characterTo = m.ui("_characterTo")
	m._character = Event31Parts.Character.new()
	EventUiUtils.adopt(m._character, m.ui("_character"))
	m._character._bind()
	var c := m._character
	m._characterLayout = [c.offset_left, c.offset_top, c.offset_right, c.offset_bottom]
	return m


## setMapContentSize(size): the container takes the map panel's size around the same centre
func setMapContentSize(s: Vector2) -> void:
	var c := _panelContainer.position + _panelContainer.pivot_offset
	_panelContainer.size = s
	_panelContainer.pivot_offset = s * 0.5
	_panelContainer.position = c - s * 0.5
	_character.offset_left = _characterLayout[0]
	_character.offset_top = _characterLayout[1]
	_character.offset_right = _characterLayout[2]
	_character.offset_bottom = _characterLayout[3]
	_characterInitPos = _character.position
	_characterToPos = _characterTo.position


## cells: int[][] (Event31Data.getMapData), cellSize: square tile size
func setMap(cells: Array, cellSize: Vector2) -> void:
	if cells.is_empty():
		return
	_dataCells = cells
	_cellSize = cellSize
	_nRow = cells.size()
	_nCol = cells[0].size() if not cells[0].is_empty() else 0
	for c in _panelCells.get_children():
		c.queue_free()
	for l in _lines:
		if is_instance_valid(l):
			l.queue_free()
	_lines = []
	reset()
	_cells = []
	for i in _nRow * _nCol:
		var x := i / _nRow
		var y := i % _nRow
		var cell := Cell.create()
		_panelCells.add_child(cell)
		cell.setContainerSize(cellSize)
		cell.setState(cells[x][y])
		cell.set2DPosition(x, y)
		EventUiUtils.setLocalZOrder(cell, x)
		_cells.append(cell)
	var center := _panelCells.size * 0.5
	EventUiUtils.layoutGrid(_cells, center, cellSize.x, cellSize.y, _nCol, _nRow)
	UIUtils.setCocosWidth(_lineRow, cellSize.x * _nRow)
	UIUtils.setCocosWidth(_lineCol, cellSize.x * _nRow)
	for i in _nRow + 1:
		_addLine(_lineRow, true, i)
		_addLine(_lineCol, false, i)


## addLineRow / addLineCol: copies of the template lines on the grid edges
func _addLine(template: Control, isRow: bool, i: int) -> void:
	var center := _panelCells.size * 0.5
	var yFirst := center.y + _cellSize.y * _nRow * 0.5
	var xFirst := center.x - _cellSize.x * _nRow * 0.5
	var line := template.duplicate() as Control
	line.visible = true
	_panelCells.add_child(line)
	EventUiUtils.setLocalZOrder(line, 100)
	line.set_anchors_preset(Control.PRESET_TOP_LEFT)
	line.size = template.size
	if isRow:
		EventUiUtils.setPos(line, Vector2(xFirst, yFirst - _cellSize.y * i))
	else:
		EventUiUtils.setPos(line, Vector2(xFirst + _cellSize.x * i, yFirst))
	_lines.append(line)


func reset() -> void:
	for cell in _cells:
		if is_instance_valid(cell):
			cell.reset()
	_character.position = _characterInitPos


func getCell(row: int, col: int) -> Cell:
	var index := row * _nCol + col
	return _cells[index] if index >= 0 and index < _cells.size() else null


## cells: Event31Data.CellBuiltData[] built this turn
func opens(cells: Array) -> void:
	for data in cells:
		var cell: Cell = _cells[data.getIndex()] if data.getIndex() < _cells.size() else null
		if cell:
			addHammer(cell)
			cell.setGiftData(data.getGifts())


func addHammer(cell: Cell) -> void:
	if not cell:
		return
	var hammer := Event31Parts.Hammer.create()
	_panelCells.add_child(hammer)
	hammer.position = cell.position
	EventUiUtils.setLocalZOrder(hammer, 1000)
	hammer.play(func():
		hammer.queue_free()
		cell.open())


func playEffectFinish(path: Array, finishedCallback: Callable) -> void:
	_path = path
	_curId = 0
	_finishedCallback = finishedCallback
	_character.playAnimJump()
	jump()


func _jumpTo(target: Vector2, onDone: Callable) -> void:
	var from := _character.position
	var t := _character.create_tween()
	t.tween_method(func(k: float):  # cc.jumpTo(0.35, pos, 50, 1)
		_character.position = from.lerp(target, k) + Vector2(0, -50 * 4 * k * (1 - k)), 0.0, 1.0, 0.35)
	t.tween_callback(onDone)


func jumpToTarget() -> void:
	_character.playAnimIdle()
	Sound.playSoundEffect(SoundEffects.event31_xay_xong_cau)
	_jumpTo(_characterToPos, playHappyAnim)


func playHappyAnim() -> void:
	_character.playAnimHappy(func():
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(self) and _finishedCallback.is_valid():
				_finishedCallback.call()))


func jumpFished() -> void:
	_curId += 1
	if _curId >= _path.size():
		jumpToTarget()
	else:
		jump()


func jump() -> void:
	Sound.playSoundEffect(SoundEffects.event31_noc_qua_cau)
	_character.playCCSAnimIdle()
	var cell := getCell(_path[_curId][0], _path[_curId][1])
	var g: Vector2 = cell.get_global_transform().origin if cell else Vector2.ZERO
	var target := _panelContainer.get_global_transform().affine_inverse() * g
	_jumpTo(target, func():
		if cell:
			cell.playEffectPlayerJump()
		jumpFished())


func changeMap() -> void:
	var mapInfo := Event31Data.getInstance().getCurrentMapConfig()
	var cells := Event31Data.getInstance().getMapData()
	if not mapInfo:
		return
	for i in _cells.size():
		var cell: Cell = _cells[i]
		if cell:
			cell.setState(cells[i / _nRow][i % _nRow])
			cell.setMapInfo(mapInfo)


# ──────────────────────── Event31Cell (layout Ccs.Event31Cell) ────────────────────────

class Cell extends BaseNode:
	var _gift = null  # EventGiftData
	var _mapID := 0
	var _row := -1
	var _col := -1
	var _panelContainer: Control
	var _imgBgr: Control
	var _imgBridge: Control
	var _spriteSmoke: Sprite2D

	static func create() -> Cell:
		var c := Cell.new()
		c.syncAllChild(Ccs.Event31Cell)
		c.size = Vector2.ZERO
		c._panelContainer = c.ui("_panelContainer")
		c._imgBgr = c.ui("_imgBgr")
		c._imgBridge = c.ui("_imgBridge")
		c._spriteSmoke = c.ui("_spriteSmoke")
		GameUtils.initPressableWidget(c._panelContainer, func():
			var popup = Event31Module.getInstance().getPopup()
			if popup:
				popup.showPopupGift(GameUtils.getWorldPosition(c), Event31Data.getInstance().getCellBuiltData(c._row, c._col)))
		c._spriteSmoke.visible = false
		c.ui("_nodeItem").visible = false
		c.setMapInfo(Event31Data.getInstance().getCurrentMapConfig())
		return c

	## setContentSize(size) on the container (centre kept) + imgBgr fills it
	func setContainerSize(s: Vector2) -> void:
		_panelContainer.size = s
		_panelContainer.pivot_offset = s * 0.5
		_panelContainer.position = -s * 0.5
		_imgBgr.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_imgBgr.position = Vector2.ZERO
		_imgBgr.size = s

	## UIUtils.setContainer: the Cocos width / height of the cell
	func getContentSize() -> Vector2:
		return _panelContainer.size

	func setState(state: int) -> void:
		_imgBridge.visible = state == Event31Data.CELL_STATE.UNLOCKED

	func reset() -> void:
		pass

	func setGiftData(gifts: Array) -> void:
		_gift = gifts[0] if not gifts.is_empty() else null

	func open() -> void:
		if not _gift:
			return
		EventUiUtils.setLocalZOrder(self, 1)
		playEffectSmoke()

	func collect() -> void:
		if not _gift:
			return
		var popup = Event31Module.getInstance().getPopup()
		if popup:
			popup.cellSpawnItems(_gift, GameUtils.getWorldPosition(self))

	func set2DPosition(row: int, col: int) -> void:
		_col = col
		_row = row

	func playEffectPlayerJump() -> void:
		EventUiUtils.playTimeline(self, "jump", 1)

	func playEffectSmoke() -> void:
		_spriteSmoke.visible = true
		_spriteSmoke.modulate.a = 1
		FrameAnim.play(_spriteSmoke, ["event31_smoke_4.png", "event31_smoke_3.png", "event31_smoke_2.png",
			"event31_smoke_1.png"], 1.0 / 6, 1)
		get_tree().create_timer(0.5).timeout.connect(func():
			if not is_instance_valid(self):
				return
			_spriteSmoke.create_tween().tween_property(_spriteSmoke, "modulate:a", 0.0, 0.25)
			_imgBridge.visible = true
			EventUiUtils.setLocalZOrder(self, 0)
			collect())

	func setMapInfo(mapConfig: Event31Data.MapConfig) -> void:
		if not mapConfig or _mapID == mapConfig.getId():
			return
		_mapID = mapConfig.getId()
		(_imgBgr as TextureRect).texture = ResMgr.getTexture(mapConfig.getImgTile())
		(_imgBridge as TextureRect).texture = ResMgr.getTexture(mapConfig.getImgBridge())  # stretched by its anchors
