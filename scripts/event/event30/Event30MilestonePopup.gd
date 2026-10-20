## Event30MilestonePopup — ported from src/game/event/event30/view/milestone/Event30MilestonePopup.js
## TODO: port the milestone list (placeholder popup until then).
class_name Event30MilestonePopup
extends PopupBehavior


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initPopup()
