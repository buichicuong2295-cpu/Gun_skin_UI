## Background — ported from src/game/room/ui/Background.js: room background picture (cover-scaled, centred).
## TODO(GĐ2): bubble particles (cc.ParticleSystem from bubble_map.plist) once particles are converted.
class_name RoomBackground
extends Control

const N_WAVES_TO_CHANGE_BACKGROUND := 3
const FADE_TIME := 2.5
const N_BUBBLES := 2
const BUBBLE_SPAWN_TIME := 2.5
const NORMAL_BACKGROUNDS := [
	Res.background_freemode_01, Res.background_freemode_02, Res.background_freemode_03, Res.background_freemode_04,
	Res.background_freemode_05, Res.background_freemode_06, Res.background_freemode_07, Res.background_freemode_08,
	Res.background_freemode_09, Res.background_freemode_10, Res.background_freemode_11, Res.background_freemode_12,
	Res.background_freemode_13,
]
const BUBBLE_POSITION := [Vector2(328, 446), Vector2(119, 702), Vector2(215, 435), Vector2(437, 152),
	Vector2(216, 589), Vector2(478, 254), Vector2(150, 760), Vector2(372, 217)]

var lastIndex := 0
var info := ""
var background: TextureRect


func _init(index: int = 0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lastIndex = index
	addBackground()


func addBackground() -> void:
	info = NORMAL_BACKGROUNDS[lastIndex % NORMAL_BACKGROUNDS.size()]
	background = TextureRect.new()
	background.name = "background"
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # scale = max(w / bw, h / bh), centred
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.texture = ResMgr.getTexture(info)
	add_child(background)


func random() -> void:
	lastIndex += 1
	if lastIndex >= 999:
		lastIndex = 0
	info = NORMAL_BACKGROUNDS[lastIndex % NORMAL_BACKGROUNDS.size()]
	refresh()


func fadeOut(time: float = FADE_TIME) -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, time)
	t.tween_callback(func(): visible = false)


func fadeIn(time: float = FADE_TIME) -> void:
	modulate.a = 0
	visible = true
	create_tween().tween_property(self, "modulate:a", 1.0, time)


func refresh() -> void:
	if background:
		background.texture = ResMgr.getTexture(info)


static func getRandomBubblePosition() -> Vector2:
	return BUBBLE_POSITION[randi_range(0, BUBBLE_POSITION.size() - 1)]
