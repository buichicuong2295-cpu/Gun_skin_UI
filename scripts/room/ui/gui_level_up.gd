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


## showGui(newLevel, onFinish): `parent` = the current screen; pos = the layer's bottom-left (Cocos, in parent)
func showGui(parent: Control, pos: Vector2, newLevel: int, onFinish: Callable = Callable()) -> void:
	if get_parent():
		get_parent().remove_child(self)
	parent.add_child(self)
	position = Vector2(pos.x, parent.size.y - pos.y - size.y)
	labelLevelUp.text = RoomUtil.numberToStr(newLevel)
	var s := 0.55
	imageBg.scale = Vector2.ONE * 0.5 * s
	imageBg.modulate.a = 1
	var t := imageBg.create_tween()
	t.tween_property(imageBg, "scale", Vector2.ONE * s, 0.5)
	t.tween_interval(0.5)
	t.tween_property(imageBg, "modulate:a", 0.0, 0.1)
	t.parallel().tween_property(imageBg, "scale", Vector2.ZERO, 0.1)
	t.tween_callback(func():
		hideGui()
		if onFinish.is_valid():
			onFinish.call())


func hideGui() -> void:
	if get_parent():
		get_parent().remove_child(self)
