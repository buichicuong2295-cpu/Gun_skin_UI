## Event22Map — ported from src/game/event/event22/view/Event22Map.js (Event22Map, layout Res.ccs_event_event22_MapContainer)
## Board of boxes (Event22MapCell) with blinking frame lights; open(listTokens) blows up one round of boxes after
## another. Zero-size node, origin = the board centre (the Cocos position).
class_name Event22Map
extends BaseNode

const TIME_ACTION := 4.0
const LIGHT_ON := "event22_light_on.png"
const LIGHT_OFF := "event22_light_off.png"

var _info: EventExchangeData.MapData = null
var _cells: Array = []  # Event22MapCell[]
var _listTokens: Array = []  # int[][] per round
var _imgPnl: Control
var _nodeCell: Control
var _lights: Array = []  # Sprite2D
var _lightTweens: Array = []


static func create() -> Event22Map:
	var m := Event22Map.new()
	m.syncAllChild(Res.ccs_event_event22_MapContainer)
	m.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(m._rootNode)
	m._imgPnl = m.ui("_imgPnl")
	m._nodeCell = m.ui("_nodeCell")
	m._lights = m._imgPnl.get_children().filter(func(c): return c is Sprite2D)
	return m


func _ready() -> void:
	idle()


func _stopLights() -> void:
	for t in _lightTweens:
		if t and t.is_valid():
			t.kill()
	_lightTweens = []
	for l in _lights:
		var a = l.get_node_or_null("FrameAnim")
		if a:  # detach + queue_free: never free() a node that may be processing now (see FrameAnim.play)
			l.remove_child(a)
			a.queue_free()


## lights alternate on / off every 0.4 s, neighbours out of phase
func idle() -> void:
	_stopLights()
	for i in _lights.size():
		var light: Sprite2D = _lights[i]
		light.modulate.a = 1
		var frames := [LIGHT_OFF, LIGHT_ON] if i % 2 == 0 else [LIGHT_ON, LIGHT_OFF]
		FrameAnim.play(light, frames, 0.4, 0)


## lights off and pulsing (fadeIdle 0.15) while boxes open
func highlight() -> void:
	_stopLights()
	for light in _lights:
		_lightTweens.append(ActionUtils.fadeIdle(light, 0.15))
		(light as Sprite2D).texture = ResMgr.getFrame(LIGHT_OFF)


func setInfo(info: EventExchangeData.MapData) -> void:
	if not info:
		return
	_info = info
	for c in _nodeCell.get_children():
		c.queue_free()
	_cells = []
	for i in info.nRow * info.nCol:
		var cell := Event22MapCell.new()
		cell.setIndex(i)
		_cells.append(cell)
		_nodeCell.add_child(cell)
	EventUiUtils.layoutGrid(_cells, Vector2(0, 15), 133, 130, info.nCol, info.nRow)


func open(listTokens: Array) -> void:
	_listTokens = listTokens.duplicate()
	openOnce()
	highlight()


func openOnce() -> void:
	if _listTokens.is_empty():
		idle()
		return
	var ids: Array = _listTokens.pop_front()
	Sound.playSoundEffect(SoundEffects.event22_bomb)
	var callback := func():
		var t := create_tween()
		t.tween_interval(0.1)
		t.tween_callback(reset)
		t.tween_interval(0.75)
		t.tween_callback(openOnce)
	_cells.shuffle()  # ArrayUtil.shuffle
	var delayTime := 0.0
	for i in ids.size():
		var cell: Event22MapCell = _cells[i] if i < _cells.size() else null
		if cell:
			cell.open(int(ids[i]), delayTime, callback if i == ids.size() - 1 else Callable())
			delayTime += 0.1


func reset() -> void:
	for cell in _cells:
		if cell:
			cell.reset()
