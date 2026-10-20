## Event30TutorialPopup — ported from src/game/event/event30/view/Event30TutorialPopup.js (layout Ccs.Event30Tutorial)
## TODO: port the tutorial pages (placeholder popup until then).
class_name Event30TutorialPopup
extends PopupBehavior


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event30Tutorial)
	_initPopup()
