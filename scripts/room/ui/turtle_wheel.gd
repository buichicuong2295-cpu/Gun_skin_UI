## TurtleWheel — src/game/room/logic/fish/turtle-wheel/TurtleWheel.js (+ TurtleWheelSlot, ck.WheelBehavior; layout
## Res.turtle_wheel_ccs): the multiplier wheel after I catch the turtle boss. 8 slots (x multiples, the best at the
## top), the glow pops, the wheel zooms in turning slowly (50 deg/s), speeds up to 700 deg/s (0.5 s, t^2), stays
## 0.5 s, then stops in 5 s (quartic out, 2 extra turns) on the server's multiple; the reward text follows the slot
## under the needle (reward x multiple), the spin sound ticks per slot. Then the callback (board + gold).
class_name TurtleWheel
extends BaseNode

const SLOT_TYPES := [2, 1, 0, 2, 1, 2, 0, 1]  # TurtleWheelSlot.Type: RED 0, GREY 1, YELLOW 2
const ORDER_IDS := [0, 5, 3, 1, 6, 2, 4, 7]  # slot i shows the ORDER_IDS[i]-th biggest multiple
const RADIUS := 81.0
const DIRECTION := -1  # WheelDirection.LEFT
const INITIAL_SPEED := 50.0
const MAX_SPEED := 700.0
const SPEED_UP_DURATION := 0.5
const SPEED_MAX_DURATION := 0.5
const STOP_DURATION := 5.0
const ROUNDS_BEFORE_STOP := 2

var _root: Control
var _nodeReward: Control
var _layoutContainer: Control
var _nodeItemsControl: Control
var _imgGlow: Control
var _txtReward: TextWithIcon
var _slots: Array = []
var _multiples: Array = []
var _originReward := 0.0
var _finalReward := 0.0
var _multiple := 0
var _bonusPercent := 0
var _boardType := -1
var _started := false
var _speed := 0.0
var _spinning := false  # rotating at _speed
var _speedTween: Tween = null
var _currIndex := -1
var _spinDoneCallback := Callable()
var _blackLayer: ColorRect


func _init() -> void:
	super()
	name = "_turtleWheel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # the black layer swallows the touches
	_blackLayer = ColorRect.new()
	_blackLayer.name = "_blackLayer"
	_blackLayer.color = Color(0, 0, 0, 130 / 255.0)
	_blackLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blackLayer)
	_blackLayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.turtle_wheel_ccs)
	_root = ui("_root")
	_nodeReward = ui("_nodeReward")
	_layoutContainer = ui("_layoutContainer")
	_nodeItemsControl = ui("_nodeItemsControl")
	_imgGlow = ui("_imgGlow")
	_txtReward = TextWithIcon.create("", Utility.getNumberFont(), 40, "common_small_gold.png")
	_txtReward.name = "_txtReward"
	_txtReward.setIconScale(0.9)
	_txtReward.setColor(Color.YELLOW)
	_txtReward.position = Vector2(0, -5)
	_nodeReward.add_child(_txtReward)
	_initWheel()


## the layout root (size 0) sits at the screen centre (alignCenter)
func _ready() -> void:
	var vp := get_viewport_rect().size
	getRootNode().position = vp * 0.5


## the slots around the centre: slot i at i * 45 degrees counter-clockwise from the top, turned with it
func _initWheel() -> void:
	_slots = []
	for i in SLOT_TYPES.size():
		var s := _createSlot(SLOT_TYPES[i])
		var a := i * 360.0 / SLOT_TYPES.size()
		s.position = Vector2(-RADIUS * sin(deg_to_rad(a)), -RADIUS * cos(deg_to_rad(a)))
		s.rotation_degrees = -a
		_nodeItemsControl.add_child(s)
		_slots.append(s)


## TurtleWheelSlot: special (yellow) or tinted slot picture + the "xN" label turned -90 at (47 %, 67 %)
func _createSlot(type: int) -> Node2D:
	var slot := Node2D.new()
	slot.name = "slot"
	var img := Sprite2D.new()
	img.name = "_imgBg"
	img.texture = ResMgr.getFrame("WheelBossSlotSpecial.png" if type == 2 else "WheelBossSlot.png")
	if type == 1:
		img.modulate = Color("#c9bc72")
	elif type == 0:
		img.modulate = Color("#994337")
	slot.add_child(img)
	var lb := Label.new()
	lb.name = "_txtMultiple"
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = 35
	match type:
		2:
			ls.font_color = Color("#e0d45a")
			ls.outline_color = Color("#753909")
			ls.outline_size = 8
		0:
			ls.font_color = Color("#fdf096")
		_:
			ls.font_color = Color("#585930")
	lb.label_settings = ls
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(lb)
	slot.set_meta(&"label", lb)
	var sz := img.texture.get_size() if img.texture else Vector2(60, 100)
	slot.set_meta(&"labelPos", Vector2(sz.x * (0.47 - 0.5), -sz.y * (0.67 - 0.5)))
	return slot


func _setSlotMultiple(slot: Node2D, value: int) -> void:
	var lb: Label = slot.get_meta(&"label")
	lb.text = "x" + MeowUtils.formatNumber(value, 4, true)
	lb.reset_size()
	lb.pivot_offset = lb.size * 0.5
	lb.rotation_degrees = -90
	lb.position = slot.get_meta(&"labelPos") - lb.pivot_offset


