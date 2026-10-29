## BingoMermaid — ported from src/game/mini-game/menu/bingo/view/BingoMermaid.js
## The mermaid host (spine HotpotNPC): idle / "active" while calling a number (the called dish rides on her "plate"
## slot) / win / lose, back to idle. Node2D: origin = Cocos node origin (spine at (0, -120)).
class_name BingoMermaid
extends Node2D

var _spine: SpineSprite = null
var _dish: BingoNumber = null
var _followPlate := false


func _init() -> void:
	_spine = SpineUtils.createFromAtlas(Res.spine_hotpot_npc_atlast)
	if _spine == null:
		_spine = SpineSprite.new()
	_spine.position = Vector2(0, 120)
	add_child(_spine)
	_setAnimation("active", true)
	_spine.animation_completed.connect(_onComplete)
	_dish = BingoNumber.create(1)
	_dish.visible = false
	_dish.showOnlyDish()
	_spine.add_child(_dish)


func _ready() -> void:
	updateDishPos()


## a SpineSprite without data (the atlas failed to load) has no animation state: no animation, the dish still works
func _setAnimation(anim: String, loop: bool) -> void:
	var state = _spine.get_animation_state()
	if state:
		state.set_animation(anim, loop, 0)


func updateDishPos() -> void:
	var sk := _spine.get_skeleton()
	var slot = sk.find_slot("plate") if sk else null
	if slot:
		var bone = slot.get_bone()
		_dish.position = Vector2(bone.get_world_x(), bone.get_world_y())


func _onComplete(_sp, _st, entry) -> void:
	var n: String = entry.get_animation().get_name() if entry and entry.get_animation() else ""
	if n == "win" or n == "lose":
		playActionNormal()


func _reset() -> void:
	_dish.visible = false
	_followPlate = false


func playActionWin() -> void:
	_dish.visible = false
	_setAnimation("win", false)
	_followPlate = false


func playActionLose() -> void:
	_dish.visible = false
	_setAnimation("lose", false)
	_followPlate = false


func playActionNormal() -> void:
	_dish.visible = false
	_setAnimation("idle", true)
	_followPlate = false


func playActionCall(number: int = 1) -> void:
	_setAnimation("active", false)
	_dish.visible = true
	_dish.setStringValue(number)
	_followPlate = true


func _process(_dt: float) -> void:
	if _followPlate:
		updateDishPos()
