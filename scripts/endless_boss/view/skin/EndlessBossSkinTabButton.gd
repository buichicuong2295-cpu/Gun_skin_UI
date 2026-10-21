## EndlessBossSkinTabButton — ported from src/game/endless-boss/view/skin/EndlessBossSkinTabButton.js
## The inventory category tab with the boss mode textures (selected / normal).
class_name EndlessBossSkinTabButton
extends InventoryTabButtonUI


func _init() -> void:
	super()
	UIUtils.loadButtonTextures(ui("_btn"), "tab_selected.png", "tab_selected.png", "tab_normal.png")


## the boss mode textures for every type (InventoryTabButtonUI.setType loads the inventory ones)
func setType(_type: int) -> void:
	pass
