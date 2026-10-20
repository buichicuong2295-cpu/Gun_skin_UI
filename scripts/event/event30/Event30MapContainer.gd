## Event30MapContainer — ported from src/game/event/event30/view/Event30Map.js (Event30MapContainer)
## The nRow x nCol table of plates (Event30MapCell). open(listTokens) opens one round of dishes after another
## (TIME_ACTION apart, cells shuffled each round) and highlights the dishes that complete an exchange gift.
class_name Event30MapContainer
extends BaseNode

const TIME_ACTION := 3.0

var _info: EventExchangeData.MapData = null
var _cells: Array = []  # Event30MapCell[]
var _listTokens: Array = []  # ica.proto.event30.ListTokenResult[] {tokenIds}
var _nodeCell: Control


## takes the place of the layout's nested Event30MapContainer instance
static func adoptFrom(placeholder: Control) -> Event30MapContainer:
	var c := Event30MapContainer.new()
	EventUiUtils.adopt(c, placeholder)
	c._nodeCell = c.ui("_nodeCell")
	return c


func setInfo(info: EventExchangeData.MapData) -> void:
	if not info:
		return
	_info = info
	for c in _nodeCell.get_children():
		c.queue_free()
	_cells = []
	var dx := 135.0
	var dy := 120.0
	for i in info.nRow * info.nCol:
		var cell := Event30MapCell.create()
		cell.setIndex(i)
		_cells.append(cell)
		_nodeCell.add_child(cell)
		var col := i % info.nCol
		var row := i / info.nCol
		EventUiUtils.setPos(cell, Vector2(dx * col, -dy * row))


func open(listTokens: Array) -> void:
	_listTokens = listTokens.duplicate()
	openOnce()


func openOnce() -> void:
	if _listTokens.is_empty():
		return
	var first = _listTokens.pop_front()
	var ids: Array = first.get("tokenIds", []) if first is Dictionary else []
	if first == null:
		return
	var callback := func():
		highLightCells(ids)
		if _listTokens.size() > 0:
			var t := create_tween()
			t.tween_interval(TIME_ACTION * 0.5)
			t.tween_callback(reset)
			t.tween_interval(TIME_ACTION * 0.5)
			t.tween_callback(openOnce)
	_cells.shuffle()  # ArrayUtil.shuffle
	var delayTime := 0.0
	for i in ids.size():
		var cell: Event30MapCell = _cells[i] if i < _cells.size() else null
		if cell:
			cell.open(int(ids[i]), delayTime, callback if i == ids.size() - 1 else Callable())


func reset() -> void:
	for cell in _cells:
		if cell:
			cell.reset()


func highLightCells(_ids: Array) -> void:
	var data := Event30Manager.getInstance().getData()
	var currentModeData := data.getCurrentModeData()
	var exchangeGifts: Array = currentModeData.getExchangeGifts() if currentModeData else []
	var markIds := []
	var markGiftAmount := {}
	var markGiftId := {}
	for gift in exchangeGifts:
		var token = gift.getTokens()[0]
		var tokenId: int = token.getID()
		var tokenAmount: float = token.getAmount()
		if checkHighlightCell(tokenId, tokenAmount):
			markIds.append(tokenId)
			var amount: float = markGiftAmount.get(tokenId, 0)
			if tokenAmount > amount:
				markGiftAmount[tokenId] = tokenAmount
				markGiftId[tokenId] = gift.getID()
	for cell in _cells:
		if markIds.has(cell.getItemId()):
			cell.highlight(markGiftId)


func checkHighlightCell(tokenId: int, tokenAmount: float) -> bool:
	var count := 0
	for cell in _cells:
		if cell.getItemId() == tokenId:
			count += 1
	return count == tokenAmount
