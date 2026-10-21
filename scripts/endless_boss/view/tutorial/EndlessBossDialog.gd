## EndlessBossDialog — ported from src/game/endless-boss/view/tutorial/EndlessBossDialog.js
## A talking character (gold fairy fish or the boss, left / right): slides in from the right, the message typed at
## 45 chars a second, done when typed.
class_name EndlessBossDialog
extends EndlessBossDialogBehavior

const ALIGN_LEFT := 1
const ALIGN_RIGHT := 2
const TEXT_CHARS_PER_SEC := 45.0
const IMG_CHARACTER := "endless_boss_tut_TienCaVang.png"
const NAME_CHARACTER := "txt_character_name"
const IMG_BOSS := "endless_boss_tut_BOSS.png"
const NAME_BOSS := "txt_boss_name"

var _rootX := 0.0
var _layoutImgSize := Vector2.ZERO
var _typeTimer: Timer = null


static func create(stageID: int, stepID: int) -> EndlessBossDialog:
	var d := EndlessBossDialog.new()
	d.syncAllChild(Ccs.EndlessBossDialog)
	d._setIds(stageID, stepID)
	(d.ui("_imgCharNameBg") as Control).visible = false
	d._layoutImgSize = (d.ui("_imgChar") as Control).size
	var root: Control = d.ui("_layoutRoot")
	d._rootX = root.position.x
	root.position.x = d._rootX + root.size.x
	d.setAlign(ALIGN_LEFT)
	return d


var _align := ALIGN_LEFT
var _charImg := ""


## the ccs animations left / right place the text and the character; the character's anchor (1, 0) / (0, 0)
## (applied in the tree: the animation player needs it)
func setAlign(align: int) -> void:
	_align = align
	if is_inside_tree():
		_applyLayout()


func setCharacterInfo(img: String, charName: String) -> void:
	_charImg = img
	(ui("_imgChar") as Control).visible = img != ""
	(ui("_imgCharNameBg") as Control).visible = charName != ""
	if charName != "":
		(ui("_txtCharName") as Label).text = charName
	if is_inside_tree():
		_applyLayout()


func _ready() -> void:
	_applyLayout()


func _applyLayout() -> void:
	var img: Control = ui("_imgChar")
	var animName := "right" if _align == ALIGN_RIGHT else "left"
	if _action and _action.has_animation(animName):
		_action.play(animName)
		_action.seek(_action.current_animation_length, true)
		_action.stop(true)
	# the animation's positions are for the layout's picture (its anchor at its bottom-right)
	var anchor := img.position + _layoutImgSize
	if _charImg != "":
		Utility.reloadImageTexture(img, _charImg)
	img.pivot_offset = Vector2(0, img.size.y) if _align == ALIGN_RIGHT else img.size
	img.position = anchor - img.pivot_offset
	img.scale = Vector2.ONE


func playAnimText() -> void:
	var txt: Label = ui("_txtMessage")
	txt.text = _message
	txt.visible_characters = 0
	var n := txt.get_total_character_count()
	if n <= 0:
		txt.visible_characters = -1
		finished()
		return
	var i := [0]
	_typeTimer = Timer.new()
	_typeTimer.wait_time = 1.0 / TEXT_CHARS_PER_SEC
	add_child(_typeTimer)
	_typeTimer.timeout.connect(func():
		i[0] += 1
		txt.visible_characters = i[0] if i[0] < n else -1
		if i[0] >= n:
			_typeTimer.queue_free()
			finished())
	_typeTimer.start()


func startShow() -> void:
	visible = true
	(ui("_txtMessage") as Label).text = ""
	var root: Control = ui("_layoutRoot")
	var t := root.create_tween()
	t.tween_property(root, "position:x", _rootX, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(playAnimText)