func resetUI() -> void:
	_started = false
	_nodeItemsControl.rotation_degrees = 0
	_currIndex = -1


## setMultiples(list): sorted big -> small, laid out by ORDER_IDS
func setMultiples(multiples: Array) -> void:
	var sorted := multiples.duplicate()
	sorted.sort()
	sorted.reverse()
	_multiples = []
	for idx in ORDER_IDS:
		_multiples.append(sorted[idx] if idx < sorted.size() else 0)
	for i in _slots.size():
		if _multiples[i]:
			_setSlotMultiple(_slots[i], _multiples[i])


func getMultiples() -> Array:
	return _multiples


func setResult(originReward: float, finalReward: float, multiple: int, bonusPercent: int) -> void:
	_originReward = originReward
	_finalReward = finalReward
	_multiple = multiple
	_bonusPercent = bonusPercent
	_setTxtReward(originReward)


func setBoardType(t: int) -> void:
	_boardType = t


func setOnSpinDoneCallback(cb: Callable) -> void:
	_spinDoneCallback = cb


func _setTxtReward(v: float) -> void:
	_txtReward.setString(StrUtils.formatNumber(v))


func getRewardText() -> String:
	return _txtReward.getString()


## show: glow burst, the wheel zooms 0.15 -> 1.5 -> 1.1, then the spin; it already turns slowly (_idle)
func show_() -> void:
	visible = true
	_speed = INITIAL_SPEED
	_spinning = true
	_imgGlow.pivot_offset = _imgGlow.size * Vector2(0.5014, 1 - 0.5216)  # Cocos scales around its anchor point
	_imgGlow.scale = Vector2.ONE * 0.15
	_imgGlow.modulate.a = 0
	var g := _imgGlow.create_tween()
	g.tween_property(_imgGlow, "scale", Vector2.ONE * 2.5, 0.7)
	var gf := _imgGlow.create_tween()
	gf.tween_property(_imgGlow, "modulate:a", 1.0, 0.2)
	gf.tween_interval(0.2)
	gf.tween_property(_imgGlow, "modulate:a", 0.0, 0.3)
	_root.scale = Vector2.ONE * 0.15
	_root.modulate.a = 0
	var t := _root.create_tween()
	t.tween_property(_root, "scale", Vector2.ONE * 1.5, 0.3)
	t.parallel().tween_property(_root, "modulate:a", 1.0, 0.1)
	t.tween_property(_root, "scale", Vector2.ONE * 1.1, 0.1)
	t.tween_interval(0.2)
	t.tween_callback(runAnimSpin)


func hide_() -> void:
	visible = false
	_spinning = false


## runAnimSpin -> spinAutoStop(index of the multiple): speed up, max speed, stop on it
func runAnimSpin() -> void:
	_started = true
	var idx := _multiples.find(_multiple)
	if idx < 0:
		return
	_speed = INITIAL_SPEED
	_speedTween = create_tween()
	_speedTween.tween_method(func(k: float): _speed = INITIAL_SPEED + (MAX_SPEED - INITIAL_SPEED) * k * k, 0.0, 1.0, SPEED_UP_DURATION)
	_speedTween.tween_interval(SPEED_MAX_DURATION)
	_speedTween.tween_callback(func(): _stopAt(idx))


## the wheel turns on (direction LEFT = counter-clockwise) to the slot, 2 extra turns, quartic out
func _stopAt(idx: int) -> void:
	_spinning = false
	var r := fposmod(_nodeItemsControl.rotation_degrees, 360.0)
	_nodeItemsControl.rotation_degrees = r
	var a := idx * 360.0 / _slots.size()
	var d := fposmod(r - a, 360.0) + ROUNDS_BEFORE_STOP * 360.0
	var t := _nodeItemsControl.create_tween()
	t.tween_property(_nodeItemsControl, "rotation_degrees", r + DIRECTION * d, STOP_DURATION).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_callback(_onSpinningDone)


func _process(dt: float) -> void:
	if not visible:
		return
	if _spinning:
		_nodeItemsControl.rotation_degrees = fposmod(_nodeItemsControl.rotation_degrees + dt * _speed * DIRECTION, 360.0)
	var i := getCurrentIndex()
	if i != _currIndex:
		_currIndex = i
		Sound.playSoundEffect(SoundEffects.wheel_spin)
		onChangeIndex(i)


## the slot under the needle (top): its angle a - wheel rotation closest to 0
func getCurrentIndex() -> int:
	var n := _slots.size()
	var r := _nodeItemsControl.rotation_degrees
	for i in n:
		var dr := absf(fposmod(i * 360.0 / n - r + 180.0, 360.0) - 180.0)
		if dr <= 180.0 / n:
			return i
	return -1


func onChangeIndex(index: int) -> void:
	if not _started or index < 0:
		return
	_txtReward.setString(StrUtils.formatNumber(_multiples[index] * _originReward, 15))  # setReward(reward): 15 characters


func _onSpinningDone() -> void:
	_setTxtReward(_finalReward)
	if _spinDoneCallback.is_valid():
		_spinDoneCallback.call(_multiple, _finalReward, _boardType, _bonusPercent)
