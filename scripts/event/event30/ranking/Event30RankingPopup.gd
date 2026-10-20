## Event30RankingPopup — ported from src/game/event/event30/view/ranking/Event30RankingPopup.js
## TODO: port the ranking list (placeholder popup until then).
class_name Event30RankingPopup
extends PopupBehavior


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initPopup()


func syncData() -> void:
	pass


func updateStateBtnClaimGift() -> void:
	pass
