## EventSpine — sp.SkeletonAnimation API (setAnimation / setSkin / setCompleteListener) over a SpineSprite.
## Converted layouts keep spine nodes as empty placeholder Controls (the atlas comes from the _ccs JS class);
## EventSpine.attach(placeholder, atlas) puts the skeleton at the placeholder's anchor point.
class_name EventSpine
extends Node2D

var _sprite: SpineSprite = null
var _complete: Callable


static func create(atlas: String, anim: String = "", loop: bool = true) -> EventSpine:
	var s := EventSpine.new()
	s._sprite = SpineUtils.createFromAtlas(atlas)
	if s._sprite:
		s.add_child(s._sprite)
		s._sprite.animation_completed.connect(s._onCompleted)
		if anim != "":
			s.setAnimation(0, anim, loop)
	return s


## UIUtils.createSpine(atlas) + setAnimation(0, anim, loop) on the converted placeholder `holder`
static func attach(holder: Node, atlas: String, anim: String = "", loop: bool = true) -> EventSpine:
	var s := create(atlas, anim, loop)
	s.name = "spine"
	if holder:
		holder.add_child(s)
		if holder is Control:
			s.position = (holder as Control).pivot_offset
	return s


func getSprite() -> SpineSprite:
	return _sprite


func setAnimation(track: int, anim: String, loop: bool) -> void:
	if _sprite and _sprite.skeleton_data_res and _sprite.skeleton_data_res.find_animation(anim):
		_sprite.get_animation_state().set_animation(anim, loop, track)


func addAnimation(track: int, anim: String, loop: bool, delay: float = 0) -> void:
	if _sprite and _sprite.skeleton_data_res and _sprite.skeleton_data_res.find_animation(anim):
		_sprite.get_animation_state().add_animation(anim, delay, loop, track)


func setSkin(skin: String) -> void:
	if _sprite:
		_sprite.get_skeleton().set_skin_by_name(skin)
		_sprite.get_skeleton().set_slots_to_setup_pose()


## callback(animName: String)
func setCompleteListener(callback: Callable) -> void:
	_complete = callback


func _onCompleted(_s, _state, entry) -> void:
	if not _complete.is_valid():
		return
	var anim = entry.get_animation() if entry else null
	_complete.call(anim.get_name() if anim else "")
