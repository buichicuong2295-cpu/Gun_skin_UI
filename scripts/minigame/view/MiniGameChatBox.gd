## MiniGameChatBox — ported from ChatBox in src/game/mini-game/menu/baucua/ui/ChatBox.js (also used by Lật Cá)
## Small chat history box (top left): faint 9-slice background, 14 px text, newest line at the bottom (older lines go
## up and are clipped); a tap inside toggles the highlight, a tap outside removes it.
class_name MiniGameChatBox
extends Control

const BACKGROUND_OPACITY_NORMAL := 100
const BACKGROUND_OPACITY_HIGHLIGHT := 150
const TEXT_OPACITY_NORMAL := 100
const TEXT_OPACITY_HIGHLIGHT := 255
const FONT_SIZE := 14

var background: NinePatchRect = null
var content: Label = null
var isHighLighted := false


func _init() -> void:
	name = "chatbox"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	background = NinePatchRect.new()
	background.texture = ResMgr.getTexture("n_soan_tin_nhan.png")
	if background.texture:
		var ts := background.texture.get_size()
		background.patch_margin_left = int(ts.x / 3)
		background.patch_margin_right = int(ts.x / 3)
		background.patch_margin_top = int(ts.y / 3)
		background.patch_margin_bottom = int(ts.y / 3)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.modulate.a = BACKGROUND_OPACITY_NORMAL / 255.0
	add_child(background)
	content = Label.new()
	content.name = "content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = FONT_SIZE
	content.label_settings = ls
	content.modulate.a = TEXT_OPACITY_NORMAL / 255.0
	content.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(content)


## setContentSize(size): text width = 99 % of the box, glued to the bottom
func setBoxSize(sz: Vector2) -> void:
	size = sz
	content.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	content.offset_left = 0
	content.offset_right = sz.x * 0.99
	content.offset_bottom = 0
	content.offset_top = 0


## addMessage(message): appended on a new line
func addMessage(message: String) -> void:
	content.text = content.text + "\n" + message


func highlight() -> void:
	background.modulate.a = BACKGROUND_OPACITY_HIGHLIGHT / 255.0
	content.modulate.a = TEXT_OPACITY_HIGHLIGHT / 255.0
	isHighLighted = true


func unhighight() -> void:
	background.modulate.a = BACKGROUND_OPACITY_NORMAL / 255.0
	content.modulate.a = TEXT_OPACITY_NORMAL / 255.0
	isHighLighted = false


## touch listener without swallowing: inside toggles, outside clears
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not is_visible_in_tree():
		return
	if get_global_rect().has_point(event.global_position):
		if isHighLighted:
			unhighight()
		else:
			highlight()
	elif isHighLighted:
		unhighight()
