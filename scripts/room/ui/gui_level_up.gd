## GuiLevelUp — src/game/room/ui/gui/GuiLevelUp.js (layout Res.GLevelUp): "level up" badge near my seat, grows from
## half size (0.5 s), stays 0.5 s, then fades and shrinks away (0.1 s).
class_name GuiLevelUp
extends BaseNode

var imageBg: Control
var labelLevelUp: Label


func _init() -> void:
	super()
	name = "GuiLevelUp"
	syncAllChild(Res.GLevelUp)
	imageBg = ui("imageBg")
	# label_LevelUp is a TextBMFont (reward_coin) in the layout: a Label with that font in its box
	var holder: Control = ui("labelLevelUp")
	labelLevelUp = Label.new()
	labelLevelUp.name = "label"
	var ls := LabelSettings.new()
	ls.font = load(Res.font_reward_coin)
	ls.font_size = 32
	labelLevelUp.label_settings = ls
	labelLevelUp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labelLevelUp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	labelLevelUp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(labelLevelUp)
	labelLevelUp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# a number wider than the box grows both ways (Cocos anchor 0.5), not only to the right
	labelLevelUp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	labelLevelUp.grow_vertical = Control.GROW_DIRECTION_BOTH


## showGui(newLevel, onFinish): `parent` = the current screen; pos = the layer's bottom-left (Cocos, in parent)
func showGui(parent: Control, pos: Vector2, newLevel: int, onFinish: Callable = Callable()) -> void:
	if get_parent():
		get_parent().remove_child(self)
	parent.add_child(self)
	position = Vector2(pos.x, parent.size.y - pos.y - size.y)
	labelLevelUp.text = RoomUtil.numberToStr(newLevel)
	imageBg.scale = Vector2.ONE * 0.5 * SCALE
	imageBg.modulate.a = 1
	_time = 0.0
	_onFinish = onFinish
	set_process(true)


const SCALE := 0.55
const MAX_STEP := 1.0 / 30.0
var _time := -1.0
var _onFinish := Callable()


## scaleTo(0.5, 0.55), delayTime(0.5), spawn(fadeTo(0.1, 0), scaleTo(0.1, 0)), then hide. Driven here with the
## frame time capped: the level up comes with the kill (coins, board, unlock popup) and a long first frame would
## jump a tween to its end (the badge popped in at full size)
func _process(delta: float) -> void:
	if _time < 0:
		set_process(false)
		return
	_time += minf(delta, MAX_STEP)
	if _time < 0.5:
		imageBg.scale = Vector2.ONE * SCALE * (0.5 + 0.5 * _time / 0.5)
	elif _time < 1.0:
		imageBg.scale = Vector2.ONE * SCALE
	elif _time < 1.1:
		var k := (_time - 1.0) / 0.1
		imageBg.scale = Vector2.ONE * SCALE * (1.0 - k)
		imageBg.modulate.a = 1.0 - k
	else:
		_time = -1.0
		set_process(false)
		var cb := _onFinish
		_onFinish = Callable()
		hideGui()
		if cb.is_valid():
			cb.call()


func hideGui() -> void:
	if get_parent():
		get_parent().remove_child(self)
